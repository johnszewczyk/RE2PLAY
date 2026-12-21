import CryptoKit
import Foundation

/// A research selection. File identity stays separate from sequence, bank and reference.
struct SUBStudy: Hashable, Sendable {
    let index: Int
    let count: Int
    let bank: URL?
    let reference: URL?
    let related: String?
    let finding: String?

    var bankLabel: String { bank?.lastPathComponent ?? "Embedded" }
    var summary: String {
        let recording = reference.map { "Candidate • " + $0.lastPathComponent } ?? "No reviewed SAP"
        return "Sequence \(index + 1) of \(count)   ·   Bank • \(bankLabel)   ·   \(recording)"
    }

    /// Candidates from docs/sub-study.md. Never infer a recording from the numeric suffix.
    static func rows(files: [SequenceInfo], recordings: [String: URL]) -> [SequenceInfo] {
        var result: [SequenceInfo] = []
        var fingerprints: [URL: String] = [:]
        func known(_ url: URL) -> Bool {
            let key = url.lastPathComponent.uppercased()
            guard let expected = SUBEvidence.fingerprints[key] else { return false }
            if fingerprints[url] == nil, let data = try? Data(contentsOf: url, options: .mappedIfSafe) {
                fingerprints[url] = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            }
            return fingerprints[url] == expected
        }

        for item in files where item.name.uppercased().hasPrefix("SUB_") {
            if Task.isCancelled { return [] }
            guard let parsed = try? BGMParser.parse(url: item.url, includeSoundBanks: false) else { continue }
            let stem = item.name.uppercased()
            let directory = item.url.deletingLastPathComponent()
            for (index, sequence) in parsed.sequences.enumerated() where sequence.noteCount > 0 {
                let key = "\(stem)_\(index)"
                var donor: URL?
                var reference: URL?
                var related: String?
                var finding: String?
                if known(item.url) {
                    func companion(_ stem: String) -> Bool {
                        files.contains { $0.baseName == stem && $0.url.deletingLastPathComponent() == directory && known($0.url) }
                    }
                    switch key {
                    case "SUB_00_0":
                        finding = "PS1 driver replay • All 93 notes select MAIN01 via bank 5. Loop length is 12 seconds."
                    case "SUB_1D_0" where companion("SUB_36"):
                        related = "SUB_36-S1"
                        finding = "PS1 driver replay • Bank 6 resolves 56 of 110 notes. SUB_36 uses the same sequence and resolves all 110."
                    case "SUB_36_0" where companion("SUB_1D"):
                        related = "SUB_1D-S1"
                        finding = "The same events in SUB_1D lose 54 notes with its own bank. This bank covers all 110."
                    case "SUB_1B_0":
                        finding = "Bank 6 lacks program 2. Programs 0 and 1 start muted. This preview ignores program volume. MAIN0F is a partial match."
                    case "SUB_3E_0" where companion("SUB_0E"):
                        related = "SUB_0E-S1"
                        finding = "All 27 note attacks also occur in SUB_0E after correcting for tick resolution. SUB10 is a longer recording."
                    default: break
                    }
                    if key == "SUB_00_0" {
                        donor = files.first {
                            $0.name.uppercased() == "MAIN01" && $0.url.deletingLastPathComponent() == directory && known($0.url)
                        }?.url
                    }
                    if let link = SUBEvidence.recordings[key], let url = recordings[link],
                       url.deletingLastPathComponent() == directory, known(url) {
                        reference = url
                    }
                }
                var row = item
                row.study = SUBStudy(index: index, count: parsed.sequences.count, bank: donor, reference: reference,
                                      related: related, finding: finding)
                result.append(row)
            }
        }
        return result
    }
}

extension SequenceInfo {
    /// Select before deriving timing or playing audio. Only the VAB source may change.
    func playbackFile() throws -> BGMFile {
        if let room { return try room.focus.file() }
        let file = try BGMParser.parse(url: url)
        guard let study else { return file }
        guard file.sequences.indices.contains(study.index) else { throw BGMParseError.missingSequence }
        let bank = try study.bank.map { try BGMParser.parse(url: $0) } ?? file
        return BGMFile(url: bank.url, sequences: [file.sequences[study.index]], vabs: bank.vabs, index: bank.index)
    }

    func recording(in sources: [String: URL]) -> URL? {
        if let room { return room.recordings[room.reference] }
        if let study { return study.reference }
        return RE2AudioLibrary.recording(for: name, in: sources)
    }
}
