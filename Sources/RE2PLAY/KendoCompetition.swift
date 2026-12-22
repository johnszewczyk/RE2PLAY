// Silent model of the retail voice pool. Gameplay audio never enters the mix.
// A free channel retains the send bit of its last owner until the mask write.
struct KendoCompetition {
  struct Slot {
    var until = 0
    var silentFrom = 0
    var priority = 0
    var serial = 0
    var wet = true
  }

  private var pool = [Slot](repeating: Slot(), count: 22)
  private var serial = 0

  init() {
    // Two sustained voices cross every loop. Their indices don't affect
    // first-free ordering among the remaining twenty.
    for i in [7, 14] { pool[i] = Slot(until: .max, silentFrom: .max, priority: 1) }
  }

  // 80081774 scans in physical order. At capacity approximate ENVX by
  // whether the sample has ended while the driver's busy flag is still set.
  mutating func take(_ now: Int, length: Int, priority: Int, tail: Int = 0)
    -> (slot: Int, previous: Bool)?
  {
    var choice: Int?
    var best = (Int.max, Int.max, Int.max)
    for i in pool.indices {
      let s = pool[i]
      if s.until <= now {
        choice = i
        break
      }
      if s.priority > priority { continue }
      let rank = (s.priority, now >= s.silentFrom ? 0 : 1, s.serial)
      if rank < best {
        best = rank
        choice = i
      }
    }
    guard let i = choice else { return nil }
    let previous = pool[i].wet
    serial += 1
    pool[i] = Slot(
      until: now + length, silentFrom: now + length - tail,
      priority: priority, serial: serial, wet: priority != 0)
    return (i, previous)
  }

  // Bank 3 lifetime in driver updates. A cleanup sweep can reclaim a
  // silent channel one update sooner at the 16-update boundary.
  @discardableResult
  mutating func effect(_ now: Int, key: Int) -> (slot: Int, live: Int)? {
    let life: Int
    switch key {
    case 60: life = 58
    case 61: life = 40
    case 63: life = 44
    case 64: life = 52
    case 69: life = 31
    case 70: life = 100
    case 71: life = 198
    case 72: life = 87
    case 73: life = 99
    default: return nil
    }
    let length = life + ((now + life) % 16 == 5 ? 0 : 1)
    guard let owner = take(now, length: length, priority: 0, tail: key == 60 ? 15 : 0)
    else { return nil }
    // Last update with nonzero ENVX, relative to the request.
    return (owner.slot, life - (key == 69 ? 15 : 16))
  }

  struct Part {
    let frame, length, priority, live: Int
    init(_ note: SceneNote, origin: Int) {
      frame = (note.start - origin + 367) / 735
      // ENVX is sampled before the next round of requests. Three short
      // one-shots finish before their note-off and retain the busy flag.
      let extra: Int
      switch (note.program, note.key) {
      case (8, 73): extra = 15
      case (7, 58) where note.samples.count > 60 * 735: extra = 15
      default: extra = 0
      }
      length = (note.samples.count + 734) / 735 + 1 + extra
      live = length - extra - 2
      priority = note.priority
    }
  }

  // Estimate how often the previous owner was an effect. Only aggregate
  // traffic from the first four bodies is used. No per-pass effect list.
  static func priorSends(_ notes: [SceneNote]) -> [Bool] {
    let group = notes.suffix(KendoDriver.bodyNotes)
    guard let first = group.first, group.count == KendoDriver.bodyNotes else { return [] }
    let score = group.map { Part($0, origin: first.start) }
    let keys = [
      (60, 77), (61, 52), (63, 22), (64, 12), (69, 1), (70, 5), (71, 7), (72, 2), (73, 2),
    ]
    .flatMap { Array(repeating: $0.0, count: $0.1) }
    var model = Self()
    var counts = [Int](repeating: 0, count: score.count)
    var rng: UInt64 = 0x524532
    func draw(_ bound: Int) -> Int {
      rng = rng &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
      return Int(rng >> 32) % bound
    }
    let trials = 1024
    for body in 0..<(trials + 1) {
      let origin = 720 * body
      let effects = (0..<45).map { _ in 2 * draw(360) + 1 }.sorted()
      var fx = 0
      for (j, part) in score.enumerated() {
        while fx < effects.count && effects[fx] < part.frame {
          model.effect(origin + effects[fx], key: keys[draw(keys.count)])
          fx += 1
        }
        let owner = model.take(origin + part.frame, length: part.length, priority: part.priority)
        if body > 0 && owner?.previous == false { counts[j] += 1 }
      }
      for frame in effects.dropFirst(fx) {
        model.effect(origin + frame, key: keys[draw(keys.count)])
      }
    }
    // For a chord, require a majority in every simultaneous layer.
    // For an isolated or ambiguous attack, require stronger evidence.
    return score.indices.map { j in
      let chord = score.indices.filter { score[$0].frame == score[j].frame }
      let consensus = chord.count > 1 && chord.allSatisfy { counts[$0] > trials / 2 }
      return !(consensus || counts[j] * 5 >= trials * 4)
    }
  }
}
