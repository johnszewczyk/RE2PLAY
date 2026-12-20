import Foundation

/// Pure Swift ISO9660 & CD-ROM Mode 2 sector deframer for Redump disc images (.bin/.iso).
/// Reads raw 2,352-byte sectors, strips the 24-byte Mode 2 sync/headers, and extracts
/// clean 2,048-byte user data payloads for .BGM, .SAP, and ZMOVIE video cutscenes.
public struct RE2DiscReader {
    public static let sectorSize = 2352
    public static let userOffset = 24
    public static let userSize = 2048

    public struct ExtractedDiscInfo {
        public let name: String
        public let outputDirectory: URL
        public let bgmCount: Int
        public let sapCount: Int
        public let movieCount: Int
    }

    /// Tests whether a file is a valid CD-ROM Mode 2 disc image by verifying LBA 16 PVD.
    public static func isMode2Image(url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        let pvdOffset = UInt64(16 * sectorSize + userOffset)
        guard (try? handle.seek(toOffset: pvdOffset)) != nil else { return false }
        guard let data = try? handle.read(upToCount: 6) else { return false }
        // Type 1 + "CD001"
        return data.count >= 6 && data[0] == 0x01 && String(decoding: data[1..<6], as: UTF8.self) == "CD001"
    }

    /// Extracts all .BGM, .SAP, and ZMOVIE files from a Redump disc image.
    public static func extractDisc(
        from imageURL: URL,
        to destDir: URL,
        progressHandler: ((Double, String) -> Void)? = nil
    ) throws -> ExtractedDiscInfo {
        let handle = try FileHandle(forReadingFrom: imageURL)
        defer { try? handle.close() }
        let totalSectors = Int(try handle.seekToEnd() / UInt64(sectorSize))
        let outputRoot = destDir.standardizedFileURL.resolvingSymlinksInPath()
        func invalid(_ description: String) -> NSError {
            NSError(domain: "RE2DiscReader", code: 2, userInfo: [NSLocalizedDescriptionKey: description])
        }
        func validateExtent(lba: Int, size: Int) throws {
            let sectors = (size + userSize - 1) / userSize
            guard lba >= 0, size >= 0, lba < totalSectors, sectors <= totalSectors - lba else {
                throw invalid("Disc entry has an out-of-range extent")
            }
        }

        func readUserSector(lba: Int) throws -> Data {
            try validateExtent(lba: lba, size: userSize)
            let offset = UInt64(lba * sectorSize + userOffset)
            try handle.seek(toOffset: offset)
            guard let data = try handle.read(upToCount: userSize), data.count == userSize else {
                throw NSError(domain: "RE2DiscReader", code: 1, userInfo: [NSLocalizedDescriptionKey: "Short sector at LBA \(lba)"])
            }
            return data
        }

        func readExtent(lba: Int, size: Int) throws -> Data {
            try validateExtent(lba: lba, size: size)
            var result = Data()
            result.reserveCapacity(size)
            var currentLBA = lba
            while result.count < size {
                let sector = try readUserSector(lba: currentLBA)
                let remaining = size - result.count
                if remaining < userSize {
                    result.append(sector.prefix(remaining))
                } else {
                    result.append(sector)
                }
                currentLBA += 1
            }
            return result
        }

        // 1. Read Primary Volume Descriptor at LBA 16
        let pvd = try readUserSector(lba: 16)
        guard pvd[0] == 1, pvd[6] == 1, pvd[156] >= 34,
              String(decoding: pvd[1..<6], as: UTF8.self) == "CD001" else {
            throw invalid("The selected file is not a supported raw Mode 2 ISO9660 disc image")
        }
        let rootLBA = Int(pvd[158]) | (Int(pvd[159]) << 8) | (Int(pvd[160]) << 16) | (Int(pvd[161]) << 24)
        let rootSize = Int(pvd[166]) | (Int(pvd[167]) << 8) | (Int(pvd[168]) << 16) | (Int(pvd[169]) << 24)

        struct Entry {
            let lba: Int
            let size: Int
            let path: String
        }

        var filesToExtract: [Entry] = []
        var directoryExtents = Set<Int>()
        var outputNames = Set<String>()
        var outputBytes = 0

        func scanDir(lba: Int, size: Int, prefix: String, depth: Int = 0) throws {
            guard depth < 32, size > 0, size <= 16 * 1024 * 1024,
                  directoryExtents.count < 8192, directoryExtents.insert(lba).inserted else {
                throw invalid("Invalid or repeated disc directory")
            }
            let dirData = try readExtent(lba: lba, size: size)
            var pos = 0
            while pos < size {
                let len = Int(dirData[pos])
                if len == 0 {
                    pos = ((pos / userSize) + 1) * userSize
                    continue
                }
                guard len >= 34, pos + len <= dirData.count,
                      pos % userSize + len <= userSize else {
                    throw invalid("Invalid disc directory entry length")
                }
                let recLBA = Int(dirData[pos + 2]) | (Int(dirData[pos + 3]) << 8) | (Int(dirData[pos + 4]) << 16) | (Int(dirData[pos + 5]) << 24)
                let recSize = Int(dirData[pos + 10]) | (Int(dirData[pos + 11]) << 8) | (Int(dirData[pos + 12]) << 16) | (Int(dirData[pos + 13]) << 24)
                let flags = dirData[pos + 25]
                let isDir = (flags & 0x02) != 0
                let nameLen = Int(dirData[pos + 32])
                guard nameLen > 0, 33 + nameLen <= len else {
                    throw invalid("Invalid disc directory entry name length")
                }
                let rawName = dirData.subdata(in: (pos + 33)..<(pos + 33 + nameLen))
                var nameStr = String(decoding: rawName, as: UTF8.self)
                if let semi = nameStr.firstIndex(of: ";") {
                    nameStr = String(nameStr[..<semi])
                }

                if nameStr != "\0" && nameStr != "\u{01}" && !nameStr.isEmpty {
                    guard nameStr != ".", nameStr != "..",
                          !nameStr.contains("/"), !nameStr.contains("\\"),
                          !nameStr.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else {
                        throw invalid("Invalid character in disc filename")
                    }
                    let fullPath = prefix.isEmpty ? nameStr : "\(prefix)/\(nameStr)"
                    if isDir {
                        try scanDir(lba: recLBA, size: recSize, prefix: fullPath, depth: depth + 1)
                    } else {
                        let upper = fullPath.uppercased()
                        if upper.hasSuffix(".BGM") || upper.hasSuffix(".SAP") || upper.contains("ZMOVIE") || upper.hasSuffix(".AVI") {
                            try validateExtent(lba: recLBA, size: recSize)
                            guard outputNames.insert(upper).inserted,
                                  filesToExtract.count < 8192,
                                  recSize <= totalSectors * userSize - outputBytes else {
                                throw invalid("Invalid or excessive disc outputs")
                            }
                            outputBytes += recSize
                            filesToExtract.append(Entry(lba: recLBA, size: recSize, path: fullPath))
                        }
                    }
                }
                pos += len
            }
        }

        try scanDir(lba: rootLBA, size: rootSize, prefix: "")

        var bgmCount = 0
        var sapCount = 0
        var movieCount = 0
        let total = max(1, filesToExtract.count)
        let fm = FileManager.default

        for (i, entry) in filesToExtract.enumerated() {
            let outURL = outputRoot.appendingPathComponent(entry.path).standardizedFileURL
            let parent = outURL.deletingLastPathComponent()
            let resolvedParent = parent.resolvingSymlinksInPath()
            guard resolvedParent.path == outputRoot.path || resolvedParent.path.hasPrefix(outputRoot.path + "/"),
                  outURL.resolvingSymlinksInPath().path == outURL.path else {
                throw invalid("Disc output must stay within its destination folder")
            }
            try fm.createDirectory(at: parent, withIntermediateDirectories: true)
            let scratch = parent.appendingPathComponent(".re2play-\(UUID().uuidString).part")
            guard fm.createFile(atPath: scratch.path, contents: nil) else {
                throw invalid("Could not create disc output file")
            }
            defer { try? fm.removeItem(at: scratch) }
            let output = try FileHandle(forWritingTo: scratch)
            defer { try? output.close() }
            var remaining = entry.size
            var sectorNumber = entry.lba
            while remaining > 0 {
                let data = try readUserSector(lba: sectorNumber)
                try output.write(contentsOf: data.prefix(min(userSize, remaining)))
                remaining -= min(userSize, remaining)
                sectorNumber += 1
            }
            try output.close()
            if fm.fileExists(atPath: outURL.path) {
                _ = try fm.replaceItemAt(outURL, withItemAt: scratch)
            } else {
                try fm.moveItem(at: scratch, to: outURL)
            }

            let upper = entry.path.uppercased()
            if upper.hasSuffix(".BGM") { bgmCount += 1 }
            else if upper.hasSuffix(".SAP") { sapCount += 1 }
            else { movieCount += 1 }

            let pct = Double(i + 1) / Double(total)
            progressHandler?(pct, outURL.lastPathComponent)
        }

        return ExtractedDiscInfo(
            name: imageURL.deletingPathExtension().lastPathComponent,
            outputDirectory: destDir,
            bgmCount: bgmCount,
            sapCount: sapCount,
            movieCount: movieCount
        )
    }
}
