import Foundation

/// Mathematical Fast Fourier Transform (FFT) spectrum analyzer.
/// Computes accurate 32-band logarithmic frequency spectra directly from 16-bit PCM audio samples.
public struct AudioSpectrumAnalyzer {
    public static let fftSize = 1024
    public static let halfSize = 512
    public static let numBands = 32

    // Precomputed Hann window function to eliminate boundary spectral leakage
    private static let window: [Float] = {
        (0..<fftSize).map { i in
            Float(0.5 * (1.0 - cos(2.0 * Double.pi * Double(i) / Double(fftSize - 1))))
        }
    }()

    // Precomputed band ranges for common sample rates (44.1 kHz BGM and 22.05 kHz SAP)
    private static let bandRanges44k: [(start: Int, end: Int)] = computeBandRanges(sampleRate: 44100)
    private static let bandRanges22k: [(start: Int, end: Int)] = computeBandRanges(sampleRate: 22050)

    public static func computeBandRanges(sampleRate: Int) -> [(start: Int, end: Int)] {
        var ranges: [(start: Int, end: Int)] = []
        let minFreq = 30.0
        let maxFreq = min(20000.0, Double(sampleRate) * 0.49)
        let binFreq = Double(sampleRate) / Double(fftSize)

        for i in 0..<numBands {
            let f0 = minFreq * pow(maxFreq / minFreq, Double(i) / Double(numBands))
            let f1 = minFreq * pow(maxFreq / minFreq, Double(i + 1) / Double(numBands))
            let b0 = max(1, min(halfSize - 1, Int(f0 / binFreq)))
            let b1 = max(b0, min(halfSize - 1, Int(f1 / binFreq)))
            ranges.append((b0, b1))
        }
        return ranges
    }

    /// Computes the genuine 32-band frequency spectrum at the given sample frame offset.
    /// Returns 32 normalized magnitude values [0.0 ... 1.0] calibrated against a -50 dBFS to 0 dBFS range.
    public static func analyze(samples: [Int16], sampleIndex: Int, channels: Int = 2, sampleRate: Int = 44100, eqGains: [Double]? = nil) -> [Float] {
        guard !samples.isEmpty else { return [Float](repeating: 0, count: numBands) }

        var real = [Float](repeating: 0, count: fftSize)
        var imag = [Float](repeating: 0, count: fftSize)

        let totalFrames = samples.count / max(1, channels)
        let startFrame = max(0, min(totalFrames - fftSize, sampleIndex))

        for i in 0..<fftSize {
            let frame = startFrame + i
            if frame < totalFrames {
                let sampleVal: Float
                if channels >= 2 {
                    let left = Float(samples[frame * 2]) / 32768.0
                    let right = Float(samples[frame * 2 + 1]) / 32768.0
                    sampleVal = (left + right) * 0.5
                } else {
                    sampleVal = Float(samples[frame]) / 32768.0
                }
                real[i] = sampleVal * window[i]
            }
        }

        // Radix-2 Cooley-Tukey FFT
        fftRadix2(&real, &imag)

        let activeRanges: [(start: Int, end: Int)]
        if sampleRate == 44100 {
            activeRanges = bandRanges44k
        } else if sampleRate == 22050 {
            activeRanges = bandRanges22k
        } else {
            activeRanges = computeBandRanges(sampleRate: sampleRate)
        }

        // Aggregate 512 FFT bins into 32 logarithmic frequency bands with true physical peak detection
        var bands = [Float](repeating: 0, count: numBands)
        // Coherent gain normalization for Hann window: N / 4 = 256.0
        let normFactor: Float = 256.0
        let minFreq = 30.0
        let maxFreq = min(20000.0, Double(sampleRate) * 0.49)

        for (i, range) in activeRanges.enumerated() {
            var peakMag: Float = 0
            for k in range.start...range.end {
                let r = real[k]
                let im = imag[k]
                let mag = sqrt(r * r + im * im) / normFactor
                if mag > peakMag { peakMag = mag }
            }
            // Calibrate to -50 dBFS to 0 dBFS dynamic range
            let db = 20.0 * log10(max(1e-4, peakMag))
            var norm = max(0.0, min(1.0, (db + 50.0) / 50.0))

            if let gains = eqGains, !gains.isEmpty {
                let centerFreq = minFreq * pow(maxFreq / minFreq, (Double(i) + 0.5) / Double(numBands))
                let eqScale = Float(RE2Equalizer.gainMultiplier(atFrequency: centerFreq, gains: gains))
                norm = max(0.0, min(1.0, norm * eqScale))
            }

            bands[i] = norm
        }

        return bands
    }

    private static func fftRadix2(_ real: inout [Float], _ imag: inout [Float]) {
        let n = real.count
        var j = 0
        for i in 0..<(n - 1) {
            if i < j {
                real.swapAt(i, j)
                imag.swapAt(i, j)
            }
            var k = n / 2
            while k <= j {
                j -= k
                k /= 2
            }
            j += k
        }
        var len = 2
        while len <= n {
            let half = len / 2
            let angle = -2.0 * Double.pi / Double(len)
            let wstepR = Float(cos(angle))
            let wstepI = Float(sin(angle))
            var i = 0
            while i < n {
                var wR: Float = 1.0
                var wI: Float = 0.0
                for k in 0..<half {
                    let uR = real[i + k]
                    let uI = imag[i + k]
                    let vR = real[i + k + half] * wR - imag[i + k + half] * wI
                    let vI = real[i + k + half] * wI + imag[i + k + half] * wR
                    real[i + k] = uR + vR
                    imag[i + k] = uI + vI
                    real[i + k + half] = uR - vR
                    imag[i + k + half] = uI - vI
                    let nextWR = wR * wstepR - wI * wstepI
                    let nextWI = wR * wstepI + wI * wstepR
                    wR = nextWR
                    wI = nextWI
                }
                i += len
            }
            len *= 2
        }
    }
}
