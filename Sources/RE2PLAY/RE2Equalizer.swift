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

    /// Match the UI's supported range. Invalid/missing bands are flat, not persisted as invalid values.
    static func normalizedGains(_ gains: [Double]) -> [Double] {
        standardFrequencies.indices.map { i in
            i < gains.count ? safeGain(gains[i]) : 0
        }
    }

    private static func safeGain(_ gain: Double) -> Double {
        gain.isFinite ? min(12, max(-12, gain)) : 0
    }

    public struct BiquadCoeffs {
        public let b0: Double
        public let b1: Double
        public let b2: Double
        public let a1: Double
        public let a2: Double

        /// An RBJ peaking band has no meaning at or above Nyquist. In that range
        /// the unguarded sine term can go negative and place poles outside the unit circle.
        public static func peaking(frequency f0: Double, sampleRate fs: Double, gainDB: Double, q: Double = defaultQ) -> BiquadCoeffs? {
            guard fs.isFinite, fs > 0, f0.isFinite, f0 > 0, f0 < fs / 2,
                  q.isFinite, q > 0 else { return nil }
            let gain = RE2Equalizer.safeGain(gainDB)
            guard abs(gain) >= 0.05 else { return nil }
            let A = pow(10.0, gain / 40.0)
            let w0 = 2.0 * Double.pi * f0 / fs
            let alpha = sin(w0) / (2.0 * q)
            let a0 = 1.0 + alpha / A
            guard a0.isFinite, a0 > 0 else { return nil }
            let b0 = (1.0 + alpha * A) / a0
            let b1 = (-2.0 * cos(w0)) / a0
            let b2 = (1.0 - alpha * A) / a0
            let a2 = (1.0 - alpha / A) / a0
            // Strict Schur conditions, applied to the actual Double coefficients. Reject
            // coefficients rounded to a marginal pole even when nominally below Nyquist.
            guard b0.isFinite, b1.isFinite, b2.isFinite, a2.isFinite, abs(a2) < 1,
                  1 + b1 + a2 > 0, 1 - b1 + a2 > 0 else { return nil }
            return BiquadCoeffs(b0: b0, b1: b1, b2: b2, a1: b1, a2: a2)
        }
    }

    /// Evaluates the frequency response multiplier of the 10-band EQ at a given frequency.
    public static func gainMultiplier(atFrequency freq: Double, gains: [Double]) -> Double {
        guard gains.count == standardFrequencies.count else { return 1.0 }
        var totalDB = 0.0
        for (i, f0) in standardFrequencies.enumerated() {
            let gain = safeGain(gains[i])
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
        guard channels > 0, sampleRate > 0, samples.count >= channels, samples.count % channels == 0 else {
            return samples
        }
        let gains = normalizedGains(gains)
        let filters = standardFrequencies.indices.compactMap { i in
            BiquadCoeffs.peaking(frequency: standardFrequencies[i], sampleRate: Double(sampleRate), gainDB: gains[i])
        }
        guard !filters.isEmpty else { return samples }

        var output = samples
        // An impossible excursion is a numerical fault, not a loud audio sample.
        // Return the original dry buffer rather than saturating unstable recurrence into a blast.
        let runawayLimit = 32768.0 * 4096.0
        let lower = Double(Int16.min), upper = Double(Int16.max)
        for channel in 0..<channels {
            var state = [(z1: Double, z2: Double)](repeating: (0, 0), count: filters.count)
            for index in stride(from: channel, to: samples.count, by: channels) {
                if (index - channel) & 16383 == 0 && Task.isCancelled { return samples }
                var value = Double(samples[index])
                for band in filters.indices {
                    let f = filters[band]
                    let old = state[band]
                    let next = f.b0 * value + old.z1
                    let z1 = f.b1 * value - f.a1 * next + old.z2
                    let z2 = f.b2 * value - f.a2 * next
                    // These magnitude comparisons also fail for NaN and infinity.
                    guard abs(next) <= runawayLimit, abs(z1) <= runawayLimit, abs(z2) <= runawayLimit else {
                        return samples
                    }
                    state[band] = (z1, z2)
                    value = next
                }
                // Clamp within Int16 range before converting; never round an unbounded float to Int.
                output[index] = Int16(min(upper, max(lower, value.rounded())))
            }
        }
        return output
    }
}
