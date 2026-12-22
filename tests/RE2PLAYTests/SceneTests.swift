import XCTest

@testable import RE2PLAY

final class SceneTests: XCTestCase {
  func testKendoCompetition() throws {
    var pool = KendoCompetition()
    pool.effect(0, key: 61)
    XCTAssertEqual(pool.take(40, length: 10, priority: 2)?.slot, 1)
    let reused = try XCTUnwrap(pool.take(41, length: 10, priority: 2))
    XCTAssertEqual(reused.slot, 0)
    XCTAssertFalse(reused.previous)
    XCTAssertTrue(try XCTUnwrap(pool.take(51, length: 10, priority: 2)).previous)

    var full = KendoCompetition()
    for _ in 0..<20 { _ = full.take(0, length: 100, priority: 2) }
    XCTAssertNil(full.take(1, length: 10, priority: 0))

    var release = KendoCompetition()
    release.effect(0, key: 71)
    release.effect(1, key: 60)
    for _ in 0..<18 { _ = release.take(2, length: 100, priority: 2) }
    XCTAssertEqual(release.take(54, length: 30, priority: 0)?.slot, 1)
    XCTAssertEqual(release.take(55, length: 30, priority: 0)?.slot, 0)
  }

  func testKendoDriver() {
    XCTAssertEqual((0..<6).map { KendoDriver.predict($0 * 49).sample },
      [2296543, 2825667, 3354789, 3883913, 4413035, 4942159])
    XCTAssertEqual(KendoDriver.predict(16 * 49).sample - KendoDriver.predict(0).sample,
      16 * 529123 + 2)
    func latch(_ cycle: Int) -> Bool {
      KendoDriver.Attack(keyOn: cycle, maskWrite: cycle + 130, previous: false,
        requested: true).wet
    }
    XCTAssertTrue(latch(634))
    XCTAssertFalse(latch(635))
    XCTAssertFalse(latch(764))
    XCTAssertTrue(latch(765))
  }

  func testHeldVoicesKeepTheirPanAcrossCutsAndLoop() {
    let notes = [0, 2].map {
      SceneNote(
        start: $0, program: 0, key: 60, pitch: 4096, velocity: 127, toneVolume: 127, tonePan: 64,
        channelPan: 64, samples: [1, 1, 1])
    }
    let plan = RE2LoopPlan(frames: 4, start: 0, loop: 0..<4)
    let bus = SceneBus(
      [SIMD2(16383, 0), SIMD2(0, 16383)].map {
        SceneSet.Clip(notes: notes, gains: [$0, $0], plan: plan, group: 0)
      })
    func read(_ slot: Int, _ n: Int) -> [[Float]] {
      var l = [Float](repeating: 0, count: n)
      var r = l
      bus.select(.init(slot: slot))
      bus.fill(n, &l, &r)
      return [l, r]
    }
    let unity: Float = 32764.0 / 32768  // two stages at 0x3fff
    XCTAssertEqual(read(0, 1), [[unity], [0]])
    XCTAssertEqual(read(1, 3), [[unity, unity, 0], [0, unity, unity]])
    XCTAssertEqual(read(0, 1), [[unity], [unity]])
    XCTAssertEqual(read(-1, 1), [[0], [0]])
  }

  func verifyKendo(_ clip: SceneSet.Clip) throws {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent("docs/kendo-voices.csv")
    let rows = try String(contentsOf: url).split(separator: "\n").dropFirst().map {
      $0.split(separator: ",").compactMap { Int($0) }
    }
    XCTAssertEqual(rows.count, 93)
    let actual = clip.notes.enumerated().map { i, n in
      [n.start, n.program, n.key, n.pitch, clip.gains[i].x, clip.gains[i].y]
    }
    XCTAssertEqual(actual.count, rows.count + 3 * 49)
    for (r, attack) in zip(rows, actual) {
      let expected = [KendoClock.attack(r[9] - 475), r[1], r[2], r[12], r[13], r[14]]
      XCTAssertEqual(attack, expected, "Key-on order or registers at tick \(r[0])")
    }
    XCTAssertEqual(clip.plan.loop, 1767418..<2296541)
    XCTAssertEqual(clip.notes.count, KendoDriver.firstNote + KendoDriver.bodyNotes)
    XCTAssertThrowsError(try KendoDriver.read("0 130 0 1 1 7 49", notes: clip.notes))
    XCTAssertThrowsError(try KendoDriver.read("1760923523 1760923653 0 1 1 7 49", notes: clip.notes))
    let bodies = [44, 93, 142, 191]
    XCTAssertEqual(bodies.map { clip.notes[$0].start }, [180051, 709173, 1238297, 1767421])
    XCTAssertEqual(bodies.map { index in
      clip.notes[index..<(index + 49)].filter { !$0.reverb }.count
    }, [3, 3, 4, 2])
    XCTAssertEqual(clip.notes.prefix(93).filter { !$0.reverb }.map(\.key), [48, 48, 48, 36, 64, 55, 50])
    XCTAssertEqual(clip.notes.filter { $0.sustain != nil }.map(\.key), [77, 76])
    XCTAssertEqual(clip.notes[4].start, 12 * 735 - 3)
    let held = try XCTUnwrap(clip.notes.firstIndex(where: { $0.key == 77 && $0.program == 5 }))
    let fade = try String(
      contentsOf: url.deletingLastPathComponent().appendingPathComponent("kendo-fade.csv")
    )
    .split(separator: "\n").dropFirst().compactMap { Int($0.split(separator: ",")[1]) }
    XCTAssertEqual(fade.count, 90)
    XCTAssertEqual((0..<90).map { clip.fade[$0 * clip.notes.count + held].x }, fade)
    XCTAssertEqual(clip.fade[held].x, 1411)
    XCTAssertEqual(clip.fade[89 * clip.notes.count + held].x, 47)
  }

  @MainActor
  func testOpeningRooms() throws {
    guard let path = ProcessInfo.processInfo.environment["RE2PLAY_TEST_BGM_DIR"] else {
      throw XCTSkip("Requires local BGM")
    }
    let root = URL(fileURLWithPath: path)
    let files = ["MAIN0B", "SUB_01", "MAIN01", "SUB_00", "MAIN00"].map {
      root.appendingPathComponent($0 + ".BGM")
    }
    let set = try SceneSet(RoomCatalog.shared.build(files: files, recordings: []), timing: .legacy)
    XCTAssertEqual(set.clips.count, 15)
    XCTAssertEqual(set.cues.map(\.count), [9, 4, 8])
    XCTAssertEqual(set.cues[1].map { $0.slot < 0 }, [true, false, false, true])
    XCTAssertTrue(set.cues[1][2].levels.contains("SUB_00  ·  Bank 89/64"))
    XCTAssertEqual(Set(set.cues[2].map(\.slot)).count, 3)
    for (r, row) in set.cues.enumerated() where r != 1 {
      for cue in row {
        let clip = set.clips[cue.slot]
        XCTAssertNotNil(clip.plan.loop)
        XCTAssertEqual(clip.plan, set.clips[row[0].slot].plan)
      }
    }
    try verifyKendo(set.clips[set.cues[1][2].slot])
    let replay = SceneBus(set.clips)
    replay.select(.init(slot: set.cues[0][0].slot, replay: 1, destination: set.cues[0][1].slot))
    func peak(_ frames: Int) -> Float {
      var l = [Float](repeating: 0, count: frames)
      var r = l
      replay.fill(frames, &l, &r)
      return l.reduce(Float.zero) { max($0, abs($1)) }
    }
    XCTAssertEqual(peak(226 * 735), 0)
    XCTAssertGreaterThan(peak(100 * 735), 0)
    replay.select(.init(slot: set.cues[1][1].slot, replay: 2, destination: set.cues[1][2].slot))
    XCTAssertGreaterThan(peak(475 * 735), 0)
    // The pre-transition voices stop, but their shared reverb decays.
    XCTAssertGreaterThan(peak(5 * 735), 0)
    XCTAssertGreaterThan(peak(10 * 735), 0)
    // Replaying after SUB_00 must restore a fresh copy of MAIN01's delay memory.
    func handoff(_ id: Int, _ split: Int) -> [[Float]] {
      replay.select(.init(slot: set.cues[1][1].slot, replay: id, destination: set.cues[1][2].slot))
      if split > 0 { _ = peak(split) }
      let lead = ShopPrelude.stop - split
      var l = [Float](repeating: 0, count: lead + 8192)
      var r = l
      replay.fill(l.count, &l, &r)
      return [Array(l.suffix(8192)), Array(r.suffix(8192))]
    }
    XCTAssertEqual(handoff(3, 0), handoff(4, ShopPrelude.stop - 1))
    let player = ScenePlayer(set)
    try player.offline()
    for (room, cue) in [(0, 0), (0, 8), (1, 1), (1, 2), (1, 3), (2, 5)] {
      try player.change(room, cue, overlay: room == 0, playing: true)
      let levels = try (0..<32).map { _ in try player.peak() }
      if room == 1 && cue == 3 {
        XCTAssertLessThanOrEqual(levels.last!, 2.0 / 32768)
      } else {
        XCTAssertGreaterThan(levels.max()!, 0)
      }
      try player.change(room, cue, overlay: false, playing: false)
    }
    player.stop()
  }
}
