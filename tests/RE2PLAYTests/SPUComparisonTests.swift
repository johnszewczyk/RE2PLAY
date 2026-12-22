import XCTest

@testable import RE2PLAY

final class SPUComparisonTests: XCTestCase {
  func testCaptureRender() throws {
    let env = ProcessInfo.processInfo.environment
    guard let path = env["RE2PLAY_TEST_BGM_DIR"], let out = env["RE2PLAY_COMPARE_DIR"] else {
      throw XCTSkip("Set RE2PLAY_COMPARE_DIR for local SPU comparisons")
    }
    let dir = URL(fileURLWithPath: out)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let files = ["MAIN0B", "SUB_01", "MAIN01", "SUB_00", "MAIN00"].map {
      URL(fileURLWithPath: path).appendingPathComponent($0 + ".BGM")
    }
    let rooms = RoomCatalog.shared.build(files: files, recordings: [])
    let set = try SceneSet(rooms, timing: .legacy)
    for (r, route, frames) in [(0, "city", 860), (1, "kendo", 1050)] {
      let bus = SceneBus(set.clips)
      let slot = set.cues[r][2].slot
      if r == 0 {
        bus.select(
          .init(
            slot: set.cues[0][0].slot, overlay: set.intro, replay: 1,
            destination: set.cues[0][1].slot))
      } else {
        bus.select(.init(slot: slot))
      }
      func dump(_ bus: SceneBus, _ name: String, count: Int? = nil) throws {
        var samples = [Float]()
        var l = [Float](repeating: 0, count: 735)
        var rch = l
        for _ in 0..<(count ?? frames) {
          bus.fill(735, &l, &rch)
          for i in l.indices {
            samples.append(l[i])
            samples.append(rch[i])
          }
        }
        try samples.withUnsafeBytes {
          try Data($0).write(to: dir.appendingPathComponent(name + ".raw"))
        }
      }
      try dump(bus, route)
      if r == 1 {
        var estimates = [KendoDriver.Attack]()
        var dispatched = [KendoScheduler.Event]()
        if let folder = env["RE2PLAY_CPU_DIR"] ?? env["RE2PLAY_ACTOR_DIR"] {
          let root = URL(fileURLWithPath: folder)
          let notes = set.clips[slot].notes
          let cpu = env["RE2PLAY_CPU_DIR"] != nil
          let mode = cpu ? "cpu" : "irq"
          let file = cpu ? "cpu-clock.txt" : "irq.txt"
          let timed = cpu || FileManager.default.fileExists(atPath: root.appendingPathComponent(file).path)
          let dispatch = timed ? try pairs(root, file) : []
          if timed && dispatch.isEmpty { return XCTFail("Empty dispatch series") }
          let (events, automation) = try KendoScheduler.predict(
            notes: notes, effects: pairs(root, "actors-fx.txt"), motors: pairs(root, "motors.txt"),
            dispatch: dispatch, firstUpdate: cpu ? 982 : 480)
          if cpu {
            let timing = try KendoAutomation(automation)
            try automation.write(to: dir.appendingPathComponent("automation.txt"), atomically: true, encoding: .utf8)
            let extended = try SceneSet(rooms, automation: timing)
            let clip = extended.clips[slot]
            XCTAssertEqual(clip.notes.count, 534)
            for dry in [false, true] {
              var clips = extended.clips
              if dry {
                var notes = clip.notes
                for i in notes.indices { notes[i].reverb = false }
                clips[slot] = .init(notes: notes, gains: clip.gains, plan: clip.plan, group: 3)
              }
              let mixer = SceneBus(clips)
              mixer.select(.init(slot: set.cues[1][1].slot, replay: 1, destination: slot))
              try dump(mixer, dry ? "timed-dry" : "timed", count: 7930)
            }
          }
          for name in timed ? ["actors", mode] : ["actors"] {
            let attacks = try actorReplay(events, notes: notes, output: dir, name: name)
            if name == "actors" { estimates = attacks } else { dispatched = events }
            let predicted = SceneBus(set.clips, observed: attacks)
            predicted.select(.init(slot: set.cues[1][1].slot, replay: 1, destination: slot))
            try dump(predicted, name, count: 7930)
          }
        }
        if let folder = env["RE2PLAY_DRIVER_DIR"] {
          let root = URL(fileURLWithPath: folder)
          let template = try String(contentsOf: root.appendingPathComponent("template.txt"))
          let old = template.split(separator: "(").map { $0.split(separator: ",") }
          XCTAssertEqual(KendoDriver.template, old.compactMap { Int($0[0]) })
          let prior = set.clips[slot].priorSends
          let baseline = old.map { $0[1] != " 0)" }
          let previous = (0..<294).map { KendoDriver.predict($0, priorSends: baseline) }
          let text = try String(contentsOf: root.appendingPathComponent("attacks.txt"))
          let lines = text.split(separator: "\n")
          XCTAssertEqual(lines.count, 294)
          let observed = try KendoDriver.read(text, notes: set.clips[slot].notes)
          if FileManager.default.fileExists(atPath: root.appendingPathComponent("effects.txt").path)
          {
            if !dispatched.isEmpty {
              XCTAssertEqual(dispatched.map(\.owner), try pairs(root, "slots.txt").map { $0.0 })
            }
            try verifyCompetition(root, notes: set.clips[slot].notes, lines: lines)
          }
          if !estimates.isEmpty {
            let matched = zip(estimates, observed)
            XCTAssertEqual(matched.filter { $0.sample == $1.sample }.count, 290)
            XCTAssertEqual(matched.filter { !$0.wet && !$1.wet }.count, 23)
            XCTAssertEqual(matched.filter { !$0.wet && $1.wet }.count, 1)
          }
          var exact = 0
          var hits = 0
          var falseDry = 0
          for (i, line) in lines.enumerated() {
            let a = try line.split(separator: " ").map { try XCTUnwrap(Int($0)) }
            guard a.count == 7 else { return XCTFail("Invalid driver event") }
            let note = set.clips[slot].notes[KendoDriver.firstNote + i % KendoDriver.bodyNotes]
            XCTAssertEqual([note.program, note.key], Array(a[5...]))
            if !dispatched.isEmpty {
              XCTAssertEqual(dispatched[i].dispatched, a[0], "Cycle at attack \(i)")
              XCTAssertEqual(dispatched[i].previous, a[2] != 0)
              XCTAssertEqual(a[3], 1)
            }
            let event = observed[i]
            XCTAssertEqual(event.wet, a[4] != 0, "SPU latch at attack \(i)")
            let prediction = KendoDriver.predict(i, priorSends: prior)
            if prediction.sample == event.sample { exact += 1 }
            if !prediction.wet {
              if event.wet { falseDry += 1 } else { hits += 1 }
            }
          }
          XCTAssertEqual(exact, 256)
          XCTAssertEqual([hits, falseDry], [6, 1])
          for (name, bus) in [
            ("previous", SceneBus(set.clips, observed: previous)),
            ("fixed", SceneBus(set.clips, extrapolate: false)),
            ("dynamic", SceneBus(set.clips)),
            ("observed", SceneBus(set.clips, observed: observed)),
          ] {
            bus.select(.init(slot: set.cues[1][1].slot, replay: 1, destination: slot))
            try dump(bus, name, count: 7930)
          }
        }
        if env["RE2PLAY_LONG_REPLAY"] == "1" {
          let shop = SceneBus(set.clips)
          shop.select(.init(slot: set.cues[1][1].slot, replay: 1, destination: slot))
          try dump(shop, "shop", count: 3850)
        }
        let clip = set.clips[slot]
        var notes = clip.notes
        for i in notes.indices { notes[i].reverb = false }
        let dry = SceneBus([.init(notes: notes, gains: clip.gains, plan: clip.plan, group: 3)])
        dry.select(.init(slot: 0))
        try dump(dry, "dry")
      }
      for (label, clip) in [(route, set.clips[slot]), ("overlay", set.clips[set.intro])] {
        if label == "overlay" && r == 1 { continue }
        var rows = ""
        for (index, n) in clip.notes.enumerated() {
          rows += "\((n.start + 367) / 735) \(n.program) \(n.key) \(n.pitch) \(n.samples.count)\n"
          if [37, 36, 60, 62, 64, 77].contains(n.key) {
            try n.samples.withUnsafeBytes {
              try Data($0).write(to: dir.appendingPathComponent("\(label)-\(index).raw"))
            }
          }
        }
        try rows.write(
          to: dir.appendingPathComponent(label + ".txt"), atomically: true, encoding: .utf8)
      }
    }
  }

  private func pairs(_ root: URL, _ name: String) throws -> [(Int, Int)] {
    try String(contentsOf: root.appendingPathComponent(name)).split(separator: "\n").map {
      let a = $0.split(separator: " ")
      guard a.count == 2 else { throw CocoaError(.fileReadCorruptFile) }
      return (try XCTUnwrap(Int(a[0])), try XCTUnwrap(Int(a[1])))
    }
  }
  private func simulate(
    _ fx: [(Int, Int)], notes: [SceneNote], bodies: Int = 10, intro: Bool = true
  ) throws -> [(slot: Int, previous: Bool)] {
    var pool = KendoCompetition()
    if intro {
      // Two releasing notes and two effects from the end of the intro.
      for _ in 0..<2 { _ = pool.take(697, length: 43, priority: 2) }
      pool.effect(702, key: 61)
      pool.effect(710, key: 63)
    }
    var cursor = 0
    var owners = [(slot: Int, previous: Bool)]()
    let origin = notes[KendoDriver.firstNote].start
    for body in 1...bodies {
      for note in notes.suffix(KendoDriver.bodyNotes) {
        let part = KendoCompetition.Part(note, origin: origin)
        let frame = body * 720 + part.frame
        while cursor < fx.count && fx[cursor].0 < frame {
          pool.effect(fx[cursor].0, key: fx[cursor].1)
          cursor += 1
        }
        let owner = try XCTUnwrap(pool.take(frame, length: part.length, priority: part.priority))
        if body >= 5 { owners.append(owner) }
      }
    }
    return owners
  }

  // Export an optional predicted replay without opening the comparison log.
  private func actorReplay(
    _ events: [KendoScheduler.Event], notes: [SceneNote], output: URL, name: String
  ) throws -> [KendoDriver.Attack] {
    var text = ""
    for (i, event) in events.enumerated() {
      let cycle = name == "actors" ? event.estimated : try XCTUnwrap(event.dispatched)
      let note = notes[KendoDriver.firstNote + i % KendoDriver.bodyNotes]
      // Column five is reserved for a snapshot result. None was used.
      text += "\(cycle) \(cycle + 130) \(event.previous ? 1 : 0) 1 -1 \(note.program) \(note.key)\n"
    }
    let attacks = try KendoDriver.read(text, notes: notes)
    let file = name == "actors" ? "predicted.txt" : name + "-predicted.txt"
    try text.write(to: output.appendingPathComponent(file), atomically: true, encoding: .utf8)
    return attacks
  }

  // Isolate slot prediction from clock prediction. Feed only effect time/key
  // and the PC score to the allocator. Read the slot answers afterwards.
  private func verifyCompetition(_ root: URL, notes: [SceneNote], lines: [Substring]) throws {
    let fx = try pairs(root, "effects.txt")
    XCTAssertEqual(fx.count, 441)
    let owners = try simulate(fx, notes: notes)
    let slots = try pairs(root, "slots.txt")
    guard owners.count == slots.count, owners.count == lines.count else {
      return XCTFail("Incomplete allocation capture")
    }
    var exact = 0
    var prior = 0
    var dry = 0
    var hits = 0
    var falseDry = 0
    for (i, owner) in owners.enumerated() {
      if owner.slot == slots[i].0 { exact += 1 }
      if owner.previous == (slots[i].1 == 1) { prior += 1 }
      let a = lines[i].split(separator: " ").compactMap { Int($0) }
      guard a.count == 7 else { return XCTFail("Invalid event") }
      let clock = KendoDriver.Attack(
        keyOn: a[0], maskWrite: a[1],
        previous: owner.previous, requested: true)
      XCTAssertEqual(clock.wet, a[4] != 0)
      if !clock.wet { dry += 1 }
      let time = KendoDriver.predict(i, previous: owner.previous)
      if !time.wet {
        if clock.wet { falseDry += 1 } else { hits += 1 }
      }
    }
    XCTAssertEqual([exact, prior, dry, hits, falseDry], [294, 294, 26, 12, 6])

    guard FileManager.default.fileExists(atPath: root.appendingPathComponent("queue-fx.txt").path)
    else { return }
    // Exact slot, previous send, sample, predicted hits/errors, measured-clock hits/errors.
    var scenarios = [
      ("motion", [128, 232, 274, 12, 10, 17, 4]),
      ("draws", [261, 275, 278, 19, 5, 24, 1]),
      ("queue", [294, 294, 277, 20, 4, 26, 0]),
      ("scan", [294, 294, 278, 22, 3, 26, 0]),
      ("entry", [294, 294, 281, 25, 0, 26, 0]),
    ]
    if FileManager.default.fileExists(atPath: root.appendingPathComponent("actors-fx.txt").path) {
      scenarios.append(("actors", [294, 294, 278, 23, 2, 26, 0]))
    }
    for (name, target) in scenarios {
      let predicted = try simulate(pairs(root, name + "-fx.txt"), notes: notes, intro: name != "actors")
      let timing = try pairs(root, name + "-clock.txt")
      guard timing.map({ $0.0 }) == Array(0..<294), predicted.count == 294 else {
        return XCTFail("Invalid timing series for \(name)")
      }
      var stats = [Int](repeating: 0, count: 7)
      for (i, cycle) in timing {
        let owner = predicted[i]
        let a = lines[i].split(separator: " ").compactMap { Int($0) }
        func attack(_ c: Int) -> KendoDriver.Attack {
          .init(keyOn: c, maskWrite: c + 130, previous: owner.previous, requested: true)
        }
        let expected = attack(a[0])
        let estimate = attack(cycle)
        if owner.slot == slots[i].0 { stats[0] += 1 }
        if owner.previous == owners[i].previous { stats[1] += 1 }
        if estimate.sample == expected.sample { stats[2] += 1 }
        if !estimate.wet { stats[a[4] == 0 ? 3 : 4] += 1 }
        if !expected.wet { stats[a[4] == 0 ? 5 : 6] += 1 }
      }
      XCTAssertEqual(stats, target, name)
    }
    let trials = 1024
    let simulated = try simulate(pairs(root, "forecast-fx.txt"), notes: notes, bodies: trials + 4)
    let clocks = try pairs(root, "forecast-clock.txt").map { $0.1 }
    guard simulated.count == trials * 49, clocks.count == simulated.count else {
      return XCTFail("Incomplete zombie forecast")
    }
    let counts = (0..<49).map { index in
      stride(from: index, to: simulated.count, by: 49).filter { !simulated[$0].previous }.count
    }
    let sends = counts.indices.map { j in
      let chord = counts.indices.filter { KendoDriver.template[$0] == KendoDriver.template[j] }
      let consensus = chord.count > 1 && chord.allSatisfy { counts[$0] > trials / 2 }
      return !(consensus || counts[j] * 5 >= trials * 4)
    }
    var heuristic = [0, 0]
    var exactSamples = 0
    var found = 0
    var extra = 0
    for (i, line) in lines.enumerated() {
      let a = line.split(separator: " ").compactMap { Int($0) }
      var samples = [Int]()
      var votes = 0
      for j in stride(from: i % 49, to: simulated.count, by: 49) {
        let cycle = clocks[j] + (4 + i / 49) * KendoDriver.bodyCycles
        let attack = KendoDriver.Attack(
          keyOn: cycle, maskWrite: cycle + 130, previous: simulated[j].previous, requested: true)
        samples.append(attack.sample)
        if !attack.wet { votes += 1 }
      }
      let expected = KendoDriver.Attack(
        keyOn: a[0], maskWrite: a[1], previous: true, requested: true)
      if samples.sorted()[trials / 2] == expected.sample { exactSamples += 1 }
      if !KendoDriver.predict(i, priorSends: sends).wet {
        heuristic[a[4] == 0 ? 0 : 1] += 1
      }
      if votes > trials / 2 {
        if a[4] == 0 { found += 1 } else { extra += 1 }
      }
    }
    XCTAssertEqual([exactSamples, found, extra], [264, 2, 1])
    XCTAssertEqual(heuristic, [6, 1])

  }
}
