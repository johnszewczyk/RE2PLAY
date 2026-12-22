import Foundation

// v28 frame 1 replay puts the previous MAIN01 loop point 156 VBlanks
// before frame 1200. Rebuild this lead-in from the verified PC instruments.
// Sample zero in these tables is the beginning of the audible replay.
struct ShopPrelude {
  static let warmup = 114594
  static let stop = 349863
  static let starts = [
    3: -114594, 51: -75646, 99: -36696, 195: 41936,
    387: 198474, 435: 238152, 483: 277104,
  ]
  static let releases = [51: -75647, 99: -36698, 387: 198474, 435: 238152, 483: 277103]

  static func mute(_ tick: Int, _ key: Int, _ pan: Int) -> Int {
    switch (tick, key) {
    case (387, 36) where pan == 0: return 349854
    case (387, 36) where pan == 127: return 349855
    case (387, 43): return 349856
    case (387, 36): return 349858
    case (483, 36): return 349853
    case (483, 24): return 349859
    default: return stop
    }
  }

  let left, right: [Float]
  let history: SceneReverb

  init(_ notes: [SceneNote], gains: [SIMD2<Int>], timing: ShopTiming? = nil) {
    let warmup = timing?.warmup ?? Self.warmup
    let count = warmup + (timing?.stop ?? Self.stop)
    let clip = SceneSet.Clip(
      notes: notes, gains: gains, plan: .init(frames: count, start: 0, loop: nil), group: 1)
    let bus = SceneBus([clip])
    // Advance the alternating reverb channels through the silent attack delay.
    bus.effect.beginClock()
    bus.select(.init(slot: 0))
    var l = [Float](repeating: 0, count: count)
    var r = l
    bus.fill(count, &l, &r)
    left = Array(l.dropFirst(warmup))
    right = Array(r.dropFirst(warmup))
    history = bus.effect
  }
}

// One v28 state. Negative times precede the restore. Only the saved
// phase survives for earlier voices, so release them on the next chord.
struct ShopTiming {
  let starts, releases: [Int: Int]
  let warmup, stop: Int
  let firstWet: Bool
  private let mutes: [Int]

  init(_ lines: ArraySlice<Substring>) throws {
    let invalid = CocoaError(.fileReadCorruptFile)
    guard lines.count == 12 else { throw invalid }
    let rows = lines.map { $0.split(separator: " ") }
    func read(_ i: Int, _ tag: Substring, _ count: Int) throws -> [Int] {
      guard rows[i].first == tag, rows[i].count == count + 1 else { throw invalid }
      return try rows[i].dropFirst().map {
        guard let value = Int($0), (-200000...352800).contains(value) else { throw invalid }
        return value
      }
    }
    let seed = try read(0, "room", 4)
    guard seed[0] < seed[1], seed[1] < seed[2], seed[2] < 0, (0...1).contains(seed[3])
    else { throw invalid }
    warmup = -seed[0]
    firstWet = seed[3] == 1
    var on = [3: seed[0], 51: seed[1], 99: seed[2]]
    var off = [51: seed[1], 99: seed[2]]
    var last = 0
    for (i, tick) in [195, 387, 435, 483].enumerated() {
      let row = try read(i + 1, "main", 3)
      guard row[0] == tick, row[1] > last, abs(row[2] - row[1]) < 16 else { throw invalid }
      on[tick] = row[1]
      if tick != 195 { off[tick] = row[2] }
      last = row[1]
    }
    starts = on
    releases = off
    stop = try read(11, "stop", 3)[2]
    guard last < stop - 32, (475 * 735..<480 * 735).contains(stop) else { throw invalid }
    var times = [Int]()
    for (i, key) in [36, 36, 43, 36, 36, 24].enumerated() {
      let row = try read(i + 5, "mute", 3)
      guard row[0] == (i < 4 ? 387 : 483), row[1] == key, (stop - 32...stop).contains(row[2])
      else { throw invalid }
      times.append(row[2])
    }
    mutes = times
  }

  func mute(_ tick: Int, _ key: Int, _ pan: Int) -> Int {
    switch (tick, key) {
    case (387, 36): return mutes[pan == 0 ? 0 : pan == 127 ? 1 : 3]
    case (387, 43): return mutes[2]
    case (483, 36): return mutes[4]
    case (483, 24): return mutes[5]
    default: return stop
    }
  }
}
