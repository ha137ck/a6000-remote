import SwiftUI

struct DiagnosticsView: View {
    @ObservedObject private var log = DiagLog.shared

    var body: some View {
        ScrollView {
            Text(log.text.isEmpty ? "Nessuna chiamata registrata" : log.text)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle("Diagnostica")
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                Button("Copia log") { UIPasteboard.general.string = log.text }
                Spacer()
                Button("Svuota", role: .destructive) { log.clear() }
            }
        }
    }
}
