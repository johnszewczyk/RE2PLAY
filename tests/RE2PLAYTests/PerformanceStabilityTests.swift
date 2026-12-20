import Foundation
import XCTest
@testable import RE2PLAY

final class PerformanceStabilityTests: XCTestCase {
    func testIndexKeepsFileSizeAndReadsShortHeaderWithSAPAlias() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let assets = root.appendingPathComponent("Assets")
        try fm.createDirectory(at: assets, withIntermediateDirectories: true)
        let bgm = assets.appendingPathComponent("sub_2.BGM")
        let sap = assets.appendingPathComponent("sub_2.sap")
        var bytes = Data("pQESabcdefghijkl".utf8)
        bytes.append(Data(repeating: 0xcc, count: 100_000))
        try bytes.write(to: bgm)
        try Data([1, 2, 3]).write(to: sap)
        try fm.createDirectory(at: assets.appendingPathComponent("fake.BGM"), withIntermediateDirectories: true)
        let catalog = RE2AudioLibrary.scan(at: root)
        XCTAssertEqual(catalog.sequences.map(\.name), ["sub_2"])
        XCTAssertEqual(catalog.sequences.first?.signature, "pQES")
        XCTAssertEqual(catalog.sequences.first?.size, 100_016)
        XCTAssertEqual(catalog.sequences.first?.header.split(separator: " ").count, 16)
        XCTAssertEqual(catalog.sapURLs["SUB_2"]?.resolvingSymlinksInPath(), sap.resolvingSymlinksInPath())
        XCTAssertEqual(catalog.sapURLs["SUB2"]?.resolvingSymlinksInPath(), sap.resolvingSymlinksInPath())
    }

    func testStopAndRetrySameTrackInvalidateEarlierCompletions() {
        var request = RE2PlaybackRequest()
        let firstRender = request.begin()
        XCTAssertTrue(request.current(firstRender))
        request.invalidate()
        XCTAssertFalse(request.current(firstRender), "Stop must not let a pending render start audio")
        let retrySameTrack = request.begin()
        XCTAssertFalse(request.current(firstRender), "An old render of the same track can never win")
        XCTAssertTrue(request.current(retrySameTrack))
        let switchModes = request.begin()
        XCTAssertFalse(request.current(retrySameTrack))
        XCTAssertTrue(request.current(switchModes))
    }
}

extension PerformanceStabilityTests {
    func testMarkedLoopPlanPlaysIntroOnceAndWrapsAtTheExclusiveEndFrame() {
        let plan = RE2LoopPlan(frames: 12, start: 0, loop: 3..<8)
        XCTAssertEqual(plan.prefix, 0..<8)
        XCTAssertEqual((0...14).map(plan.frame(after:)), [0, 1, 2, 3, 4, 5, 6, 7, 3, 4, 5, 6, 7, 3, 4])
        let seek = RE2LoopPlan(frames: 12, start: 5, loop: 3..<8)
        XCTAssertEqual((0...4).map(seek.frame(after:)), [5, 6, 7, 3, 4])
        let whole = RE2LoopPlan(frames: 8, start: 6, loop: 0..<8)
        XCTAssertEqual((0...4).map(whole.frame(after:)), [6, 7, 0, 1, 2])
        XCTAssertEqual(RE2LoopPlan.markedRange(start: 0.25, end: 0.75, rate: 8, frames: 8), 2..<6)
        XCTAssertNil(RE2LoopPlan.markedRange(start: 0.25, end: 1.2, rate: 8, frames: 8))
        XCTAssertNil(RE2LoopPlan.markedRange(start: .infinity, end: 1, rate: 8, frames: 8))
    }

    @MainActor
    func testNativeOfflineTransportQueuesIntroAndRepeatedSampleFrames() throws {
        let samples = ([512, 1024, 2048, 4096, 8192, 16384] as [Int16]).flatMap { [$0, -$0] }
        let player = try RE2PlaybackTransport(samples: samples, channels: 2, sampleRate: 44100,
                                              loop: 1..<4, offline: true) { XCTFail("Loop must not end") }
        defer { player.stop() }
        try player.play()
        let output = try player.renderOffline(frames: 12)
        let expected = [512, 1024, 2048, 4096, 1024, 2048, 4096, 1024, 2048, 4096, 1024, 2048].map { Float($0) / 32768 }
        XCTAssertEqual(output, expected)
    }
}

extension PerformanceStabilityTests {
    @MainActor
    func testOptInDeClickSmoothsSeamWithoutMovingFramesOrChangingIntro() throws {
        let mono = (0..<32).map { Int16(1000 + 200 * $0) }
        let stereo = mono.flatMap { [$0, -$0] }
        let player = try RE2PlaybackTransport(samples: stereo, channels: 2, sampleRate: 44100, loop: 8..<24,
                                              deClick: true, offline: true) { XCTFail("Loop must not end") }
        defer { player.stop() }
        try player.play()
        let actual = try player.renderOffline(frames: 56)
        XCTAssertEqual(actual.count, 56)
        let original = mono.map { Float($0) / 32768 }
        XCTAssertEqual(Array(actual[0..<24]), Array(original[0..<24]), "Intro and first pass stay untouched")
        XCTAssertEqual(actual[24], actual[23], "No sample-value jump at the first repeat")
        XCTAssertEqual(actual[40], actual[39], "No sample-value jump at subsequent repeats")
        XCTAssertEqual(Array(actual[28..<40]), Array(original[12..<24]))
        XCTAssertEqual(Array(actual[44..<56]), Array(original[12..<24]))
    }
}
