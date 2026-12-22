import Foundation
import XCTest

@testable import RE2PLAY

// Cycle model for the assisted SLUS_007.48 experiment under PCSX-Redux.
// Times are relative to the even service boundary at the start of SUB_00.
struct KendoScheduler {
  static let period = 263 * 2146
  static let voices = 22
  static let sustained = (1 << 7) | (1 << 14)

  // Interpreter costs from 8007D720 through the store at 80079598.
  // Two cycles per instruction, one extra per data access.
  static func work(live: Int, clear: Int, pitch: Int, starts: Int) -> Int {
    let sample = 1878 - 21 * live
    let cleanup = 1320 + 20 * clear
    let writes = 2036 + 779 * pitch + 1046 * starts
    return 55 + sample + cleanup + writes + 139
  }

  static func motorDelay(active: Bool, previous: Bool) -> Int {
    (active ? 53 : 0) + (active == previous ? 0 : active ? 20 : -20)
  }

  // Bend writes still visit released programs until their slots are reused.
  // These are score offsets within one body, independent of the pass.
  static let bends9: Set<Int> = [180, 232, 240, 315, 360, 367, 375, 382, 390, 480]
  static let bends10: Set<Int> = [
    0, 45, 120, 240, 292, 315, 375, 382, 390, 480, 607, 615, 622, 630, 637, 645,
  ]

  private var envelopes = [Int](repeating: sustained, count: 7920)
  private var starts = [Int](repeating: 0, count: 7920)
  private var program = [Int](repeating: 0, count: voices)

  init() { program[14] = 10 }

  mutating func start(_ n: Int, slot: Int, live: Int, instrument: Int) {
    let bit = 1 << slot
    program[slot] = instrument
    starts[n] |= bit
    // ENVX has already been sampled when this update's KON takes effect.
    for t in (n + 1)..<min(7920, n + 1 + max(0, live)) {
      envelopes[t] |= bit
    }
  }

  func latency(_ n: Int) -> Int {
    // 80082018 intersects entries 0...14 of a 16-update silence ring.
    // Entry 15 is skipped. New allocations also invalidate silence.
    var occupied = starts[n] | starts[n - 1]
    for t in (n - 15)...n where t % 16 != 5 { occupied |= envelopes[t] }
    var pitch = 0
    let offset = n % 720
    for slot in program.indices where starts[n] & (1 << slot) == 0 {
      if (program[slot] == 9 && Self.bends9.contains(offset))
        || (program[slot] == 10 && Self.bends10.contains(offset)) { pitch += 1 }
    }
    return Self.work(
      live: envelopes[n].nonzeroBitCount, clear: Self.voices - occupied.nonzeroBitCount,
      pitch: pitch, starts: starts[n].nonzeroBitCount)
  }

  struct Event {
    let owner: Int
    let previous: Bool
    let estimated: Int
    let dispatched: Int?
  }

  static func predict(
    notes: [SceneNote], effects: [(Int, Int)], motors: [(Int, Int)],
    dispatch: [(Int, Int)], firstUpdate: Int
  ) throws -> [Event] {
    let invalid = CocoaError(.fileReadCorruptFile)
    guard notes.count >= KendoDriver.firstNote + KendoDriver.bodyNotes,
      effects.count == 426, effects.allSatisfy({ (985..<7920).contains($0.0) }),
      effects.map({ $0.0 }) == effects.map({ $0.0 }).sorted(),
      motors.map({ $0.0 }) == Array(stride(from: 982, to: 7918, by: 2)),
      motors.allSatisfy({ (0...1).contains($0.1) }),
      firstUpdate == 480 || firstUpdate == 982,
      dispatch.isEmpty || (dispatch.map({ $0.0 }) == Array(firstUpdate..<7920)
        && dispatch.allSatisfy({ (0...Int.max / 2).contains($0.1) })
        && zip(dispatch, dispatch.dropFirst()).allSatisfy({ $0.1 < $1.1 }))
    else { throw invalid }
    // At 480 the intro has four starts, eleven nonzero envelopes and
    // seven clear slots. IRQ dispatch to driver entry takes 502 cycles.
    let initial = work(live: 11, clear: 7, pitch: 0, starts: 4)
    // The machine run begins after the intro. Project its first computed
    // dispatch back to update 480 before rounding to a service boundary.
    let intro = (dispatch.first?.1 ?? 0) - (firstUpdate - 480) * period
    let epoch = (intro + 502 + initial) / 1536 * 1536
    func motor(_ n: Int) -> Bool { motors[(n - 3 - 982) / 2].1 == 1 }
    var pool = KendoCompetition()
    var scan = Self()
    var cursor = 0
    var events = [Event]()
    let origin = notes[KendoDriver.firstNote].start
    let score = notes.dropFirst(KendoDriver.firstNote).prefix(KendoDriver.bodyNotes).map {
      (KendoCompetition.Part($0, origin: origin), $0.program)
    }
    for body in 1...10 {
      var index = 0
      while index < score.count {
        let offset = score[index].0.frame
        let n = body * 720 + offset
        guard (0..<720).contains(offset) else { throw invalid }
        // Pending score requests precede effects on the same update.
        while cursor < effects.count && effects[cursor].0 < n {
          let (t, key) = effects[cursor]
          if let fx = pool.effect(t, key: key) {
            scan.start(t, slot: fx.slot, live: fx.live, instrument: -1)
          }
          cursor += 1
        }
        var chord = [(slot: Int, previous: Bool)]()
        repeat {
          let (part, instrument) = score[index]
          guard let owner = pool.take(n, length: part.length, priority: part.priority)
          else { throw invalid }
          scan.start(n, slot: owner.slot, live: part.live, instrument: instrument)
          chord.append(owner)
          index += 1
        } while index < score.count && score[index].0.frame == offset
        while cursor < effects.count && effects[cursor].0 == n {
          if let fx = pool.effect(n, key: effects[cursor].1) {
            scan.start(n, slot: fx.slot, live: fx.live, instrument: -1)
          }
          cursor += 1
        }
        guard body >= 5 else { continue }
        let work = scan.latency(n)
        // Typical entry phase by parity from the first four bodies.
        let entry = (n - 480) * period - 8695 + n % 2
          + motorDelay(active: motor(n), previous: motor(n - 1))
        let fromIRQ = dispatch.isEmpty ? nil : dispatch[n - firstUpdate].1 - epoch + 502 + work
        for owner in chord {
          events.append(Event(owner: owner.slot, previous: owner.previous,
                              estimated: entry + work, dispatched: fromIRQ))
        }
      }
    }
    return events
  }
}

final class KendoSchedulerTests: XCTestCase {
  func testWorkAndMotorTransitions() {
    XCTAssertEqual(KendoScheduler.work(live: 11, clear: 7, pitch: 0, starts: 4), 9521)
    XCTAssertEqual(KendoScheduler.motorDelay(active: true, previous: false), 73)
    XCTAssertEqual(KendoScheduler.motorDelay(active: true, previous: true), 53)
    XCTAssertEqual(KendoScheduler.motorDelay(active: false, previous: true), -20)
    XCTAssertEqual(KendoScheduler.motorDelay(active: false, previous: false), 0)
  }

  func testSilenceHistory() {
    let idle = KendoScheduler()
    var model = idle
    model.start(99, slot: 1, live: 1, instrument: -1)
    XCTAssertEqual(model.latency(99) - idle.latency(99), 1046 - 20)
    XCTAssertEqual(model.latency(100) - idle.latency(100), -21 - 20)
    XCTAssertEqual(model.latency(115) - idle.latency(115), -20)
    XCTAssertEqual(model.latency(116), idle.latency(116))
    model.start(116, slot: 2, live: 1, instrument: -1)
    // 117 is in the skipped ring cell. The previous start still blocks it once.
    XCTAssertEqual(model.latency(117) - idle.latency(117), -21 - 20)
    XCTAssertEqual(model.latency(118), idle.latency(118))
  }

  func testReleasedPitchWrites() {
    let idle = KendoScheduler()
    var model = idle
    model.start(100, slot: 1, live: 1, instrument: 9)
    XCTAssertEqual(model.latency(180) - idle.latency(180), 779)
    model.start(180, slot: 1, live: 1, instrument: -1)
    XCTAssertEqual(model.latency(180) - idle.latency(180), 1046 - 20)
    XCTAssertEqual(model.latency(232), idle.latency(232))
  }
}
