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

    var alertShown: Binding<Bool> {
        Binding(get: { self.alert != nil }, set: { if !$0 { self.alert = nil } })
    }

    func load() async {
        guard !loading else { return } // .task e pull-to-refresh non devono leggere in parallelo
        loading = true
        defer { loading = false }
        var first = true
        do {
            items = try await ContentDirectory.listAll(host: host) { batch in
                // la griglia vecchia resta finché non arriva la prima pagina nuova
                self.items = first ? batch : self.items + batch
                first = false
            }
        } catch {
            if error is CancellationError || (error as? URLError)?.code == .cancelled { return }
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
    @State private var filter = Filter.all
    @State private var viewing: Viewing?

    private enum Filter: String, CaseIterable { case all = "Tutte", new = "Da scaricare" }

    /// Il visualizzatore riceve l'elenco com'era all'apertura: scaricando, una foto non deve sparire mentre la guardi.
    private struct Viewing: Identifiable {
        let id: String
        let items: [CameraItem]
    }

    init(host: String) {
        _model = StateObject(wrappedValue: ImportModel(host: host))
    }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 3)

    private var shown: [CameraItem] { filter == .all ? model.items : model.newItems }
    private var selectable: [String] { shown.filter { !$0.isRawOnly }.map(\.id) }
    private var allSelected: Bool { !selectable.isEmpty && model.selection.isSuperset(of: selectable) }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                header
                if shown.isEmpty { emptyState }
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(shown) { item in
                        cell(item).onTapGesture { tap(item) }
                    }
                }
                .padding(.horizontal, 4)
            }
            .padding(.vertical, 8)
        }
        .navigationTitle("Importa")
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(model.selecting ? "Annulla" : "Seleziona") {
                    withAnimation { model.selecting.toggle() }
                    model.selection = []
                }
                .disabled(model.items.isEmpty)
            }
            ToolbarItemGroup(placement: .bottomBar) { bottomBar }
        }
        .task { await model.load() }
        // Task separato: SwiftUI annulla il lavoro del pull-to-refresh quando la schermata si aggiorna a metà
        .refreshable { await Task { await model.load() }.value }
        .alert(model.alert ?? "", isPresented: model.alertShown) {
            Button("OK", role: .cancel) {}
        }
        .fullScreenCover(item: $viewing) { v in
            PhotoViewer(model: model, items: v.items, current: v.id)
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            Picker("Mostra", selection: $filter) {
                ForEach(Filter.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)
            HStack {
                Text("\(model.items.count) foto · \(model.newItems.count) da scaricare")
                Spacer()
                if model.loading {
                    ProgressView().controlSize(.small)
                    Text("Lettura…")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal)
    }

    @ViewBuilder private var emptyState: some View {
        VStack(spacing: 12) {
            if model.loading {
                ProgressView()
                Text("Lettura foto dalla fotocamera…")
            } else if filter == .new && !model.items.isEmpty {
                Image(systemName: "checkmark.circle").font(.system(size: 44)).foregroundStyle(.green)
                Text("Tutte le foto sono già nel Rullino")
            } else {
                Image(systemName: "photo.on.rectangle.angled").font(.system(size: 44)).foregroundStyle(.secondary)
                Text("Nessuna foto trovata")
                Text("Trascina in basso per riprovare").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.top, 60)
    }

    @ViewBuilder private var bottomBar: some View {
        if let p = model.progress {
            ProgressView(value: Double(p.done), total: Double(p.total)) {
                Text("Scaricamento \(p.done) di \(p.total)").font(.footnote)
            }
        } else if model.selecting {
            Button(allSelected ? "Nessuna" : "Tutte") {
                model.selection = allSelected ? [] : Set(selectable)
            }
            .disabled(selectable.isEmpty)
            Spacer()
            Button {
                let list = model.items.filter { model.selection.contains($0.id) }
                Task { await model.download(list) }
            } label: {
                Label("Scarica \(model.selection.count)", systemImage: "arrow.down.circle.fill")
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.selection.isEmpty)
        } else {
            Spacer()
            Button {
                Task { await model.download(model.newItems) }
            } label: {
                Label("Scarica nuove (\(model.newItems.count))", systemImage: "arrow.down.circle.fill")
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.newItems.isEmpty)
            Spacer()
        }
    }

    private func tap(_ item: CameraItem) {
        if !model.selecting {
            viewing = Viewing(id: item.id, items: shown)
        } else if item.isRawOnly {
            model.alert = "Solo RAW: importa via USB"
        } else if model.selection.contains(item.id) {
            model.selection.remove(item.id)
        } else {
            model.selection.insert(item.id)
        }
    }

    private func cell(_ item: CameraItem) -> some View {
        let imported = model.store.contains(item.key)
        let selected = model.selecting && model.selection.contains(item.id)
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return AsyncImage(url: item.thumbnailURL) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Color(.secondarySystemBackground)
        }
        .frame(minWidth: 0, maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
        .clipped()
        .clipShape(shape)
        .overlay(alignment: .bottomTrailing) {
            if item.isRawOnly {
                Text("RAW").font(.caption2.bold())
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(.black.opacity(0.6), in: Capsule())
                    .foregroundStyle(.white)
                    .padding(4)
            } else if imported {
                Image(systemName: "checkmark.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .green)
                    .padding(4)
            }
        }
        .overlay {
            if selected { shape.stroke(Color.accentColor, lineWidth: 3) }
        }
        .overlay(alignment: .topTrailing) {
            if model.selecting && !item.isRawOnly {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Color.accentColor : .white)
                    .shadow(radius: 2)
                    .padding(5)
            }
        }
        .opacity(model.selecting && item.isRawOnly ? 0.4 : 1)
        .accessibilityLabel(item.title + (imported ? ", già nel Rullino" : ""))
        .accessibilityAddTraits(.isButton)
        .id("\(item.id)-\(model.importedVersion)")
    }
}
