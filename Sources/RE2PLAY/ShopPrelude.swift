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

  init(_ notes: [SceneNote], gains: [SIMD2<Int>]) {
    let count = Self.warmup + Self.stop
    let clip = SceneSet.Clip(
      notes: notes, gains: gains, plan: .init(frames: count, start: 0, loop: nil), group: 1)
    let bus = SceneBus([clip])
    // Advance the alternating reverb channels through the silent attack delay.
    bus.effect.beginClock()
    bus.select(.init(slot: 0))
    var l = [Float](repeating: 0, count: count)
    var r = l
    bus.fill(count, &l, &r)
    left = Array(l.dropFirst(Self.warmup))
    right = Array(r.dropFirst(Self.warmup))
    history = bus.effect
  }
}
