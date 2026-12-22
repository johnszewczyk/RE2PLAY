import CryptoKit
import XCTest

@testable import RE2PLAY

final class NativeDriverTests: XCTestCase {
  func rooms() throws -> [RoomMix] {
    guard let path = ProcessInfo.processInfo.environment["RE2PLAY_TEST_BGM_DIR"] else {
      throw XCTSkip("Requires the opening PC scores")
    }
    let files = ["MAIN0B", "SUB_01", "MAIN01", "SUB_00", "MAIN00"].map {
      URL(fileURLWithPath: path).appendingPathComponent($0 + ".BGM")
    }
    return RoomCatalog.shared.build(files: files, recordings: [])
  }

  func testInterruptProfile() throws {
    guard let path = ProcessInfo.processInfo.environment["RE2PLAY_PHASE_DIR"] else {
      throw XCTSkip("Optional pre-driver CPU phase study")
    }
    let root = URL(fileURLWithPath: path)
    let rooms = try rooms()
    for street in [true, false] {
      let name = street ? "street" : "shop"
      let mix = try XCTUnwrap(rooms.first { $0.id == SceneSet.rooms[street ? 0 : 1] })
      let full = try SceneDriver.prepare(mix, street: street)
      let text = try String(contentsOf: root.appendingPathComponent(name + ".txt"))
      let entries = try text.split(separator: "\n").map { try XCTUnwrap(Int($0)) }
      XCTAssertEqual(entries.count, full.entry.count)
      for (i, entry) in entries.enumerated() {
        let n = i + (street ? 3 : 480)
        XCTAssertEqual(full.entry[n], entry, "Driver entry at update \(n)")
      }
      let b = full.clock
      var report = ""
      for (kind, y) in [("on", b.on), ("off", b.off), ("bend", b.pitch)] {
        for key in y.keys.sorted() { report += "\(kind) \(key) \(y[key]!)\n" }
      }
      for key in b.sends.keys.sorted() {
        report += "send \(key) \(b.sends[key]! ? 1 : 0) \(full.owners[key]!)\n"
      }
      try report.write(to: root.appendingPathComponent(name + ".plan"), atomically: true, encoding: .utf8)
    }
  }

  func testNormalPlayback() throws {
    let set = try SceneSet(rooms())
    let shop = set.cues[1][2].slot
    XCTAssertEqual(set.clips[shop].notes.count, 534)
    XCTAssertEqual(set.clips[shop].notes.filter { !$0.reverb }.count, 42)
    let cases = [
      ("street", 0, 635040, "5151603fe5c6c38d6b1ec083bf20a100961d997a0b5942f402065c10ab5336b3"),
      ("shop", 352800, 5820406, "eaf58f8f6fbc0040c7db8ddf67201ff4f343d7e19f56c5dd0bc6dc2a3c7bd220"),
      ("dry", 352800, 5820406, "2a9fdd6520a9b53f86b13d93230d84f035064baa2326f6363c4bc4e2fdd80c21")
    ]
    let mixer = SceneBus(set.clips)
    for (name, start, stop, expected) in cases {
      let room = name == "street" ? 0 : 1
      var bus = mixer
      if name == "dry" {
        var clips = set.clips
        let clip = clips[shop]
        var notes = clip.notes
        for i in notes.indices { notes[i].reverb = false }
        clips[shop] = .init(notes: notes, gains: clip.gains, plan: clip.plan, group: 3)
        bus = SceneBus(clips)
      }
      bus.select(set.replayTarget(room, overlay: true, id: room + 1))
      var left = [Float](repeating: 0, count: 1021)
      var right = left
      var pcm = [Int16]()
      pcm.reserveCapacity((stop - start) * 2)
      for base in stride(from: 0, to: stop, by: left.count) {
        let count = min(left.count, stop - base)
        bus.fill(count, &left, &right)
        for i in 0..<count where base + i >= start {
          guard let l = Int16(exactly: left[i] * 32768), let r = Int16(exactly: right[i] * 32768)
          else { return XCTFail("Invalid PCM") }
          pcm.append(l.littleEndian)
          pcm.append(r.littleEndian)
        }
      }
      let data = pcm.withUnsafeBytes { Data($0) }
      let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
      XCTAssertEqual(hash, expected, name)
      if let path = ProcessInfo.processInfo.environment["RE2PLAY_PHASE_DIR"] {
        let file = URL(fileURLWithPath: path).appendingPathComponent("route-\(name).s16")
        try data.write(to: file)
      }
    }
  }
}
