import Foundation

@MainActor
final class DiagLog: ObservableObject {
    static let shared = DiagLog()

    @Published private(set) var lines: [String] = []
    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    func add(_ s: String) {
        lines.append("\(formatter.string(from: Date())) \(s)")
        if lines.count > 300 { lines.removeFirst(lines.count - 300) }
    }

    func clear() { lines.removeAll() }

    var text: String { lines.joined(separator: "\n") }
}
