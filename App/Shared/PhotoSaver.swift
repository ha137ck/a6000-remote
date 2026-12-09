import Foundation
import Photos

enum PhotoSaver {
    static func ensureAccess() async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        return status == .authorized || status == .limited
    }

    /// Scarica il file così com'è e lo salva nel Rullino senza ricomprimerlo (EXIF intatti).
    static func downloadAndSave(_ url: URL) async throws {
        var req = URLRequest(url: url)
        req.timeoutInterval = 60
        let (tmp, resp) = try await URLSession.shared.download(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(url.pathExtension.isEmpty ? "JPG" : url.pathExtension)
        defer { try? FileManager.default.removeItem(at: file) }
        try FileManager.default.moveItem(at: tmp, to: file)
        await DiagLog.shared.add("DOWNLOAD \(url.absoluteString) → \(code)")
        guard (200..<300).contains(code) else { throw HTTPError.status(code, body: "") }

        try await PHPhotoLibrary.shared().performChanges {
            let options = PHAssetResourceCreationOptions()
            options.shouldMoveFile = true
            PHAssetCreationRequest.forAsset().addResource(with: .photo, fileURL: file, options: options)
        }
    }
}
