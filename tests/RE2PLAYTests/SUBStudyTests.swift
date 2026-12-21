import XCTest
@testable import RE2PLAY

final class SUBStudyTests: XCTestCase {
    private func collection() throws -> ([SequenceInfo], [String: URL]) {
        guard let dir = ProcessInfo.processInfo.environment["RE2PLAY_TEST_BGM_DIR"] else {
            throw XCTSkip("Requires the clean RE2 PC collection")
        }
        let catalog = RE2AudioLibrary.scan(at: URL(fileURLWithPath: dir))
        return (catalog.sequences, catalog.sapURLs)
    }

    func testBothSequencesAndNoNumericFallback() throws {
        let (files, recordings) = try collection()
        let rows = SUBStudy.rows(files: files, recordings: recordings)
        XCTAssertEqual(rows.count, 78)
        XCTAssertEqual(Set(rows.map(\.id)).count, 78)
        XCTAssertEqual(rows.compactMap { $0.recording(in: recordings) }.count, 52)
        let pair = rows.filter { $0.baseName == "SUB_0F" }
        XCTAssertEqual(pair.map(\.name), ["SUB_0F-S1", "SUB_0F-S2"])
        XCTAssertEqual(pair.compactMap { $0.recording(in: recordings)?.lastPathComponent }, ["SUB11.SAP", "SUB12.SAP"])
        XCTAssertEqual(try pair.map { try $0.playbackFile().primarySequence?.noteCount }, [49, 82])
        for item in pair {
            let duration = BGMParser.playlistDuration(url: item.url, sequenceIndex: item.study?.index)
            let sequence = try XCTUnwrap(item.playbackFile().primarySequence)
            XCTAssertEqual(duration?.seconds, Int(sequence.durationSeconds.rounded()))
        }
        let unresolved = try XCTUnwrap(rows.first { $0.baseName == "SUB_19" })
        XCTAssertNil(unresolved.recording(in: ["SUB19": unresolved.url]))
        let original = try XCTUnwrap(rows.first { $0.name == "SUB_1D-S1" })
        let companion = try XCTUnwrap(rows.first { $0.name == original.study?.related })
        XCTAssertEqual(companion.name, "SUB_36-S1")
        let partial = try original.playbackFile()
        let complete = try companion.playbackFile()
        XCTAssertEqual(partial.primarySequence?.events, complete.primarySequence?.events)
        XCTAssertEqual(partial.missingProgramNotes, 54)
        XCTAssertEqual(complete.missingProgramNotes, 0)
        XCTAssertNil(original.study?.bank)
        let muted = try XCTUnwrap(rows.first { $0.name == "SUB_1B-S1" })
        XCTAssertNil(muted.study?.bank)
        XCTAssertEqual(try muted.playbackFile().missingProgramNotes, 100)
        XCTAssertTrue(muted.study?.finding?.contains("start muted") == true)
        XCTAssertEqual(files.count, 116)
    }

    func testCandidateBankPreservesSequenceAndLoop() throws {
        let (files, recordings) = try collection()
        let original = try XCTUnwrap(files.first { $0.baseName == "SUB_00" })
        let parsed = try original.playbackFile()
        XCTAssertEqual(parsed.missingProgramNotes, 93)
        let cue = try XCTUnwrap(SUBStudy.rows(files: files, recordings: recordings).first { $0.baseName == "SUB_00" })
        let resolved = try cue.playbackFile()
        XCTAssertEqual(resolved.url.lastPathComponent, "MAIN01.BGM")
        XCTAssertEqual(resolved.primarySequence?.events, parsed.primarySequence?.events)
        XCTAssertEqual(resolved.missingProgramNotes, 0)
        let output = try RE2Render.load(item: cue, sap: nil, mode: .bgm, reverb: false, loopCount: 1)
        XCTAssertTrue(output.samples.contains { $0 != 0 })
        let direct = try RE2BGMSynthesizer.synthesize(file: resolved, reverb: false, pitchModel: .study)
        XCTAssertTrue(output.samples == direct.samples)
        let originalPitch = try RE2BGMSynthesizer.synthesize(file: resolved, reverb: false)
        XCTAssertFalse(output.samples == originalPitch.samples)
        XCTAssertEqual(output.nativeLoop?.count, 12 * 44100)
        XCTAssertEqual(cue.recording(in: recordings)?.lastPathComponent, "SUB00.SAP")
        let isolated = try XCTUnwrap(SUBStudy.rows(files: [original], recordings: [:]).first)
        XCTAssertNil(isolated.study?.bank)
        XCTAssertThrowsError(try RE2Render.load(item: isolated, sap: nil, mode: .bgm, reverb: false, loopCount: 1))
    }

    func testUnrecognizedDonorAndRecordingAreNotSubstituted() throws {
        let (files, _) = try collection()
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let original = try XCTUnwrap(files.first { $0.baseName == "SUB_00" })
        for file in ["MAIN01.BGM", "SUB_00.BGM", "SUB00.SAP"] {
            try FileManager.default.copyItem(at: original.url, to: root.appendingPathComponent(file))
        }
        let catalog = RE2AudioLibrary.scan(at: root)
        let cue = try XCTUnwrap(SUBStudy.rows(files: catalog.sequences, recordings: catalog.sapURLs).first)
        XCTAssertNil(cue.study?.bank)
        XCTAssertNil(cue.recording(in: catalog.sapURLs))
    }
}
