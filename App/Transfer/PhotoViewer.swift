import SwiftUI

/// Foto a schermo intero prima di scaricarle: si scorre a destra e a sinistra, pinch o doppio tocco per lo zoom.
struct PhotoViewer: View {
    @ObservedObject var model: ImportModel
    let items: [CameraItem]
    @State var current: String
    @State private var chrome = true
    @Environment(\.dismiss) private var dismiss

    private var index: Int { items.firstIndex { $0.id == current } ?? 0 }
    private var item: CameraItem? { items.first { $0.id == current } }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            TabView(selection: $current) {
                ForEach(items) { item in
                    ZoomablePhoto(item: item) { withAnimation(.easeInOut(duration: 0.2)) { chrome.toggle() } }
                        .tag(item.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()

            if chrome, let item {
                VStack {
                    topBar(item)
                    Spacer()
                    bottomBar(item)
                }
                .transition(.opacity)
            }
        }
        .statusBarHidden(!chrome)
        .preferredColorScheme(.dark)
        .alert(model.alert ?? "", isPresented: model.alertShown) {
            Button("OK", role: .cancel) {}
        }
    }

    private func topBar(_ item: CameraItem) -> some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.headline).frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel("Chiudi")
            Spacer()
            VStack(spacing: 2) {
                Text(item.title).font(.headline)
                Text("\(index + 1) di \(items.count)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Color.clear.frame(width: 40, height: 40)
        }
        .padding(.horizontal)
        .foregroundStyle(.white)
    }

    private func bottomBar(_ item: CameraItem) -> some View {
        let imported = model.store.contains(item.key)
        return VStack(spacing: 10) {
            if item.isRawOnly {
                Label("Solo RAW: si importa via USB", systemImage: "cable.connector").font(.subheadline)
            } else if let p = model.progress {
                ProgressView(value: Double(p.done), total: Double(p.total)) { Text("Scaricamento…") }
            } else {
                if imported {
                    Label("Già nel Rullino", systemImage: "checkmark.circle.fill")
                        .font(.footnote).foregroundStyle(.green)
                }
                Button { Task { await model.download([item]) } } label: {
                    Label(imported ? "Scarica di nuovo" : "Scarica nel Rullino",
                          systemImage: imported ? "arrow.clockwise" : "arrow.down.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal)
        .foregroundStyle(.white)
    }
}

private struct ZoomablePhoto: View {
    let item: CameraItem
    let onTap: () -> Void
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        AsyncImage(url: item.previewURL) { phase in
            if let image = phase.image {
                image.resizable().scaledToFit()
            } else if phase.error != nil {
                Label("Anteprima non disponibile", systemImage: "exclamationmark.triangle").foregroundStyle(.white)
            } else {
                // mentre arriva la versione grande si vede la miniatura sfocata
                ZStack {
                    AsyncImage(url: item.thumbnailURL) { $0.resizable().scaledToFit().blur(radius: 8) } placeholder: { Color.clear }
                    ProgressView().tint(.white)
                }
            }
        }
        .scaleEffect(scale)
        .offset(offset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(MagnificationGesture()
            .onChanged { scale = min(max(lastScale * $0, 1), 5) }
            .onEnded { _ in
                lastScale = scale
                if scale == 1 { reset() }
            })
        // lo spostamento serve solo da ingranditi: a scala 1 il trascinamento resta alla pagina per cambiare foto
        .gesture(DragGesture()
            .onChanged { offset = CGSize(width: lastOffset.width + $0.translation.width,
                                         height: lastOffset.height + $0.translation.height) }
            .onEnded { _ in lastOffset = offset },
            including: scale > 1 ? .all : .subviews)
        .onTapGesture(count: 2) {
            withAnimation(.spring()) {
                if scale > 1 { reset() } else { scale = 2.5; lastScale = 2.5 }
            }
        }
        .onTapGesture(perform: onTap)
        .onDisappear(perform: reset)
        .accessibilityLabel(item.title)
    }

    private func reset() {
        scale = 1
        lastScale = 1
        offset = .zero
        lastOffset = .zero
    }
}
