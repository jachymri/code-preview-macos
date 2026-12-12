import Foundation

/// Reads the start of a file as text, refusing files that look binary.
enum FileLoader {
    enum Error: Swift.Error {
        case binary
    }

    struct File {
        let text: String
        /// Size of the whole file on disk.
        let byteCount: Int
        /// True when only the first `maxBytes` were read.
        let truncated: Bool
    }

    /// Enough for any source file people read by eye; keeps previews instant.
    static let maxBytes = 2 * 1024 * 1024

    static func load(_ url: URL) throws -> File {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var data = try handle.read(upToCount: maxBytes + 1) ?? Data()
        let truncated = data.count > maxBytes
        if truncated { data = data.prefix(maxBytes) }

        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? data.count
        guard let text = decode(data, truncated: truncated) else { throw Error.binary }
        return File(text: text, byteCount: size, truncated: truncated)
    }

    static func decode(_ data: Data, truncated: Bool) -> String? {
        if data.isEmpty { return "" }

        // Binary property lists are shown as the XML they stand for.
        if !truncated, data.starts(with: Array("bplist00".utf8)),
           let plist = try? PropertyListSerialization.propertyList(from: data, format: nil),
           let xml = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) {
            return String(data: xml, encoding: .utf8)
        }

        // UTF-16 with a byte-order mark (some Windows and Xcode .strings files).
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            return String(data: data, encoding: .utf16)
        }

        // A NUL byte in the first 8 KB is the usual sign of a binary file.
        if data.prefix(8192).contains(0) { return nil }

        var utf8 = data
        if utf8.starts(with: [0xEF, 0xBB, 0xBF]) { utf8 = utf8.dropFirst(3) }
        if let text = String(data: utf8, encoding: .utf8) { return text }

        // The cut may have landed inside a multi-byte character.
        if truncated {
            for trim in 1...3 where utf8.count > trim {
                if let text = String(data: utf8.dropLast(trim), encoding: .utf8) { return text }
            }
        }

        // Legacy 8-bit text (Latin-1 / Windows-1252) always decodes.
        return String(data: data, encoding: .windowsCP1252) ?? String(data: data, encoding: .isoLatin1)
    }
}
