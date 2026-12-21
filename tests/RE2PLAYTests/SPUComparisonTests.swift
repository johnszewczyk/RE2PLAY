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
    let set = try SceneSet(RoomCatalog.shared.build(files: files, recordings: []))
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
}
