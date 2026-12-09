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
                    PhotoPage(item: item) { withAnimation(.easeInOut(duration: 0.2)) { chrome.toggle() } }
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
                    Text("Made by ElPuerco").font(.system(size: 9)).foregroundStyle(.white.opacity(0.5))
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

private struct PhotoPage: View {
    let item: CameraItem
    let onTap: () -> Void
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                ZoomableImage(image: image, onTap: onTap)
            } else {
                ZStack {
                    if failed {
                        Label("Anteprima non disponibile", systemImage: "exclamationmark.triangle").foregroundStyle(.white)
                    } else {
                        // mentre arriva la versione grande si vede la miniatura sfocata
                        AsyncImage(url: item.thumbnailURL) { $0.resizable().scaledToFit().blur(radius: 8) } placeholder: { Color.clear }
                        ProgressView().tint(.white)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture(perform: onTap)
            }
        }
        .accessibilityLabel(item.title)
        .task(id: item.id) { await load() }
    }

    private func load() async {
        guard image == nil else { return }
        guard let url = item.previewURL else { failed = true; return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let img = UIImage(data: data) { image = img } else { failed = true }
        } catch {
            if !Task.isCancelled { failed = true } // pagina lasciata a metà: si riprova quando torna visibile
        }
    }
}

/// Zoom e spostamento con UIScrollView, come l'app Foto: con i gesti SwiftUI dentro la TabView lo spostamento andava
/// a scatti. Da ingrandita la foto si sposta; arrivati al bordo lo scorrimento passa alla foto accanto.
private struct ZoomableImage: UIViewRepresentable {
    let image: UIImage
    let onTap: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.delegate = context.coordinator
        scroll.maximumZoomScale = 5
        scroll.showsHorizontalScrollIndicator = false
        scroll.showsVerticalScrollIndicator = false
        scroll.contentInsetAdjustmentBehavior = .never
        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFit
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scroll.addSubview(imageView)
        context.coordinator.imageView = imageView

        let double = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.doubleTap(_:)))
        double.numberOfTapsRequired = 2
        let single = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.singleTap))
        single.require(toFail: double)
        scroll.addGestureRecognizer(double)
        scroll.addGestureRecognizer(single)
        return scroll
    }

    func updateUIView(_ scroll: UIScrollView, context: Context) {
        context.coordinator.onTap = onTap
        guard let imageView = context.coordinator.imageView else { return }
        if imageView.image !== image {
            scroll.setZoomScale(1, animated: false)
            imageView.image = image
        }
        if scroll.zoomScale == 1 { imageView.frame = scroll.bounds }
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        weak var imageView: UIImageView?
        var onTap: () -> Void = {}

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

        @objc func singleTap() { onTap() }

        @objc func doubleTap(_ g: UITapGestureRecognizer) {
            guard let scroll = g.view as? UIScrollView, let imageView else { return }
            if scroll.zoomScale > 1 {
                scroll.setZoomScale(1, animated: true)
            } else {
                // ingrandisce 2,5× attorno al punto toccato
                let p = g.location(in: imageView)
                let size = CGSize(width: scroll.bounds.width / 2.5, height: scroll.bounds.height / 2.5)
                scroll.zoom(to: CGRect(x: p.x - size.width / 2, y: p.y - size.height / 2,
                                       width: size.width, height: size.height), animated: true)
            }
        }
    }
}
