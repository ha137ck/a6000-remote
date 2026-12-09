import SwiftUI

struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var mode: CameraMode?
    @State private var detecting = false

    var body: some View {
        NavigationStack {
            content
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        NavigationLink { DiagnosticsView() } label: { Image(systemName: "stethoscope") }
                            .accessibilityLabel("Diagnostica")
                    }
                }
        }
        .task { await refresh() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { await refresh() } }
        }
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case nil:
            ProgressView("Ricerca fotocamera…")
        case .transfer(let host):
            ImportView(host: host).id(host)
        case .remote(let endpoint):
            RemoteView(endpoint: endpoint).id(endpoint)
        case .unreachable:
            VStack(spacing: 16) {
                Image(systemName: "camera.badge.ellipsis").font(.system(size: 48)).foregroundStyle(.secondary)
                Text("Collegati al Wi-Fi della fotocamera e attiva *Invia a smartphone* o *Smart Remote incorporato*")
                    .multilineTextAlignment(.center)
                Button("Riprova") { Task { await refresh() } }
                    .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }

    private func refresh() async {
        // Un solo rilevamento alla volta: il server della fotocamera regge male richieste in parallelo.
        guard !detecting else { return }
        detecting = true
        defer { detecting = false }
        let detected = await detectMode()
        if detected != mode { mode = detected }
    }
}
