import Foundation

// RE2 SAP ADPCM decoder.
//
// The RE2 PC `.SAP` files are RIFF/WAVE containers after an 8-byte prefix. The
// BGM resources additionally store the RIFF data as 2,048-byte audio payloads
// inside 2,352-byte transport frames. The RIFF blockAlign remains 512 (mono)
// or 1024 (stereo), so treating the data as contiguous blocks crosses the
// 304-byte transport tails and produces invalid predictors/noise.
//
// Once the transport tails are removed, the payload is ordinary Microsoft
// ADPCM. Each block contains predictor(s), delta(s), two initial PCM samples
// per channel, and then packed nibbles. Delta adapts after every nibble using
// the standard 16-entry MS-ADPCM adaptation table.
private let adpcmCoefficients: [(Int, Int)] = [
    (256, 0), (512, -256), (0, 0), (192, 64),
    (240, 0), (460, -208), (392, -232),
]
private let adpcmAdaptation: [Int] = [
    230, 230, 230, 230, 307, 409, 512, 614,
    768, 614, 512, 409, 307, 230, 230, 230,
]

enum RE2SAPError: Error, LocalizedError {
    case notReadable
    case notRIFF
    case badFormat

    var errorDescription: String? {
        switch self {
        case .notReadable: return "Unable to read SAP file"
        case .notRIFF: return "SAP does not contain a RIFF payload"
        case .badFormat: return "Unsupported SAP format"
        }
    }
}

struct RE2SAPInfo {
    let channels: Int
    let sampleRate: Int
    let blockAlign: Int
    let dataBytes: Int
    let dataStart: Int
}

struct RE2SAPDecoder {

    /// Parse the SAP container (8-byte wrapper + RIFF/WAVE) and return the
    /// decoded interleaved 16-bit PCM samples.
    static func decode(data: Data) throws -> (samples: [Int16], channels: Int, sampleRate: Int) {
        guard data.count > 12 else { throw RE2SAPError.notReadable }
        guard data.subdata(in: 8..<12) == Data([0x52, 0x49, 0x46, 0x46]) else {
            throw RE2SAPError.notRIFF
        }
        let body = data.dropFirst(8)
        guard body.count > 12, body.dropFirst(8).prefix(4).elementsEqual("WAVE".utf8) else { throw RE2SAPError.notRIFF }

        var pos = 12
        var fmt: [UInt8]? = nil
        var audio: [UInt8] = []
        while pos + 8 <= body.count {
            let id = body[body.index(body.startIndex, offsetBy: pos)..<body.index(body.startIndex, offsetBy: pos+4)]
            let size = Int(body[body.index(body.startIndex, offsetBy: pos+4)]) |
                       Int(body[body.index(body.startIndex, offsetBy: pos+5)]) << 8 |
                       Int(body[body.index(body.startIndex, offsetBy: pos+6)]) << 16 |
                       Int(body[body.index(body.startIndex, offsetBy: pos+7)]) << 24
            if id.elementsEqual("fmt ".utf8) {
                let start = body.index(body.startIndex, offsetBy: pos+8)
                let end = body.index(start, offsetBy: size, limitedBy: body.endIndex) ?? body.endIndex
                fmt = Array(body[start..<end])
            } else if id.elementsEqual("data".utf8) {
                let start = body.index(body.startIndex, offsetBy: pos+8)
                let end = body.index(start, offsetBy: size, limitedBy: body.endIndex) ?? body.endIndex
                audio = Array(body[start..<end])
                break
            }
            pos += 8 + size + size % 2
        }
        guard let fmt, fmt.count >= 16 else { throw RE2SAPError.badFormat }
        let wFormat = Int(fmt[0]) | Int(fmt[1]) << 8
        let channels = Int(fmt[2]) | Int(fmt[3]) << 8
        let sampleRate = Int(fmt[4]) | Int(fmt[5]) << 8 | Int(fmt[6]) << 16 | Int(fmt[7]) << 24
        let blockAlign = Int(fmt[12]) | Int(fmt[13]) << 8
        guard wFormat == 2, channels >= 1, channels <= 2, (8000...192000).contains(sampleRate),
              blockAlign >= 7 * channels, audio.count >= blockAlign else {
            throw RE2SAPError.badFormat
        }

        let normalizedAudio = normalizeTransportFrames(audio, channels: channels, blockAlign: blockAlign)
        let samples = try decodeBlocks(normalizedAudio, channels: channels, blockAlign: blockAlign)
        return (samples, channels, sampleRate)
    }

    private static func signed4(_ nibble: Int) -> Int {
        nibble < 8 ? nibble : nibble - 16
    }

    private static func normalizeTransportFrames(_ audio: [UInt8], channels: Int, blockAlign: Int) -> [UInt8] {
        guard audio.count >= 2352, blockAlign == (channels == 1 ? 512 : 1024) else { return audio }

        let directValid = validPredictorBlocks(audio, blockAlign: blockAlign)
        var packed: [UInt8] = []
        packed.reserveCapacity(audio.count * 2048 / 2352)
        var offset = 0
        while offset < audio.count {
            let end = min(offset + 2048, audio.count)
            packed.append(contentsOf: audio[offset..<end])
            offset += 2352
        }
        let packedValid = validPredictorBlocks(packed, blockAlign: blockAlign)
        return packedValid > directValid ? packed : audio
    }

    private static func validPredictorBlocks(_ audio: [UInt8], blockAlign: Int) -> Int {
        guard blockAlign > 0 else { return 0 }
        var valid = 0
        var offset = 0
        while offset + blockAlign <= audio.count {
            if audio[offset] < adpcmCoefficients.count && (blockAlign == 512 || audio[offset + 1] < adpcmCoefficients.count) {
                valid += 1
            }
            offset += blockAlign
        }
        return valid
    }

    private static func decodeBlocks(_ audio: [UInt8], channels: Int, blockAlign: Int) throws -> [Int16] {
        let headerSize = channels == 1 ? 7 : 14
        var output: [Int16] = []
        output.reserveCapacity(audio.count * 2)

        var offset = 0
        while offset + blockAlign <= audio.count {
            try Task.checkCancellation()
            guard audio[offset..<(offset + channels)].allSatisfy({ Int($0) < adpcmCoefficients.count }) else {
                throw RE2SAPError.badFormat
            }
            let block = Array(audio[offset..<offset + blockAlign])
            if channels == 1 {
                let predictor = Int(block[0])
                var delta = readS16LE(block, at: 1)
                var sample1 = readS16LE(block, at: 3)
                var sample2 = readS16LE(block, at: 5)
                let (a, b) = adpcmCoefficients[predictor]
                output.append(Int16(sample2))
                output.append(Int16(sample1))
                for byte in block.dropFirst(headerSize) {
                    for nibble in [(Int(byte) >> 4) & 0x0F, Int(byte) & 0x0F] {
                        let previous = sample1
                        sample1 = expand(nibble, delta: delta, sample1: sample1, sample2: sample2, a: a, b: b).sample
                        delta = expandDelta(nibble, delta)
                        sample2 = previous
                        output.append(Int16(sample1))
                    }
                }
            } else {
                let predictors = [Int(block[0]), Int(block[1])]
                var deltas = [readS16LE(block, at: 2), readS16LE(block, at: 4)]
                var sample1 = [readS16LE(block, at: 6), readS16LE(block, at: 8)]
                var sample2 = [readS16LE(block, at: 10), readS16LE(block, at: 12)]
                let coefficients = predictors.map { adpcmCoefficients[$0] }
                output.append(Int16(sample2[0])); output.append(Int16(sample2[1]))
                output.append(Int16(sample1[0])); output.append(Int16(sample1[1]))
                for byte in block.dropFirst(headerSize) {
                    var decoded: [Int16] = []
                    for (nibble, channel) in [((Int(byte) >> 4) & 0x0F, 0), (Int(byte) & 0x0F, 1)] {
                        let (a, b) = coefficients[channel]
                        let result = expand(nibble, delta: deltas[channel], sample1: sample1[channel], sample2: sample2[channel], a: a, b: b)
                        sample2[channel] = sample1[channel]
                        sample1[channel] = result.sample
                        deltas[channel] = expandDelta(nibble, deltas[channel])
                        decoded.append(Int16(result.sample))
                    }
                    output.append(decoded[0]); output.append(decoded[1])
                }
            }
            offset += blockAlign
        }
        return output
    }

    private static func readS16LE(_ block: [UInt8], at offset: Int) -> Int {
        Int(Int16(bitPattern: UInt16(block[offset]) | UInt16(block[offset + 1]) << 8))
    }

    private static func expand(_ nibble: Int, delta: Int, sample1: Int, sample2: Int, a: Int, b: Int) -> (sample: Int, delta: Int) {
        let signed = nibble < 8 ? nibble : nibble - 16
        let prediction = (a * sample1 + b * sample2) / 256
        return (max(-32768, min(32767, prediction + signed * delta)), delta)
    }

    private static func expandDelta(_ nibble: Int, _ delta: Int) -> Int {
        min(Int(Int32.max), max(16, (adpcmAdaptation[nibble] * delta) >> 8))
    }

    /// Preserve the decoder or synthesizer's PCM exactly for lossless export.
    static func writeWAV(samples: [Int16], channels: Int, sampleRate: Int, to url: URL) throws {
        guard (1...2).contains(channels), (1...192000).contains(sampleRate),
              !samples.isEmpty, samples.count % channels == 0,
              samples.count <= (Int(UInt32.max) - 36) / 2 else { throw RE2SAPError.badFormat }

        var wav = Data()
        func u32(_ v: UInt32) -> Data { withUnsafeBytes(of: v.littleEndian) { Data($0) } }
        func u16(_ v: UInt16) -> Data { withUnsafeBytes(of: v.littleEndian) { Data($0) } }
        let dataSize = samples.count * 2
        wav.append(Data("RIFF".utf8))
        wav.append(u32(36 + UInt32(dataSize)))
        wav.append(Data("WAVE".utf8))
        wav.append(Data("fmt ".utf8))
        wav.append(u32(16))
        wav.append(u16(1))                     // PCM
        wav.append(u16(UInt16(channels)))
        wav.append(u32(UInt32(sampleRate)))
        wav.append(u32(UInt32(sampleRate * channels * 2)))
        wav.append(u16(UInt16(channels * 2)))
        wav.append(u16(16))
        wav.append(Data("data".utf8))
        wav.append(u32(UInt32(dataSize)))
        samples.withUnsafeBytes { wav.append(contentsOf: $0) } // macOS is little-endian
        try wav.write(to: url, options: .atomic)
    }
}
