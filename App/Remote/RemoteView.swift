import SwiftUI

@MainActor
final class RemoteModel: ObservableObject {
    let api: CameraAPI
    @Published var frame: UIImage?
    @Published var apis: Set<String> = []
    @Published var settings: [SettingKind: CameraSetting] = [:]
    @Published var error: String?
    @Published var busy = false
    @Published var afActive = false

    private var stream: LiveviewStream?
    private var eventTask: Task<Void, Never>?

    init(endpoint: URL) { api = CameraAPI(endpoint: endpoint) }

    func start() async {
        do {
            try await refreshApis()
            if apis.contains("startRecMode") {
                _ = try await api.call("startRecMode")
                // Dopo startRecMode la fotocamera impiega un attimo a esporre le API di scatto.
                for _ in 0..<10 where !apis.contains("startLiveview") {
                    try await Task.sleep(nanoseconds: 500_000_000)
                    try await refreshApis()
                }
            }
            if apis.contains("setPostviewImageSize") {
                _ = try? await api.call("setPostviewImageSize", ["Original"])
            }
            if let url = CameraAPI.firstURL(try await api.call("startLiveview")) {
                let s = LiveviewStream { [weak self] in self?.frame = $0 }
                s.start(url)
                stream = s
            }
            apply(try await api.call("getEvent", [false]))
        } catch {
            show(error)
        }
        eventTask?.cancel()
        eventTask = Task { await eventLoop() }
    }

    /// Gli eventi portano solo ciò che è cambiato: si uniscono allo stato esistente.
    private func apply(_ event: [Any]) {
        if let names = EventParser.apiNames(from: event) { apis = names }
        settings.merge(EventParser.settings(from: event)) { $1 }
    }

    func stop() {
        eventTask?.cancel()
        eventTask = nil
        stream?.stop()
        stream = nil
    }

    private func eventLoop() async {
        while !Task.isCancelled {
            do {
                apply(try await api.call("getEvent", [true], timeout: 70))
            } catch {
                if Task.isCancelled { return }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private func refreshApis() async throws {
        let r = try await api.call("getAvailableApiList")
        apis = Set(r.first as? [String] ?? [])
    }

    func set(_ k: SettingKind, _ value: String) async {
        do {
            // Il nuovo valore arriva dal ciclo getEvent.
            _ = try await api.call(k.setMethod, k.setParams(value))
        } catch {
            show(error)
        }
    }

    func shoot(autoSave: Bool) async {
        busy = true
        defer { busy = false }
        do {
            let url = try await api.takePicture()
            afActive = false
            guard autoSave, let url else { return }
            guard await PhotoSaver.ensureAccess() else {
                error = "Consenti l'accesso a Foto in Impostazioni"
                return
            }
            try await PhotoSaver.downloadAndSave(url)
        } catch {
            show(error)
        }
    }

    func toggleAF() async {
        do {
            _ = try await api.call(afActive ? "cancelHalfPressShutter" : "actHalfPressShutter", timeout: 15)
            afActive.toggle()
        } catch {
            show(error)
        }
    }

    func zoom(_ direction: String) async {
        do { _ = try await api.call("actZoom", [direction, "1shot"]) } catch { show(error) }
    }

    private func show(_ e: Error) {
        error = e.localizedDescription
        DiagLog.shared.add("ERRORE remoto: \(e.localizedDescription)")
    }
}

struct RemoteView: View {
    @StateObject private var model: RemoteModel
    @AppStorage("autoSavePostview") private var autoSave = true
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    init(endpoint: URL) {
        _model = StateObject(wrappedValue: RemoteModel(endpoint: endpoint))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ZStack {
                    Color.black
                    if let f = model.frame {
                        Image(uiImage: f).resizable().scaledToFit()
                    } else {
                        ProgressView().tint(.white)
                    }
                }
                .aspectRatio(3 / 2, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityLabel("Anteprima dal vivo")

                if let e = model.error {
                    Label(e, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.white)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .onTapGesture { model.error = nil }
                        .accessibilityHint("Tocca per chiudere")
                }

                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(SettingKind.allCases, id: \.self) { k in
                        if let s = model.settings[k] {
                            if s.isEditable(apis: model.apis) { settingMenu(k, s) } else { settingLabel(k, s, locked: true) }
                        }
                    }
                }

                if [SettingKind.fNumber, .shutterSpeed, .isoSpeedRate].contains(where: {
                    model.settings[$0].map { !$0.isEditable(apis: model.apis) } ?? false
                }) {
                    Text("I valori col lucchetto si cambiano solo sulla fotocamera: Smart Remote incorporato della a6000 permette da remoto solo esposizione, autoscatto e zoom.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                controls

                Toggle(isOn: $autoSave) {
                    Label("Salva scatti nel Rullino", systemImage: "square.and.arrow.down")
                }
                .padding(12)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .padding()
        }
        .navigationTitle("Remoto")
        .task { await model.start() }
        .onDisappear { model.stop() }
    }

    private func settingMenu(_ k: SettingKind, _ s: CameraSetting) -> some View {
        Menu {
            ForEach(s.candidates, id: \.self) { v in
                Button(k.display(v, step: s.step)) { Task { await model.set(k, v) } }
            }
        } label: {
            settingLabel(k, s, locked: false)
        }
    }

    private func settingLabel(_ k: SettingKind, _ s: CameraSetting, locked: Bool) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 2) {
                Text(k.label)
                if locked { Image(systemName: "lock.fill").imageScale(.small) }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(k.display(s.current, step: s.step)).font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityHint(locked ? "Si cambia solo sulla fotocamera" : "")
    }

    private var controls: some View {
        HStack(spacing: 24) {
            if model.apis.contains("actZoom") {
                Button { Task { await model.zoom("out") } } label: { Image(systemName: "minus.magnifyingglass").font(.title) }
                    .accessibilityLabel("Zoom indietro")
            }
            if model.apis.contains("actHalfPressShutter") {
                Button { Task { await model.toggleAF() } } label: {
                    Text("AF").font(.headline).padding(10)
                        .background(model.afActive ? Color.green : Color(.secondarySystemBackground))
                        .clipShape(Circle())
                }
                .accessibilityLabel(model.afActive ? "Annulla messa a fuoco" : "Metti a fuoco")
            }
            Button { Task { await model.shoot(autoSave: autoSave) } } label: {
                ZStack {
                    Circle().stroke(Color.accentColor, lineWidth: 4).frame(width: 80, height: 80)
                    Circle().fill(model.busy ? Color.gray : Color.accentColor).frame(width: 66, height: 66)
                    if model.busy { ProgressView().tint(.white) }
                }
            }
            .disabled(model.busy)
            .accessibilityLabel("Scatta")
            if model.apis.contains("actZoom") {
                Button { Task { await model.zoom("in") } } label: { Image(systemName: "plus.magnifyingglass").font(.title) }
                    .accessibilityLabel("Zoom avanti")
            }
        }
    }
}
