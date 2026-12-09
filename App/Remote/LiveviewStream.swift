import UIKit

/// Legge lo stream HTTP continuo del liveview e consegna l'ultimo frame di ogni chunk sul main thread.
final class LiveviewStream: NSObject, URLSessionDataDelegate {
    private var parser = LiveviewParser()
    private var session: URLSession?
    private let onFrame: (UIImage) -> Void

    init(onFrame: @escaping (UIImage) -> Void) {
        self.onFrame = onFrame
    }

    func start(_ url: URL) {
        stop()
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 3600
        config.timeoutIntervalForResource = 24 * 3600
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        session = URLSession(configuration: config, delegate: self, delegateQueue: queue)
        session?.dataTask(with: url).resume()
    }

    func stop() {
        session?.invalidateAndCancel()
        session = nil
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard let last = parser.append(data).last, let image = UIImage(data: last) else { return }
        DispatchQueue.main.async { self.onFrame(image) }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let msg = "LIVEVIEW terminato: \(error?.localizedDescription ?? "fine stream")"
        Task { await DiagLog.shared.add(msg) }
    }
}
