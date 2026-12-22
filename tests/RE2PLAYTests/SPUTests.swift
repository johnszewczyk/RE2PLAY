import XCTest

@testable import RE2PLAY

final class SPUTests: XCTestCase {
  func testBendFractionBeforeToneTuning() {
    XCTAssertEqual(SceneNote.pitchWord(76, 72, 0, bend: 7680), 5105)
    XCTAssertEqual(SceneNote.pitchWord(66, 67, 105, bend: 7808), 4022)
    XCTAssertEqual(SceneNote.pitchWord(76, 72, 0, bend: 8192), 5160)
    XCTAssertEqual(SceneNote.pitchWord(76, 72, 0, bend: 127 << 7, up: 1), 5467)
  }

  func testEnvelope() {
    var e = SceneEnvelope(0x80ff, 0x5fcd)
    XCTAssertEqual(
      (0..<5).map { _ in e.step(released: false) }, [14336, 28672, 32256, 32767, 32767])
    for _ in 0..<127 { _ = e.step(released: false) }
    XCTAssertEqual(e.level, 32767)
    XCTAssertEqual(e.stage, .sustain)
    XCTAssertEqual((0..<4).map { _ in e.step(released: true) }, [32767, 32767, 32759, 32759])
    var frozen = SceneEnvelope(0x7f00, 0)
    for _ in 0..<100000 { _ = frozen.step(released: false) }
    XCTAssertEqual(frozen.level, 0)
  }

  func testGaussianSymmetry() {
    for phase in 0..<256 {
      let x = SceneSPU.interpolate(SIMD4(-1024, 5000, 100, 9000), phase: phase)
      XCTAssertEqual(x, SceneSPU.interpolate(SIMD4(9000, 100, 5000, -1024), phase: 255 - phase))
      XCTAssertEqual(
        SceneSPU.interpolate(SIMD4(repeating: 16384), phase: phase), 16320, accuracy: 1)
    }
  }

  func testAllocation() {
    func mix(_ priority: Int, _ level: UInt16, _ incoming: Int) -> Float {
      let notes = (0...22).map { i in
        SceneNote(
          start: i == 22 ? 1 : 0, program: 0, key: i, pitch: 4096, velocity: 127, toneVolume: 127,
          tonePan: 64, channelPan: 64,
          samples: [0.5, 0.5], levels: [i == 1 ? level : 900],
          priority: i == 22 ? incoming : (i == 1 ? priority : 10))
      }
      let gains = notes.indices.map { SIMD2($0 == 0 ? 4096 : ($0 == 1 ? 8192 : 0), 0) }
      let bus = SceneBus([
        .init(notes: notes, gains: gains, plan: .init(frames: 2, start: 0, loop: nil), group: 0)
      ])
      bus.select(.init(slot: 0))
      var l = [Float](repeating: 0, count: 2)
      var r = l
      bus.fill(2, &l, &r)
      return l[1]
    }
    XCTAssertEqual(mix(10, 100, 9), 0.375, accuracy: 0.0001)
    XCTAssertEqual(mix(10, 100, 10), 0.125, accuracy: 0.0001)
    XCTAssertEqual(mix(9, 999, 10), 0.125, accuracy: 0.0001)
    XCTAssertEqual(mix(10, 900, 10), 0.25, accuracy: 0.0001)
  }

  func testStereoReturnAndReset() {
    let rv = SceneReverb()
    XCTAssertEqual(rv.process(SIMD2(30000, 0)), .zero)
    var peak = SIMD2<Int>.zero
    for _ in 0..<24000 {
      let wet = rv.process(.zero)
      peak = SIMD2(max(peak.x, abs(wet.x)), max(peak.y, abs(wet.y)))
    }
    XCTAssertGreaterThan(peak.x, 100)
    XCTAssertGreaterThan(peak.y, 100)
    rv.reset()
    for _ in 0..<10000 { XCTAssertEqual(rv.process(.zero), .zero) }
  }
}
