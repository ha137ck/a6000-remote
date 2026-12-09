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
        // in fondo a ogni schermata, richiesto dall'utente: nella striscia sotto la barra, sopra l'indicatore Home
        .overlay(alignment: .bottom) { MadeBy().ignoresSafeArea(edges: .bottom) }
        .task { await refresh() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { await refresh() } }
        }
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case nil:
            home(searching: true)
        case .transfer(let host):
            ImportView(host: host).id(host)
        case .remote(let endpoint):
            RemoteView(endpoint: endpoint).id(endpoint)
        case .unreachable:
            home(searching: false)
        }
    }

    private func home(searching: Bool) -> some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "camera.aperture")
                .font(.system(size: 56, weight: .light))
                .foregroundColor(.accentColor)
                .padding(28)
                .background(Circle().fill(Color.accentColor.opacity(0.12)))
            VStack(spacing: 6) {
                Text("a6000").font(.largeTitle.bold())
                Text(searching ? "Ricerca fotocamera…" : "Fotocamera non trovata").foregroundStyle(.secondary)
            }
            if searching {
                ProgressView()
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    step(1, "Sulla fotocamera avvia **Invia a smartphone** per importare le foto, o **Smart Remote incorporato** per scattare.")
                    step(2, "Su iPhone, in Impostazioni → Wi-Fi, scegli la rete **DIRECT-…** della fotocamera.")
                    step(3, "Torna qui e tocca Riprova.")
                }
                .padding()
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                Button { Task { await refresh() } } label: {
                    Label("Riprova", systemImage: "arrow.clockwise").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            Spacer()
        }
        .padding()
    }

    private func step(_ n: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(n)").font(.subheadline.bold()).foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.accentColor))
            Text(text).font(.subheadline)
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

struct MadeBy: View {
    var body: some View {
        // shortcut: su iPhone senza indicatore Home (es. SE) non c'è striscia libera e la scritta tocca la barra in basso
        Text("Made by ElPuerco")
            .font(.system(size: 9))
            .foregroundStyle(.secondary)
            .padding(.bottom, 20)
            .allowsHitTesting(false)
    }
}
