import XCTest

@testable import RE2PLAY

final class RoomMixerTests: XCTestCase {
  func testEvidence() throws {
    let db = RoomCatalog.shared
    XCTAssertEqual(db.pairs.count, 340)
    XCTAssertEqual(Set(db.pairs.map(\.code)).count, 124)
    XCTAssertEqual(db.blocks.values.flatMap { $0 }.flatMap(\.commands).count, 2068)
    XCTAssertEqual(db.same.count, 112)
    XCTAssertTrue(
      db.blocks["101"]!.contains { $0.commands == [[0, 2, 0, 90, 0], [1, 1, 0, 90, 65]] })
  }

  func testRoomLimiterDoesNotEraseGain() throws {
    let full = RE2BGMSynthesizer.Stereo(left: [0.6, -0.3], right: [0, 0.4])
    let quiet = RE2BGMSynthesizer.Stereo(left: [0.3, -0.15], right: [0, 0.2])
    let a = try RE2BGMSynthesizer.finish(full, reverb: false, normalize: false)
    let b = try RE2BGMSynthesizer.finish(quiet, reverb: false, normalize: false)
    for (l, r) in zip(a.samples, b.samples) {
      XCTAssertLessThanOrEqual(abs(Int(l) - 2 * Int(r)), 1)
    }
  }

  func testRoomCoverageAndRendering() throws {
    guard let dir = ProcessInfo.processInfo.environment["RE2PLAY_TEST_BGM_DIR"] else {
      throw XCTSkip("Requires clean audio folder")
    }
    let library = RE2AudioLibrary.scan(at: URL(fileURLWithPath: dir))
    let rows = RoomMix.rows(files: library.sequences, recordings: library.sapURLs)
    XCTAssertEqual(Set(rows.map(\.name)).count, rows.count)
    let layers = rows.flatMap { $0.room!.layers }
    let sources = Set(layers.map(\.source))
    XCTAssertEqual(Set(library.sequences.map(\.baseName)).subtracting(sources), [])
    XCTAssertEqual(Set(layers.map { "\($0.source)-\($0.index)" }).count, 137)
    XCTAssertTrue(rows.allSatisfy { $0.room!.audible })
    let rooms = Dictionary(uniqueKeysWithValues: rows.compactMap(\.room).map { ($0.id, $0) })
    var witnesses = Set<String>()
    for var mix in rooms.values where mix.observationKey != nil {
      for index in [-1] + Array(mix.presets.indices) {
        mix.apply(index)
        witnesses.insert(try XCTUnwrap(mix.observationKey))
      }
    }
    XCTAssertTrue(Set(RoomObservations.counts.keys).isSubset(of: witnesses))
    XCTAssertEqual(RoomObservations.counts.values.reduce(0, +), 216)
    for (sap, match) in RoomMatch.table {
      XCTAssertNotNil(match.resolve(try XCTUnwrap(rooms[match.room]), sap: sap), sap)
    }
    XCTAssertEqual(RoomMatch.table.count, 100)
    XCTAssertEqual(rooms.count, 340)
    XCTAssertEqual(rooms.values.filter { $0.selected == -2 }.count, 2)
    let kendo = try XCTUnwrap(rows.first { $0.name == "R101-41C0" })
    var room = try XCTUnwrap(kendo.room)
    XCTAssertEqual(room.focus.source, "SUB_00")
    XCTAssertEqual(room.focus.bank, "MAIN01")
    XCTAssertEqual(room.focus.missing, 0)
    XCTAssertEqual(room.focus.strips.first?.volume, 89)
    XCTAssertEqual(room.layers.map(\.active), [false, true])
    XCTAssertEqual(kendo.recording(in: [:])?.lastPathComponent, "SUB00.SAP")
    let pcm = try RE2Render.load(item: kendo, sap: nil, mode: .bgm, reverb: false, loopCount: 1)
    XCTAssertEqual(pcm.nativeLoop?.count, 529200)
    XCTAssertTrue(pcm.samples.contains { $0 != 0 })
    room.apply(-1)
    XCTAssertFalse(room.audible)
    XCTAssertThrowsError(try room.render(reverb: false, loopCount: 1))
    room.apply(-2)
    XCTAssertTrue(room.layers.allSatisfy(\.audible))
    room.edit(channel: 0, strip: -1, volume: 64, pan: 32)
    XCTAssertEqual(room.layers[1].strips[0].volume, 64)
    let combined = try room.render(reverb: false, loopCount: 1)
    XCTAssertNotEqual(combined.samples, pcm.samples)
    XCTAssertNil(combined.loop)

    var sewer = try XCTUnwrap(rows.first { $0.name == "R400-0F99" }?.room)
    let i = try XCTUnwrap(sewer.presets.firstIndex { $0.label.hasSuffix("1728") })
    sewer.apply(i)
    XCTAssertEqual(sewer.layers[0].strips.map(\.volume), [110, 90, 100])
    XCTAssertEqual(sewer.layers[0].strips.map(\.pan), [64, 64, 30])
    XCTAssertEqual(sewer.layers[0].missing, 100)
    XCTAssertTrue(sewer.change(["channel": 0, "only": 1]))
    XCTAssertEqual(sewer.layers[0].strips.map(\.volume), [110, 0, 100])
    XCTAssertTrue(sewer.change(["reference": "MAIN0F_1"]))
    XCTAssertFalse(sewer.change(["reference": "SUB00"]))
    XCTAssertFalse(sewer.change(["channel": 0, "strip": 0, "volume": 128, "pan": 64]))
    sewer.apply(i)
    XCTAssertEqual(sewer.layers[0].strips[1].volume, 90)
    XCTAssertEqual(rows.first { $0.name == "Free-SUB_1D" }?.room?.focus.missing, 54)
    XCTAssertEqual(rows.first { $0.name == "R410-14F6" }?.room?.layers[1].missing, 0)
    let partial = RoomMix.rows(
      files: library.sequences.filter { $0.name == "SUB_00" }, recordings: [:])
    XCTAssertTrue(partial.isEmpty)
    print(
      "Room catalog", rows.count, "rows", Set(layers.map { "\($0.source)-\($0.index)" }).count,
      "layers",
      rows.filter { $0.room!.selected == -2 }.count, "manual",
      Set(layers.flatMap(\.references)).count, "SAP")
  }
}
