import Foundation

/// Estrae i JPEG dallo stream liveview Sony: header comune 8 byte + header payload 128 byte + dati + padding.
struct LiveviewParser {
    private var buffer: [UInt8] = []
    private static let startCode: [UInt8] = [0x24, 0x35, 0x68, 0x79]
    private static let headerSize = 8 + 128

    mutating func append(_ chunk: Data) -> [Data] {
        buffer += chunk
        var frames: [Data] = []
        while true {
            guard let start = buffer.firstIndex(of: 0xFF) else { buffer.removeAll(); break }
            if start > 0 { buffer.removeFirst(start) }
            guard buffer.count >= Self.headerSize else { break }
            guard Array(buffer[8..<12]) == Self.startCode else { buffer.removeFirst(); continue }
            let size = Int(buffer[12]) << 16 | Int(buffer[13]) << 8 | Int(buffer[14])
            let total = Self.headerSize + size + Int(buffer[15])
            guard buffer.count >= total else { break }
            if buffer[1] == 0x01 {
                frames.append(Data(buffer[Self.headerSize..<Self.headerSize + size]))
            }
            buffer.removeFirst(total)
        }
        return frames
    }
}
