import Foundation

/// 10-Band Graphic Equalizer using standard ISO octave center frequencies.
/// Implements standard Robert Bristow-Johnson (RBJ) peaking biquad IIR filters.
public struct RE2Equalizer {
    /// The standard 10 ISO center frequencies for graphic equalizers (Hz).
    public static let standardFrequencies: [Double] = [
        31.5,
        63.0,
        125.0,
        250.0,
        500.0,
        1000.0,
        2000.0,
        4000.0,
        8000.0,
        16000.0
    ]

    /// Default Q factor for 1-octave graphic equalizer bands.
    public static let defaultQ: Double = 1.414

    /// Coeffs for a second-order IIR biquad filter.
    public struct BiquadCoeffs {
        public let b0: Float
        public let b1: Float
        public let b2: Float
        public let a1: Float
        public let a2: Float

        /// Generates peaking EQ coefficients for a target frequency and dB gain.
        public static func peaking(frequency f0: Double, sampleRate fs: Double, gainDB: Double, q: Double = defaultQ) -> BiquadCoeffs? {
            guard abs(gainDB) >= 0.05 else { return nil } // Skip unity-gain filters
            let A = pow(10.0, gainDB / 40.0)
            let w0 = 2.0 * Double.pi * f0 / fs
            let alpha = sin(w0) / (2.0 * q)
            let a0 = 1.0 + alpha / A

            return BiquadCoeffs(
                b0: Float((1.0 + alpha * A) / a0),
                b1: Float((-2.0 * cos(w0)) / a0),
                b2: Float((1.0 - alpha * A) / a0),
                a1: Float((-2.0 * cos(w0)) / a0),
                a2: Float((1.0 - alpha / A) / a0)
            )
        }
    }

    /// Evaluates the frequency response multiplier of the 10-band EQ at a given frequency.
    public static func gainMultiplier(atFrequency freq: Double, gains: [Double]) -> Double {
        guard gains.count == standardFrequencies.count else { return 1.0 }
        var totalDB = 0.0
        for (i, f0) in standardFrequencies.enumerated() {
            let gain = gains[i]
            if abs(gain) < 0.05 { continue }
            // Octave distance
            let octaves = abs(log2(max(1.0, freq) / f0))
            // Standard 1-octave bell curve falloff: e^(-octaves^2 / 0.5)
            let weight = exp(-pow(octaves, 2.0) / 0.5)
            totalDB += gain * weight
        }
        return pow(10.0, totalDB / 20.0)
    }

    /// Filters 16-bit PCM interleaved samples through the 10-band equalizer.
    /// If all gains are near 0 dB, returns the input unchanged.
    public static func filter(samples: [Int16], sampleRate: Int, channels: Int, gains: [Double]) -> [Int16] {
        guard channels > 0, sampleRate > 0 else { return samples }
        let activeGains = gains.prefix(standardFrequencies.count)
        guard activeGains.contains(where: { abs($0) >= 0.05 }) else { return samples }

        // Build active filter cascade
        var filters: [BiquadCoeffs] = []
        for (i, f0) in standardFrequencies.enumerated() {
            let g = (i < activeGains.count) ? activeGains[i] : 0.0
            if let c = BiquadCoeffs.peaking(frequency: f0, sampleRate: Double(sampleRate), gainDB: g) {
                filters.append(c)
            }
        }
        guard !filters.isEmpty else { return samples }

        var output = samples
        let sampleCount = output.count

        // Process each channel independently to maintain stereo separation
        for ch in 0..<channels {
            for filter in filters {
                var z1: Float = 0.0
                var z2: Float = 0.0
                let b0 = filter.b0
                let b1 = filter.b1
                let b2 = filter.b2
                let a1 = filter.a1
                let a2 = filter.a2

                var idx = ch
                while idx < sampleCount {
                    let x = Float(output[idx])
                    let y = b0 * x + z1
                    z1 = b1 * x - a1 * y + z2
                    z2 = b2 * x - a2 * y
                    output[idx] = Int16(clamping: Int(round(y)))
                    idx += channels
                }
            }
        }

        return output
    }
}
