import SwiftUI

@MainActor
final class ImportModel: ObservableObject {
    @Published var items: [CameraItem] = []
    @Published var loading = false
    @Published var progress: (done: Int, total: Int)?
    @Published var selecting = false
    @Published var selection: Set<String> = []
    @Published var alert: String?
    @Published private(set) var importedVersion = 0

    let store = ImportedStore()
    let host: String

    init(host: String) { self.host = host }

    var newItems: [CameraItem] { items.filter { !$0.isRawOnly && !store.contains($0.key) } }

    func load() async {
        guard !loading else { return } // .task e pull-to-refresh non devono leggere in parallelo
        loading = true
        defer { loading = false }
        items = []
        do {
            items = try await ContentDirectory.listAll(host: host) { self.items += $0 }
        } catch {
            alert = "Impossibile leggere le foto: \(error.localizedDescription)"
        }
    }

    func download(_ list: [CameraItem]) async {
        guard !list.isEmpty, progress == nil else { return }
        guard await PhotoSaver.ensureAccess() else {
            alert = "Consenti l'accesso a Foto in Impostazioni"
            return
        }
        progress = (0, list.count)
        let errors = await Importer.run(list, store: store, save: PhotoSaver.downloadAndSave) { done in
            self.progress = (done, list.count)
        }
        progress = nil
        selecting = false
        selection = []
        importedVersion += 1
        if !errors.isEmpty {
            alert = "\(errors.count) foto non scaricate:\n"
                + errors.map { "\($0.0.title): \($0.1.localizedDescription)" }.joined(separator: "\n")
        }
    }
}

struct ImportView: View {
    @StateObject private var model: ImportModel

    init(host: String) {
        _model = StateObject(wrappedValue: ImportModel(host: host))
    }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 3)

    var body: some View {
        ScrollView {
            if model.loading { ProgressView("Lettura foto…").padding() }
            if !model.loading && model.items.isEmpty {
                Text("Nessuna foto trovata").foregroundStyle(.secondary).padding()
            }
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(model.items) { item in
                    cell(item).onTapGesture { tap(item) }
                }
            }
        }
        .navigationTitle("Importa")
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(model.selecting ? "Annulla" : "Seleziona") {
                    model.selecting.toggle()
                    model.selection = []
                }
            }
            ToolbarItem(placement: .bottomBar) { bottomBar }
        }
        .task { await model.load() }
        .refreshable { await model.load() }
        .alert(model.alert ?? "", isPresented: Binding(get: { model.alert != nil }, set: { if !$0 { model.alert = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    @ViewBuilder private var bottomBar: some View {
        if let p = model.progress {
            ProgressView(value: Double(p.done), total: Double(p.total)) { Text("\(p.done)/\(p.total)") }
        } else if model.selecting {
            Button("Scarica selezionate (\(model.selection.count))") {
                let list = model.items.filter { model.selection.contains($0.id) }
                Task { await model.download(list) }
            }.disabled(model.selection.isEmpty)
        } else {
            Button("Scarica nuove (\(model.newItems.count))") {
                Task { await model.download(model.newItems) }
            }.disabled(model.newItems.isEmpty)
        }
    }

    private func tap(_ item: CameraItem) {
        if item.isRawOnly {
            model.alert = "Solo RAW: importa via USB"
        } else if model.selecting {
            if model.selection.contains(item.id) { model.selection.remove(item.id) } else { model.selection.insert(item.id) }
        }
    }

    private func cell(_ item: CameraItem) -> some View {
        let imported = model.store.contains(item.key)
        return AsyncImage(url: item.thumbnailURL) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Color.gray.opacity(0.3)
        }
        .frame(minWidth: 0, maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
        .clipped()
        .overlay(alignment: .bottomTrailing) {
            if item.isRawOnly {
                Text("RAW").font(.caption2.bold()).padding(3).background(.black.opacity(0.6)).foregroundStyle(.white)
            } else if imported {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).padding(4)
            }
        }
        .overlay(alignment: .topTrailing) {
            if model.selecting && model.selection.contains(item.id) {
                Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.blue).padding(4)
            }
        }
        .accessibilityLabel(item.title)
        .id("\(item.id)-\(model.importedVersion)")
    }
}
