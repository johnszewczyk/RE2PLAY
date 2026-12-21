import Foundation

// RE2PLAY BGM parser.
//
// Resident Evil 2 PC `.BGM` files are self-contained containers holding:
//   1. one or more `pQES` sequence tracks (MIDI-like, running status, VLQ deltas),
//   2. a trailing `pBAV` VAB sample bank (version 7, little-endian).
//
// Sequence format (validated against Valley Bell's seq2mid and VGMTrans):
//   offset 0x00  "pQES"
//   offset 0x04  format/tracks words (version)
//   offset 0x08  resolution (ticks per quarter note, big-endian)
//   offset 0x0A  tempo, microseconds per quarter note (3 bytes, big-endian)
//   offset 0x0D  rhythm: numerator + 2^n denominator
//   offset 0x0F  score data (events), terminated by FF 2F 00
//
// Loop semantics (CC 99 = NRPN MSB):
//   value 20  = loop start
//   value 30  = loop forever (jump back to loop start)

struct BGMNoteCounts {
    let notes: Int
    let noteOffs: Int
    let controls: Int
    let programChanges: Int
    let pitchBends: Int
    let metaEvents: Int
}

enum BGMEventKind: String {
    case noteOn = "Note On"
    case noteOff = "Note Off"
    case controlChange = "Control Change"
    case programChange = "Program Change"
    case pitchBend = "Pitch Bend"
    case channelPressure = "Channel Pressure"
    case meta = "Meta"
    case sysex = "SysEx"
}

struct BGMEvent: Identifiable, Hashable {
    let tick: Int
    let kind: BGMEventKind
    let channel: Int
    let a: Int
    let b: Int

    var id: Int { tick << 16 | kind.hashValue & 0xffff }

    var description: String {
        switch kind {
        case .noteOn: return "Note \(a) vel \(b)"
        case .noteOff: return "Note \(a) off"
        case .controlChange: return "CC \(a) = \(b)"
        case .programChange: return "Program \(a)"
        case .pitchBend: return "Bend \(a)"
        case .channelPressure: return "Pressure \(a)"
        case .meta: return "Meta \(String(format: "%02X", a))"
        case .sysex: return "SysEx"
        }
    }
}

struct BGMSequence {
    let offset: Int
    let version: Int
    let resolution: Int          // TPQN
    let tempo: Int               // us / quarter
    let numerator: Int
    let denominatorExponent: Int
    let events: [BGMEvent]
    let loopStartTick: Int?
    let loopEndTick: Int?
    let totalTicks: Int
    let endsCleanly: Bool
    let endOffset: Int
    let maxParseByte: Int        // first byte reached by the running parser
    let divergedAt: Int?         // byte offset where the event stream became unparseable
    let loopMarkerOffsets: [Int] // raw CC 99 (loop start=20 / forever=30) byte offsets, scan fallback

    var timeSignatureNumerator: Int { numerator }
    var timeSignatureDenominator: Int { 1 << denominatorExponent }
    var bpm: Double { tempo > 0 ? 60_000_000.0 / Double(tempo) : 0 }
    var durationSeconds: Double {
        guard resolution > 0 else { return 0 }
        return Double(totalTicks) / Double(resolution) * Double(tempo) / 1_000_000.0
    }
    var hasUnparsedSection: Bool { divergedAt != nil }
    var noteCount: Int { events.filter { $0.kind == .noteOn }.count }
    var noteOffCount: Int { events.filter { $0.kind == .noteOff }.count }
    var programCount: Int { events.filter { $0.kind == .programChange }.count }
    var pitchBendCount: Int { events.filter { $0.kind == .pitchBend }.count }
    var channelsUsed: [Int] {
        Array(Set(events.filter { $0.kind == .noteOn || $0.kind == .noteOff }.map { $0.channel })).sorted()
    }
    var loopStartSeconds: Double? {
        guard let t = loopStartTick, resolution > 0 else { return nil }
        return Double(t) / Double(resolution) * Double(tempo) / 1_000_000.0
    }
    var loopEndSeconds: Double? {
        guard let t = loopEndTick ?? (endsCleanly ? totalTicks : nil), resolution > 0 else { return nil }
        return Double(t) / Double(resolution) * Double(tempo) / 1_000_000.0
    }
    var loopDurationSeconds: Double? {
        guard let s = loopStartSeconds, let e = loopEndSeconds, e > s else { return nil }
        return e - s
    }
}

struct VABProgram {
    let index: Int
    let numTones: Int
    let volume: Int
    let priority: Int
    let mode: Int
    let pan: Int
}

struct VABTone {
    let priority: Int
    let reverb: Bool
    let centerKey: Int
    let shift: Int
    let bendDown, bendUp: Int
    let keyLow: Int
    let keyHigh: Int
    let adsr1: Int
    let adsr2: Int
    let program: Int
    let sampleIndex: Int
    let volume: Int
    let pan: Int
}

struct BGMVAB {
    let offset: Int
    let version: Int
    let bankID: Int
    let fileSize: Int
    let numPrograms: Int
    let numTones: Int
    let numVAGs: Int
    let masterVolume: Int
    let masterPan: Int
    let programs: [VABProgram]
    let tones: [VABTone]
    let waveformSizes: [Int]

    var usedPrograms: [VABProgram] { programs.filter { $0.numTones > 0 } }
}

struct BGMIndex {
    let kind: String
    let footerOffset: Int
    let sequenceOffsets: [Int]
    let vhOffset: Int
    let vbOffset: Int
}

struct BGMFile {
    let url: URL
    let sequences: [BGMSequence]
    let vabs: [BGMVAB]
    let index: BGMIndex?

    /// Match the synthesizer’s default sequence selection for inspection and playback.
    var primarySequence: BGMSequence? { sequences.max { $0.events.count < $1.events.count } }

    /// Count note-on requests that cannot resolve to a program in this cue's local bank.
    /// This measures program coverage only. It cannot confirm sample or game routing.
    var missingProgramNotes: Int {
        guard let sequence = primarySequence else { return 0 }
        let available = Set(vabs.first?.tones.map(\.program) ?? [])
        var programs: [Int: Int] = [:]
        var missing = 0
        for event in sequence.events {
            switch event.kind {
            case .programChange: programs[event.channel] = event.a
            case .noteOn:
                if !available.contains(programs[event.channel, default: 0]) { missing += 1 }
            default: break
            }
        }
        return missing
    }

    var containerValid: Bool { !sequences.isEmpty }

    // Counts for MAIN files (1 seq) and SUB files (2 seq) match convention.
    var isConventional: Bool {
        let name = url.deletingPathExtension().lastPathComponent.uppercased()
        let expected = name.hasPrefix("SUB") ? 2 : 1
        return sequences.count == expected
    }
}

enum BGMParseError: Error, LocalizedError {
    case notReadable
    case missingSequence

    var errorDescription: String? {
        switch self {
        case .notReadable: return "Unable to read BGM file"
        case .missingSequence: return "No pQES sequence found in BGM file"
        }
    }
}

enum BGMParser {

    private static let seqMagic: [UInt8] = Array("pQES".utf8)
    private static let vabMagic: [UInt8] = Array("pBAV".utf8)

    static func parse(url: URL, includeSoundBanks: Bool = true) throws -> BGMFile {
        guard let data = try? Data(contentsOf: url) else { throw BGMParseError.notReadable }
        let bytes = [UInt8](data)

        let index = parseFooter(bytes)
        var seqOffsets: [Int] = []
        var vabOffsets: [Int] = []
        // Keep the source-only duration index free of any bank parsing or sample decoding.
        if index == nil {
            var i = 0
            while i + 4 <= bytes.count {
                if bytes[i] == 112 {
                    if bytes[i+1] == 81 && bytes[i+2] == 69 && bytes[i+3] == 83 { seqOffsets.append(i) }
                    if bytes[i+1] == 66 && bytes[i+2] == 65 && bytes[i+3] == 86 { vabOffsets.append(i) }
                }
                i += 1
            }
            guard !seqOffsets.isEmpty else { throw BGMParseError.missingSequence }
        }
        let indexedSequenceOffsets = index?.sequenceOffsets ?? seqOffsets
        let indexedVABOffsets = index.map { [$0.vhOffset] } ?? vabOffsets

        var sequences: [BGMSequence] = []
        for off in indexedSequenceOffsets {
            let end: Int
            if let index {
                end = index.sequenceOffsets.first(where: { $0 > off }) ?? index.vhOffset
            } else {
                let endCandidates = (seqOffsets + vabOffsets).filter { $0 > off } + [bytes.count]
                end = endCandidates.min() ?? bytes.count
            }
            guard off + 15 <= end else { throw BGMParseError.missingSequence }
            sequences.append(parseSequence(bytes, at: off, regionEnd: end))
        }

        var vabs: [BGMVAB] = []
        for off in indexedVABOffsets where includeSoundBanks {
            if let vab = parseVAB(bytes, at: off, indexed: index != nil) { vabs.append(vab) }
        }

        return BGMFile(url: url, sequences: sequences, vabs: vabs, index: index)
    }

    static func playlistDuration(url: URL, sequenceIndex: Int? = nil) -> (seconds: Int, loopBoundary: Bool)? {
        guard let file = try? parse(url: url, includeSoundBanks: false) else { return nil }
        let selection: BGMSequence?
        if let i = sequenceIndex {
            guard file.sequences.indices.contains(i) else { return nil }
            selection = file.sequences[i]
        } else {
            selection = file.primarySequence
        }
        guard let seq = selection,
              seq.resolution > 0, seq.tempo > 0 else { return nil }
        let loopBoundary = seq.loopStartTick.flatMap { start in
            seq.loopEndTick.map { $0 > start }
        } ?? false
        guard let seconds = loopBoundary ? seq.loopEndSeconds : (seq.endsCleanly ? seq.durationSeconds : nil),
              seconds.isFinite, seconds > 0, seconds <= 86_400 else { return nil }
        return (Int(seconds.rounded()), loopBoundary)
    }

    // MARK: - Sequence

    private static func readU16BE(_ b: [UInt8], _ off: Int) -> Int {
        Int(b[off]) << 8 | Int(b[off+1])
    }

    private static func parseSequence(_ bytes: [UInt8], at offset: Int, regionEnd: Int) -> BGMSequence {
        let version = (Int(bytes[offset+4]) << 24) | (Int(bytes[offset+5]) << 16)
            | (Int(bytes[offset+6]) << 8) | Int(bytes[offset+7])
        let resolution = readU16BE(bytes, offset + 8)
        let tempo = (Int(bytes[offset+10]) << 16) | (Int(bytes[offset+11]) << 8) | Int(bytes[offset+12])
        let numerator = Int(bytes[offset+13])
        let denominatorExponent = Int(bytes[offset+14])

        var pos = offset + 15
        var lastStatus: Int? = nil
        var tick = 0
        var events: [BGMEvent] = []
        var loopStart: Int? = nil
        var loopEnd: Int? = nil
        var endsCleanly = true
        var endOffset = pos
        var divergedAt: Int? = nil

        // Guard against runaway VLQ deltas that can occur when a sequence contains
        // an unparseable embedded section (observed at 0x800 in some files).
        var overrun = false
        var diverged = false

        while pos < min(regionEnd, bytes.count) {
            // VLQ delta
            var delta = 0
            var guardCount = 0
            while pos < bytes.count {
                let byte = bytes[pos]
                pos += 1
                delta = (delta << 7) | Int(byte & 0x7f)
                if delta > 0xFFFFFF || guardCount > 6 {
                    overrun = true
                    break
                }
                guardCount += 1
                if byte & 0x80 == 0 { break }
            }
            if overrun {
                // The delta consumed bytes it should not have; the stream diverged.
                diverged = true
                divergedAt = pos
                endsCleanly = false
                break
            }
            tick += delta
            if pos >= min(regionEnd, bytes.count) { break }

            let byte = bytes[pos]
            let status: Int
            if byte >= 0x80 {
                status = Int(byte)
                lastStatus = status
                pos += 1
            } else {
                guard let running = lastStatus else { endsCleanly = false; divergedAt = pos; diverged = true; break }
                status = running
            }

            let top = status & 0xf0
            let channel = status & 0x0f
            let eventStart = pos

            func readByte() -> Int? {
                guard pos < min(regionEnd, bytes.count) else { return nil }
                let v = Int(bytes[pos]); pos += 1; return v
            }

            switch top {
            case 0x90:
                guard let note = readByte(), let vel = readByte() else { endsCleanly = false; divergedAt = pos; diverged = true; break }
                if vel > 0 {
                    events.append(BGMEvent(tick: tick, kind: .noteOn, channel: channel, a: note, b: vel))
                } else {
                    events.append(BGMEvent(tick: tick, kind: .noteOff, channel: channel, a: note, b: 0))
                }
            case 0x80:
                guard let note = readByte(), let vel = readByte() else { endsCleanly = false; divergedAt = pos; diverged = true; break }
                events.append(BGMEvent(tick: tick, kind: .noteOff, channel: channel, a: note, b: vel))
            case 0xb0:
                guard let cc = readByte(), let val = readByte() else { endsCleanly = false; divergedAt = pos; diverged = true; break }
                if cc == 99 {
                    if val == 20 { loopStart = tick }
                    else if val == 30 { loopEnd = tick }
                }
                events.append(BGMEvent(tick: tick, kind: .controlChange, channel: channel, a: cc, b: val))
            case 0xc0:
                guard let prog = readByte() else { endsCleanly = false; divergedAt = pos; diverged = true; break }
                events.append(BGMEvent(tick: tick, kind: .programChange, channel: channel, a: prog, b: 0))
            case 0xd0:
                guard let val = readByte() else { endsCleanly = false; divergedAt = pos; diverged = true; break }
                events.append(BGMEvent(tick: tick, kind: .channelPressure, channel: channel, a: val, b: 0))
            case 0xe0:
                guard let lsb = readByte(), let msb = readByte() else { endsCleanly = false; divergedAt = pos; diverged = true; break }
                events.append(BGMEvent(tick: tick, kind: .pitchBend, channel: channel, a: msb * 128 + lsb, b: 0))
            case 0xf0:
                if status == 0xff {
                    guard let metaType = readByte(), let metaLen = readByte() else { endsCleanly = false; divergedAt = pos; diverged = true; break }
                    events.append(BGMEvent(tick: tick, kind: .meta, channel: 0, a: metaType, b: metaLen))
                    if pos + metaLen > min(regionEnd, bytes.count) { endsCleanly = false; divergedAt = pos; diverged = true; break }
                    pos += metaLen
                    if metaType == 0x2f {
                        endOffset = pos
                        diverged = true  // reuse as "stop parsing" flag after EOT
                        break
                    }
                } else if status == 0xf0 || status == 0xf7 {
                    guard let len = readByte() else { endsCleanly = false; divergedAt = pos; diverged = true; break }
                    events.append(BGMEvent(tick: tick, kind: .sysex, channel: 0, a: status, b: 0))
                    if pos + len > min(regionEnd, bytes.count) { endsCleanly = false; divergedAt = pos; diverged = true; break }
                    pos += len
                } else {
                    // 0xF1-0xFE realtime/custom statuses not part of the standard event set.
                    endsCleanly = false
                    divergedAt = pos
                    diverged = true
                    break
                }
            default:
                endsCleanly = false
                divergedAt = pos
                diverged = true
                break
            }

            if eventStart >= pos { endsCleanly = false; divergedAt = pos; diverged = true; break } // no progress
            if diverged { break }
        }

        // Fallback: scan the raw sequence region for CC 99 loop markers even when
        // the event stream could not be parsed to the end (embedded section files).
        var loopMarkerOffsets: [Int] = []
        var i = offset + 15
        while i + 2 < min(regionEnd, bytes.count) {
            if bytes[i] == 0xb0 && bytes[i+1] == 0x63 {
                if bytes[i+2] == 20 || bytes[i+2] == 30 {
                    loopMarkerOffsets.append(i)
                }
            }
            i += 1
        }

        return BGMSequence(offset: offset,
                           version: version,
                           resolution: resolution,
                           tempo: tempo,
                           numerator: numerator,
                           denominatorExponent: denominatorExponent,
                           events: events,
                           loopStartTick: loopStart,
                           loopEndTick: loopEnd,
                           totalTicks: tick,
                           endsCleanly: endsCleanly,
                           endOffset: endOffset,
                           maxParseByte: pos,
                           divergedAt: divergedAt,
                           loopMarkerOffsets: loopMarkerOffsets)
    }

    // MARK: - VAB

    private static func readU16LE(_ b: [UInt8], _ off: Int) -> Int {
        Int(b[off]) | Int(b[off+1]) << 8
    }

    private static func readU32LE(_ b: [UInt8], _ off: Int) -> Int {
        Int(b[off]) | Int(b[off+1]) << 8 | Int(b[off+2]) << 16 | Int(b[off+3]) << 24
    }

    /// Read the footer pointers used by the logical BGM representation.
    ///
    /// MAIN files end with: zero, VB offset, VH offset, sequence offset.
    /// SUB files end with: VB offset, VH offset, second sequence offset,
    /// first sequence offset.  These are file-relative little-endian words.
    /// A raw 2352-byte sector slice has no valid footer and intentionally
    /// returns nil rather than being interpreted with a guessed offset.
    private static func parseFooter(_ bytes: [UInt8]) -> BGMIndex? {
        guard bytes.count >= 16 else { return nil }
        let footer = bytes.count - 16
        let words = (0..<4).map { readU32LE(bytes, footer + $0 * 4) }
        let kind: String
        let vbOffset: Int
        let vhOffset: Int
        let sequenceOffsets: [Int]
        if words[0] == 0 {
            kind = "main"
            vbOffset = words[1]
            vhOffset = words[2]
            sequenceOffsets = [words[3]]
        } else {
            kind = "sub"
            vbOffset = words[0]
            vhOffset = words[1]
            sequenceOffsets = [words[3], words[2]]
        }

        guard vhOffset >= 0, vhOffset + 32 <= footer,
              vbOffset > vhOffset, vbOffset <= footer,
              bytes[vhOffset..<min(vhOffset + 4, bytes.count)].elementsEqual(vabMagic)
        else { return nil }
        guard sequenceOffsets.allSatisfy({ $0 >= 0 && $0 + 15 <= vhOffset }) else { return nil }
        guard sequenceOffsets == sequenceOffsets.sorted(),
              Set(sequenceOffsets).count == sequenceOffsets.count,
              sequenceOffsets.allSatisfy({ bytes[$0..<$0 + 4].elementsEqual(seqMagic) })
        else { return nil }

        return BGMIndex(kind: kind,
                        footerOffset: footer,
                        sequenceOffsets: sequenceOffsets,
                        vhOffset: vhOffset,
                        vbOffset: vbOffset)
    }

    private static func parseVAB(_ bytes: [UInt8], at offset: Int, indexed: Bool) -> BGMVAB? {
        guard offset + 32 <= bytes.count else { return nil }
        let version = readU32LE(bytes, offset + 4)
        let bankID = readU32LE(bytes, offset + 8)
        let fileSize = readU32LE(bytes, offset + 12)
        let numPrograms = readU16LE(bytes, offset + 18)
        let numTones = readU16LE(bytes, offset + 20)
        let numVAGs = readU16LE(bytes, offset + 22)
        let masterVol = Int(bytes[offset + 24])
        let masterPan = Int(bytes[offset + 25])

        // Program entries: the table always has 128 fixed 16-byte records.
        // The header count is the number of tone-bearing programs, not the
        // highest raw program ID; empty program slots can create holes.
        var programs: [VABProgram] = []
        var tones: [VABTone] = []
        for p in 0..<128 {
            let base = offset + 0x20 + p * 16
            guard base + 16 <= bytes.count else { break }
            let t = Int(bytes[base])
            programs.append(VABProgram(index: p,
                                       numTones: t,
                                       volume: Int(bytes[base+1]),
                                       priority: Int(bytes[base+2]),
                                       mode: Int(bytes[base+3]),
                                       pan: Int(bytes[base+4])))
        }

        // Standard VAB layout: the tone table has one 0x200-byte block for
        // each nonempty program, packed in ascending raw program-ID order.
        // Indexing this by prog.index is wrong when the fixed ProgAtr table
        // contains an empty slot.
        var waveformSizes: [Int] = []
        if indexed {
            let activePrograms = programs.filter { $0.numTones > 0 && $0.numTones <= 16 }
            let toneBase = offset + 0x820
            for (blockIndex, prog) in activePrograms.enumerated() {
                let block = toneBase + blockIndex * 16 * 32
                for i in 0..<prog.numTones {
                    let base = block + i * 32
                    guard base + 32 <= bytes.count else { break }
                    let center = Int(bytes[base+4])
                    let shift = Int(bytes[base+5])
                    let keyLow = Int(bytes[base+6])
                    let keyHigh = Int(bytes[base+7])
                    let adsr1 = readU16LE(bytes, base + 16)
                    let adsr2 = readU16LE(bytes, base + 18)
                    let sample = readU16LE(bytes, base + 22) & 0x7fff
                    let vol = Int(bytes[base+2])
                    let pan = Int(bytes[base+3])
                    tones.append(VABTone(priority: Int(bytes[base]), reverb: bytes[base+1] & 4 != 0,
                                         centerKey: center,
                                         shift: shift, bendDown: Int(bytes[base+12]), bendUp: Int(bytes[base+13]),
                                         keyLow: keyLow,
                                         keyHigh: keyHigh,
                                         adsr1: adsr1,
                                         adsr2: adsr2,
                                         program: prog.index,
                                         sampleIndex: sample,
                                         volume: vol,
                                         pan: pan))
                }
            }
            let sizeOffset = toneBase + activePrograms.count * 16 * 32
            for i in 0...(numVAGs) {
                if sizeOffset + 2 * (i + 1) <= bytes.count {
                    waveformSizes.append(readU16LE(bytes, sizeOffset + 2 * i))
                }
            }
        }

        return BGMVAB(offset: offset,
                      version: version,
                      bankID: bankID,
                      fileSize: fileSize,
                      numPrograms: numPrograms,
                      numTones: numTones,
                      numVAGs: numVAGs,
                      masterVolume: masterVol,
                      masterPan: masterPan,
                      programs: programs,
                      tones: tones,
                      waveformSizes: waveformSizes)
    }
}
