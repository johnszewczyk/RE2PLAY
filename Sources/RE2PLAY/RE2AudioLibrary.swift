import Foundation

enum RE2AudioLibrary {
    static func recording(for name: String, in sources: [String: URL]) -> URL? {
        let key = name.uppercased()
        return sources[key] ?? sources[key.replacingOccurrences(of: "_", with: "")]
    }

    static func scan(at root: URL) -> (sequences: [SequenceInfo], sapURLs: [String: URL]) {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .isRegularFileKey]
        guard let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: Array(keys),
                                                          options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return ([], [:]) }
        var sequences: [SequenceInfo] = []
        var sapURLs: [String: URL] = [:]
        for case let url as URL in files {
            let ext = url.pathExtension.uppercased()
            guard ext == "BGM" || ext == "SAP",
                  let values = try? url.resourceValues(forKeys: keys), values.isRegularFile == true else { continue }
            if ext == "SAP" {
                let base = url.deletingPathExtension().lastPathComponent.uppercased()
                sapURLs[base] = url
                sapURLs[base.replacingOccurrences(of: "_", with: "")] = url
            } else if let handle = try? FileHandle(forReadingFrom: url) {
                defer { try? handle.close() }
                let data: Data
                do { data = try handle.read(upToCount: 16) ?? Data() }
                catch { continue }
                let sig = String(decoding: data.prefix(4), as: UTF8.self)
                let header = data.map { String(format: "%02x", $0) }.joined(separator: " ")
                sequences.append(SequenceInfo(url: url, size: values.fileSize ?? data.count, signature: sig, header: header))
            }
        }
        return (sequences.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }, sapURLs)
    }
}

/// Monotonic identity, independent of track identity or mode, for rejecting stale async completions.
struct RE2PlaybackRequest {
    private var generation: UInt64 = 0

    mutating func begin() -> UInt64 {
        invalidate()
        return generation
    }

    mutating func invalidate() { generation &+= 1 }
    func current(_ request: UInt64) -> Bool { request == generation }
}
