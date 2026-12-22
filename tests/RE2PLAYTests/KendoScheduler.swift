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
  static func bends(_ keys: Set<Int>) -> Set<Int> {
    Set(KendoRepeats.pitch.keys.compactMap { id in
      let update = id / 100 + 475
      return (2880..<3600).contains(update) && keys.contains(id % 100) ? update % 720 : nil
    })
  }
  static let bends9 = bends([63, 64])
  static let bends10 = bends([66, 76])

  private var envelopes = [Int](repeating: sustained, count: 7920)
  private var starts = [Int](repeating: 0, count: 7920)
  private var program = [Int](repeating: 0, count: voices)

  private var keys = [Int](repeating: 0, count: voices)

  init() {
    program[14] = 10
    keys[14] = 76
  }

  mutating func start(_ n: Int, slot: Int, live: Int, instrument: Int, key: Int = 0) {
    keys[slot] = key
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
    return Self.work(
      live: envelopes[n].nonzeroBitCount, clear: Self.voices - occupied.nonzeroBitCount,
      pitch: pitchMask(n).nonzeroBitCount, starts: starts[n].nonzeroBitCount)
  }

  private func pitchMask(_ n: Int) -> Int {
    var mask = 0
    for slot in program.indices where starts[n] & (1 << slot) == 0 {
      if (program[slot] == 9 && Self.bends9.contains(n % 720))
        || (program[slot] == 10 && Self.bends10.contains(n % 720)) { mask |= 1 << slot }
    }
    return mask
  }

  // Walk backwards from the computed key-on, accounting for work on
  // higher slots. The pitch store on a continuing voice precedes key-off.
  func controls(_ n: Int, keyOn: Int) -> String {
    func sample(_ c: Int) -> Int { 5 * 735 + (c + 3) / 768 - 1 }
    let frame = n - 475
    var text = "off \(frame) 0 \(sample(keyOn - 87))\n"
    let bend = pitchMask(n)
    var end = keyOn
    for slot in program.indices.reversed() {
      let bit = 1 << slot
      if starts[n] & bit != 0 {
        end -= 1046
      } else if bend & bit != 0 {
        let cycle = end - 618 - (Self.voices - 1 - slot) * 103
        text += "bend \(frame) \(keys[slot]) \(sample(cycle))\n"
        end -= 779
      }
    }
    return text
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
  ) throws -> (events: [Event], automation: String) {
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
    var automation = ""
    let origin = notes[KendoDriver.firstNote].start
    let score = notes.dropFirst(KendoDriver.firstNote).prefix(KendoDriver.bodyNotes).map {
      (KendoCompetition.Part($0, origin: origin), $0.program, $0.key)
    }
    guard score.allSatisfy({ (0..<720).contains($0.0.frame) }) else { throw invalid }
    for body in 1...10 {
      var index = 0
      for offset in 0..<720 {
        let n = body * 720 + offset
        var chord = [(slot: Int, previous: Bool, key: Int)]()
        while index < score.count && score[index].0.frame == offset {
          let (part, instrument, key) = score[index]
          guard let owner = pool.take(n, length: part.length, priority: part.priority)
          else { throw invalid }
          scan.start(n, slot: owner.slot, live: part.live, instrument: instrument, key: key)
          chord.append((owner.slot, owner.previous, key))
          index += 1
        }
        while cursor < effects.count && effects[cursor].0 == n {
          if let fx = pool.effect(n, key: effects[cursor].1) {
            scan.start(n, slot: fx.slot, live: fx.live, instrument: -1)
          }
          cursor += 1
        }
        guard body >= 5 else { continue }
        let work = scan.latency(n)
        let fromIRQ = dispatch.isEmpty ? nil : dispatch[n - firstUpdate].1 - epoch + 502 + work
        if let cycle = fromIRQ {
          automation += scan.controls(n, keyOn: cycle)
          for owner in chord {
            let a = KendoDriver.Attack(keyOn: cycle, maskWrite: cycle + 130,
                                       previous: owner.previous, requested: true)
            automation += "\(a.wet ? "wet" : "dry") \(n - 475) \(owner.key) \(a.sample)\n"
          }
        }
        guard !chord.isEmpty else { continue }
        let entry = (n - 480) * period - 8695 + n % 2
          + motorDelay(active: motor(n), previous: motor(n - 1))
        for owner in chord {
          events.append(Event(owner: owner.slot, previous: owner.previous,
                              estimated: entry + work, dispatched: fromIRQ))
        }
      }
      guard index == score.count else { throw invalid }
    }
    return (events, automation)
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

  func testControlBoundaryAndSlotOrder() {
    var model = KendoScheduler()
    // Slot 14 gets a bend at update 3600. Three cycles move the write
    // across the next service boundary. A start above it adds 1046 cycles.
    let cycle = 2000 * 768 - 3 + 618 + 7 * 103
    XCTAssertTrue(model.controls(3600, keyOn: cycle - 1).contains("bend 3125 76 5673"))
    XCTAssertTrue(model.controls(3600, keyOn: cycle).contains("bend 3125 76 5674"))
    model.start(3600, slot: 16, live: 10, instrument: 7)
    XCTAssertTrue(model.controls(3600, keyOn: cycle + 1046).contains("bend 3125 76 5674"))
    XCTAssertThrowsError(try KendoAutomation(model.controls(3600, keyOn: cycle)))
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
