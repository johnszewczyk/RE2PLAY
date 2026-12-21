import XCTest
@testable import RE2PLAY

final class EqualizerSafetyTests: XCTestCase {
    private let highOnly: [Double] = Array(repeating: 0.0, count: 9) + [12]
    private let highCut: [Double] = Array(repeating: 0.0, count: 9) + [-12]

    func testFormerSAPCrashAndNyquistAreTransparent() {
        let impulse = [Int16(-16000), 24000] + [Int16](repeating: 0, count: 44_100)
        for gains in [highOnly, highCut] {
            XCTAssertEqual(RE2Equalizer.filter(samples: impulse, sampleRate: 22_050, channels: 2, gains: gains), impulse)
            XCTAssertEqual(RE2Equalizer.filter(samples: impulse, sampleRate: 32_000, channels: 2, gains: gains), impulse)
        }
        XCTAssertNil(RE2Equalizer.BiquadCoeffs.peaking(frequency: 16_000, sampleRate: 22_050, gainDB: 12))
        XCTAssertNil(RE2Equalizer.BiquadCoeffs.peaking(frequency: 16_000, sampleRate: 32_000, gainDB: -12))
        XCTAssertNil(RE2Equalizer.BiquadCoeffs.peaking(frequency: Double(16_000).nextDown, sampleRate: 32_000, gainDB: 12))
        XCTAssertNotNil(RE2Equalizer.BiquadCoeffs.peaking(frequency: 16_000, sampleRate: 44_100, gainDB: 12))
    }

    func testInvalidAndFlatControlsNeverAlterPCM() {
        let source = [Int16.min, -9001, 0, 9001, Int16.max, 1]
        XCTAssertEqual(RE2Equalizer.filter(samples: source, sampleRate: 22_050, channels: 2, gains: []), source)
        XCTAssertEqual(RE2Equalizer.filter(samples: source, sampleRate: 44_100, channels: 2, gains: [.nan, .infinity, -Double.infinity, 0.01]), source)
        XCTAssertEqual(RE2Equalizer.normalizedGains([99, -99, .nan, .infinity]), [12, -12, 0, 0, 0, 0, 0, 0, 0, 0])
        XCTAssertEqual(RE2Equalizer.filter(samples: source, sampleRate: 0, channels: 2, gains: highOnly), source)
        XCTAssertEqual(RE2Equalizer.filter(samples: source, sampleRate: 44_100, channels: 3, gains: [1200]),
                       RE2Equalizer.filter(samples: source, sampleRate: 44_100, channels: 3, gains: [12]))
    }

    func testLongStereoExtremeGainsStayBoundedAndDecay() {
        let fullBoost = Array(repeating: 12.0, count: 10)
        let fullCut = Array(repeating: -12.0, count: 10)
        let alternating = (0..<10).map { $0.isMultiple(of: 2) ? 12.0 : -12.0 }
        let frames = 70_000
        let signal = (0..<frames).flatMap { i -> [Int16] in
            [i == 0 ? Int16(2000) : 0, 0]
        }
        for rate in [22_050, 32_000, 44_100, 48_000] {
            for gains in [fullBoost, fullCut, alternating] {
                let processed = RE2Equalizer.filter(samples: signal, sampleRate: rate, channels: 2, gains: gains)
                XCTAssertEqual(processed.count, signal.count)
                let peak = processed.lazy.map { abs(Int($0)) }.max() ?? 0
                XCTAssertGreaterThan(peak, 0)
                XCTAssertLessThan(peak, 25_000, "a modest impulse must not produce rail hits")
                XCTAssertTrue(stride(from: 1, to: processed.count, by: 2).allSatisfy { processed[$0] == 0 })
                XCTAssertTrue(processed.suffix(50).allSatisfy { $0 == 0 }, "impulse response must settle")
            }
        }
    }

    func testInBandBoostStillWorksAndClampingPrecedesConversion() {
        let rate = 44_100
        let source = (0..<8192).map { i in
            Int16((sin(2 * .pi * 16_000 * Double(i) / Double(rate)) * 12_000).rounded())
        }
        let result = RE2Equalizer.filter(samples: source, sampleRate: rate, channels: 1, gains: highOnly)
        XCTAssertGreaterThan(result.suffix(4_000).lazy.map { abs(Int($0)) }.max() ?? 0, 25_000)
        XCTAssertTrue(result.contains(Int16.max))
        XCTAssertTrue(result.contains(Int16.min))
    }
}
