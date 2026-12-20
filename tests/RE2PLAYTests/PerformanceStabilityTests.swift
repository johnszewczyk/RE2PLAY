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
