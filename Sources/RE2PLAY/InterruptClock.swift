import Foundation

// Workload replay for the two captured execution paths. Only the initial
// state has a clock. All subsequent boundaries follow from instruction
// counts, interlocks and poll eligibility. See docs/interrupt-clock.md.
struct InterruptClock {
  static let period = 263 * 2146
  struct Tick {
    let blank, vector, dispatch, driver: Int
  }
  struct Poll {
    let flags, cost: Int
  }

  var cycle: Int
  var deadline: Int

  // The CPU tests for interrupts after a taken branch's delay slot.
  // The first poll past the deadline updates the display even if the
  // vector must wait for RFE or a non-COP2 instruction.
  mutating func advance(bulk: Int, polls: [Poll], repeating: Bool,
                        firmware: Int, callback: Int) throws -> Tick {
    cycle += bulk
    if repeating {
      let period = polls.reduce(0) { $0 + $1.cost }
      guard period > 0, cycle < deadline else { throw BGMParseError.missingSequence }
      // Leave the trip containing the first eligible boundary intact.
      cycle += (deadline - cycle - 1) / period * period
    }
    var blank: Int?
    for poll in polls {
      cycle += poll.cost
      if cycle < deadline { continue }
      if blank == nil { blank = cycle }
      guard poll.flags == 1, let blank else { continue }
      let vector = cycle
      cycle += firmware + callback
      deadline += Self.period
      return Tick(blank: blank, vector: vector, dispatch: vector + firmware, driver: cycle)
    }
    throw BGMParseError.missingSequence
  }

  static func run(street: Bool) throws -> [Tick] {
    let seed = street ? RouteWork.street : RouteWork.shop
    guard let data = Data(base64Encoded: seed.path, options: .ignoreUnknownCharacters),
          let text = String(data: try (data as NSData).decompressed(using: .zlib) as Data,
                            encoding: .utf8) else { throw BGMParseError.missingSequence }
    var cpu = InterruptClock(cycle: seed.cycle, deadline: seed.line)
    var ticks = [Tick]()
    for row in text.split(separator: "\n") {
      let fields = try row.split(separator: " ").map { field -> Int in
        guard let n = Int(field), (-32...564398).contains(n) else {
          throw BGMParseError.missingSequence
        }
        return n
      }
      guard let count = fields.first, fields.count == 13 + 5 * abs(count),
            fields.dropFirst().allSatisfy({ $0 >= 0 }) else { throw BGMParseError.missingSequence }
      func cost(_ i: Int) -> Int {
        // Two cycles per instruction, ROM wait, data accesses, MD/GTE stalls.
        fields[i] * 2 + fields[i + 1] * 20 + fields[i + 2] + fields[i + 3]
      }
      let polls = stride(from: 13, to: fields.count, by: 5).map {
        Poll(flags: fields[$0], cost: cost($0 + 1))
      }
      ticks.append(try cpu.advance(bulk: cost(1), polls: polls, repeating: count < 0,
                                   firmware: cost(5), callback: cost(9)))
    }
    guard ticks.count == (street ? 865 : 7920) else { throw BGMParseError.missingSequence }
    return ticks
  }
}
