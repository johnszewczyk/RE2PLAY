import Foundation

// Raw PlayStation SPU ADPCM used by the BGM pBAV sample bank.
//
// The PC BGM archive does not store standalone VAG files. Its sample region is
// physically varied: observed files use different sector payload sizes and
// may carry per-sector headers. The sector unpacker is intentionally separate
// from the codec so an archive locator can be verified before it is used for
// musical rendering.
enum RE2VABError: Error, LocalizedError {
    case invalidFrameHeader(offset: Int, value: UInt8)

    var errorDescription: String? {
        switch self {
        case let .invalidFrameHeader(offset, value):
            return String(format: "Invalid PSX ADPCM frame header at 0x%X: 0x%02X", offset, value)
        }
    }
}

public struct SPUWaveform {
    public let samples: [Int16]
    public let loopStart: Int
    public let loopEnd: Int
    public let isLooping: Bool
}

struct RE2VABDecoder {
    private static let positiveCoefficients = [0, 60, 115, 98, 122]
    private static let negativeCoefficients = [0, 0, -52, -55, -60]

    /// Decode SPU ADPCM frames with loop point metadata.
    static func decodeSPUWaveform(_ data: [UInt8], strict: Bool = true) throws -> SPUWaveform {
        var output: [Int16] = []
        output.reserveCapacity((data.count / 16) * 28)
        var previous = 0
        var older = 0

        var loopStart = 0
        var loopEnd = 0
        var isLooping = false
        var hasLoopStart = false

        var offset = 0
        while offset + 16 <= data.count {
            let header = data[offset]
            let shift = Int(header & 0x0F)
            let filter = Int(header >> 4)
            guard filter < positiveCoefficients.count, shift <= 12 else {
                if strict { throw RE2VABError.invalidFrameHeader(offset: offset, value: header) }
                offset += 16
                continue
            }
            let flags = data[offset + 1]
            if (flags & 0x04) != 0 && !hasLoopStart {
                loopStart = output.count
                hasLoopStart = true
            }

            let positive = positiveCoefficients[filter]
            let negative = negativeCoefficients[filter]
            for index in (offset + 2)..<(offset + 16) {
                let byte = data[index]
                for nibble in [Int(byte & 0x0F), Int(byte >> 4)] {
                    let signed = nibble < 8 ? nibble : nibble - 16
                    let residual = signed << (12 - shift)
                    let prediction = (previous * positive + older * negative + 32) >> 6
                    let sample = max(-32768, min(32767, residual + prediction))
                    output.append(Int16(sample))
                    older = previous
                    previous = sample
                }
            }

            if (flags & 0x01) != 0 {
                loopEnd = output.count
                isLooping = (flags & 0x02) != 0
                break
            }
            offset += 16
        }
        if !hasLoopStart { loopStart = 0 }
        if loopEnd == 0 { loopEnd = output.count }
        return SPUWaveform(samples: output, loopStart: loopStart, loopEnd: loopEnd, isLooping: isLooping)
    }

    /// Decode headerless SPU ADPCM frames. Each 16-byte frame contains a
    /// predictor/shift byte, flags byte, and 28 samples, low nibble first.
    static func decodeSPU(_ data: [UInt8], strict: Bool = true) throws -> [Int16] {
        return try decodeSPUWaveform(data, strict: strict).samples
    }

    /// Remove one observed 2,352-byte BGM sector layout. This does not claim a
    /// universal wrapper: callers must supply a verified layout and sector
    /// start before passing the returned bytes to decodeSPU(_:).
    static func unpackSectorizedSPU(_ data: [UInt8], sectorStart: Int,
                                    sectorSize: Int = 2352,
                                    prefixBytes: Int = 28,
                                    suffixBytes: Int = 4) -> [UInt8] {
        guard sectorSize > prefixBytes + suffixBytes, sectorStart >= 0 else { return [] }
        var raw: [UInt8] = []
        var offset = sectorStart
        while offset < data.count {
            let end = min(offset + sectorSize, data.count)
            guard end - offset > prefixBytes + suffixBytes else { break }
            let payloadStart = offset + prefixBytes
            let payloadEnd = end - suffixBytes
            guard payloadEnd > payloadStart else { break }
            raw.append(contentsOf: data[payloadStart..<payloadEnd])
            offset += sectorSize
        }
        return raw
    }
}
