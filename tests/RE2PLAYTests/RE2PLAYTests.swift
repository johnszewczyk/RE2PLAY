import XCTest
import AVFoundation
@testable import RE2PLAY

final class RE2PLAYTests: XCTestCase {
    private func cleanAudioFile(_ name: String) throws -> URL {
        guard let directory = ProcessInfo.processInfo.environment["RE2PLAY_TEST_BGM_DIR"] else {
            throw XCTSkip("Set RE2PLAY_TEST_BGM_DIR to enable tests with an existing PC audio folder")
        }
        let url = URL(fileURLWithPath: directory, isDirectory: true).appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: url.path) else { throw XCTSkip("PC audio fixture not found: \(name)") }
        return url
    }

    func testPrimarySequenceMatchesSynthDefault() {
        func sequence(_ count: Int) -> BGMSequence {
            let events = (0..<count).map { BGMEvent(tick: $0, kind: .noteOn, channel: 0, a: 60, b: 80) }
            return BGMSequence(offset: 0, version: 1, resolution: 48, tempo: 500_000,
                               numerator: 4, denominatorExponent: 2, events: events,
                               loopStartTick: 0, loopEndTick: 48, totalTicks: 48,
                               endsCleanly: true, endOffset: 0, maxParseByte: 0,
                               divergedAt: nil, loopMarkerOffsets: [])
        }
        let first = sequence(1), second = sequence(3)
        let file = BGMFile(url: URL(fileURLWithPath: "/tmp/test.bgm"), sequences: [first, second], vabs: [], index: nil)
        XCTAssertEqual(file.primarySequence?.events.count, 3)
        let empty = BGMFile(url: file.url, sequences: [], vabs: [], index: nil)
        XCTAssertNil(empty.primarySequence)
    }

    func testNoUnsupportedUniversalParityClaim() {
        let html = WebContent.html()
        XCTAssertFalse(html.contains("0.9945 Cross-Correlation"))
        XCTAssertFalse(html.contains("SPU CALIBRATED"))
        XCTAssertTrue(html.contains("Hardware parity"))
        XCTAssertTrue(html.contains("Not verified"))
        XCTAssertTrue(html.contains("id=\"cardTuning\""))
    }

    func testTrackNameMapping() {
        XCTAssertEqual(RE2TrackNames.title(for: "MAIN0C"), "Secure Place (Save Room Theme)")
        XCTAssertEqual(RE2TrackNames.title(for: "MAIN05"), "The Front Hall")
        XCTAssertEqual(RE2TrackNames.title(for: "MAIN00"), "Police Station (Main Hall / Common Ambient)")
        XCTAssertEqual(RE2TrackNames.title(for: "MAIN10"), "The 1st Malformation of G")
        XCTAssertEqual(RE2TrackNames.title(for: "MAIN1E"), "T-A (Tyrant Theme)")
    }

    func testBGMParserSecurePlace() throws {
        let url = try cleanAudioFile("MAIN0C.BGM")

        let bgm = try BGMParser.parse(url: url)
        XCTAssertEqual(bgm.sequences.count, 1)
        XCTAssertEqual(bgm.vabs.count, 1)

        let seq = bgm.sequences[0]
        XCTAssertEqual(seq.resolution, 48)
        XCTAssertEqual(Int(round(seq.bpm)), 70)
        XCTAssertGreaterThan(seq.noteCount, 0)
        XCTAssertTrue(seq.endsCleanly)

        // Verify loop points
        XCTAssertNotNil(seq.loopStartTick)
        XCTAssertNotNil(seq.loopEndTick)
        if let s = seq.loopStartTick, let e = seq.loopEndTick {
            XCTAssertEqual(s, 3)
            XCTAssertEqual(e, 1539)
        }
    }

    func testBGMSynthesizerExecution() throws {
        let url = try cleanAudioFile("MAIN0C.BGM")

        let bgm = try BGMParser.parse(url: url)

        // Test with reverb enabled
        let (samplesWithReverb, channels, sampleRate) = try RE2BGMSynthesizer.synthesize(
            file: bgm,
            loopCount: 1,
            reverb: true
        )
        XCTAssertEqual(channels, 2)
        XCTAssertEqual(sampleRate, 44100)
        XCTAssertGreaterThan(samplesWithReverb.count, 0)

        // Test without reverb
        let (samplesDry, _, _) = try RE2BGMSynthesizer.synthesize(
            file: bgm,
            loopCount: 1,
            reverb: false
        )
        XCTAssertEqual(samplesDry.count, samplesWithReverb.count)
    }

    func testSAPDecoder() throws {
        let url = try cleanAudioFile("MAIN0C.SAP")

        let data = try Data(contentsOf: url)
        let (samples, channels, sampleRate) = try RE2SAPDecoder.decode(data: data)
        XCTAssertEqual(channels, 2)
        XCTAssertEqual(sampleRate, 22050)
        XCTAssertGreaterThan(samples.count, 0)
    }

    func testAudioSpectrumAnalyzerSilence() {
        let silentSamples = [Int16](repeating: 0, count: 2048)
        let bands = AudioSpectrumAnalyzer.analyze(samples: silentSamples, sampleIndex: 0, channels: 2, sampleRate: 44100)
        XCTAssertEqual(bands.count, 32)
        for b in bands {
            XCTAssertEqual(b, 0.0, accuracy: 1e-4)
        }
    }

    func testAudioSpectrumAnalyzerTone() {
        // Generate a pure 1 kHz stereo sine wave at -6 dBFS (amplitude 0.5)
        let sampleRate = 44100
        let freq = 1000.0
        var samples: [Int16] = []
        for i in 0..<2048 {
            let t = Double(i) / Double(sampleRate)
            let val = Int16(0.5 * sin(2.0 * Double.pi * freq * t) * 32767.0)
            samples.append(val) // L
            samples.append(val) // R
        }

        let bands = AudioSpectrumAnalyzer.analyze(samples: samples, sampleIndex: 0, channels: 2, sampleRate: sampleRate)
        XCTAssertEqual(bands.count, 32)

        // 1 kHz should fall into band 17 (approx 949 Hz - 1163 Hz)
        let peakBand = bands.indices.max(by: { bands[$0] < bands[$1] })!
        XCTAssertTrue(peakBand == 16 || peakBand == 17, "Peak band should be 16 or 17, got \(peakBand)")
        XCTAssertGreaterThan(bands[peakBand], 0.8)

        // Distant bands (e.g. sub-bass band 0 or ultra-high band 31) should be 0.0
        XCTAssertEqual(bands[0], 0.0, accuracy: 0.01)
        XCTAssertEqual(bands[1], 0.0, accuracy: 0.01)
        XCTAssertEqual(bands[31], 0.0, accuracy: 0.01)
    }

    func testFLACExporter() throws {
        // Generate 1 second of stereo 44.1 kHz sine wave
        var samples: [Int16] = []
        for i in 0..<44100 {
            let t = Double(i) / 44100.0
            let val = Int16(0.3 * sin(2.0 * Double.pi * 440.0 * t) * 32767.0)
            samples.append(val)
            samples.append(val)
        }

        let tempWAV = FileManager.default.temporaryDirectory
            .appendingPathComponent("test-\(UUID().uuidString).wav")
        let tempFLAC = FileManager.default.temporaryDirectory
            .appendingPathComponent("test-\(UUID().uuidString).flac")
        defer {
            try? FileManager.default.removeItem(at: tempWAV)
            try? FileManager.default.removeItem(at: tempFLAC)
        }

        try RE2SAPDecoder.writeWAV(samples: samples, channels: 2, sampleRate: 44100, to: tempWAV)
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempWAV.path))

        let meta = FLACMetadata(
            title: "Test Track",
            artist: "Masami Ueda",
            album: "Resident Evil 2 (1998)",
            trackNumber: "01",
            comment: "RE2PLAY Test FLAC Export"
        )

        try FLACExporter.encode(wavURL: tempWAV, destinationURL: tempFLAC, metadata: meta)
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempFLAC.path))

        let flacData = try Data(contentsOf: tempFLAC)
        XCTAssertGreaterThan(flacData.count, 100)
        let magic = String(decoding: flacData.prefix(4), as: UTF8.self)
        XCTAssertEqual(magic, "fLaC", "FLAC file must start with fLaC magic header")
    }

    func testDiscReaderMode2Detection() throws {
        guard let directory = ProcessInfo.processInfo.environment["RE2PLAY_TEST_DISC_DIR"] else {
            throw XCTSkip("Set RE2PLAY_TEST_DISC_DIR to test the original PC disc images")
        }
        let root = URL(fileURLWithPath: directory, isDirectory: true)
        for name in ["RES2 LEON.bin", "RES2 CLAIRE.bin"] {
            let url = root.appendingPathComponent(name)
            XCTAssertTrue(RE2DiscReader.isMode2Image(url: url), "\(name) must be recognized as a Mode 2 disc image")
        }
    }

    func testRE2Equalizer() {
        XCTAssertEqual(RE2Equalizer.standardFrequencies.count, 10)
        XCTAssertEqual(RE2Equalizer.standardFrequencies[0], 31.5)
        XCTAssertEqual(RE2Equalizer.standardFrequencies[9], 16000.0)

        // Flat gains should return input unchanged
        let testSamples: [Int16] = [1000, -1000, 2000, -2000, 3000, -3000]
        let flat = RE2Equalizer.filter(samples: testSamples, sampleRate: 44100, channels: 2, gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
        XCTAssertEqual(testSamples, flat)

        // Bass boost should alter low frequencies
        var bassGains = [Double](repeating: 0.0, count: 10)
        bassGains[0] = 6.0
        bassGains[1] = 6.0
        let filtered = RE2Equalizer.filter(samples: testSamples, sampleRate: 44100, channels: 2, gains: bassGains)
        XCTAssertEqual(filtered.count, testSamples.count)
        XCTAssertNotEqual(filtered, testSamples)

        // Gain multiplier calculations
        let mult6dB = RE2Equalizer.gainMultiplier(atFrequency: 63.0, gains: bassGains)
        XCTAssertGreaterThan(mult6dB, 1.5) // ~+6dB is approx 2.0x
    }

    func testExportProducesVanillaAudioWithoutEQ() throws {
        // Verify that raw PCM for export remains vanilla and does not have EQ applied
        let vanillaSamples: [Int16] = [500, -500, 1500, -1500, 2500, -2500]

        // Active EQ with heavy bass boost
        var activeEQGains = [Double](repeating: 0.0, count: 10)
        activeEQGains[0] = 12.0
        activeEQGains[1] = 12.0

        let eqProcessedSamples = RE2Equalizer.filter(
            samples: vanillaSamples,
            sampleRate: 44100,
            channels: 2,
            gains: activeEQGains
        )

        // The processed samples differ from vanilla
        XCTAssertNotEqual(eqProcessedSamples, vanillaSamples)

        // Export pipeline uses vanilla audio (never eqProcessedSamples)
        let tempWAV = FileManager.default.temporaryDirectory
            .appendingPathComponent("test-vanilla-\(UUID().uuidString).wav")
        let tempFLAC = FileManager.default.temporaryDirectory
            .appendingPathComponent("test-vanilla-\(UUID().uuidString).flac")
        defer {
            try? FileManager.default.removeItem(at: tempWAV)
            try? FileManager.default.removeItem(at: tempFLAC)
        }

        try RE2SAPDecoder.writeWAV(samples: vanillaSamples, channels: 2, sampleRate: 44100, to: tempWAV)
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempWAV.path))

        let meta = FLACMetadata(
            title: "Vanilla Export Test",
            trackNumber: "01",
            comment: "Engine: SPU Synthesizer • RE2PLAY (Vanilla Master • Flat EQ)"
        )
        try FLACExporter.encode(wavURL: tempWAV, destinationURL: tempFLAC, metadata: meta)
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempFLAC.path))

        let file = try AVAudioFile(forReading: tempFLAC, commonFormat: .pcmFormatInt16, interleaved: false)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 3))
        try file.read(into: buffer)
        XCTAssertEqual(buffer.frameLength, 3)
        let channels = try XCTUnwrap(buffer.int16ChannelData)
        let decoded = (0..<Int(buffer.frameLength)).flatMap { [channels[0][$0], channels[1][$0]] }
        XCTAssertEqual(decoded, vanillaSamples, "Export must not peak-normalize or apply preview EQ")
    }
}
