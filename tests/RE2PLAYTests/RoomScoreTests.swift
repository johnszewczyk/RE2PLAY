import CryptoKit
import XCTest

@testable import RE2PLAY

final class RoomScoreTests: XCTestCase {
  func testRoomPCM() throws {
    let env = ProcessInfo.processInfo.environment
    guard let path = env["RE2PLAY_TEST_BGM_DIR"], let root = env["RE2PLAY_ROOM_DIR"] else {
      throw XCTSkip("Set RE2PLAY_ROOM_DIR for the single-state test")
    }
    let url = URL(fileURLWithPath: root)
    let score = try KendoAutomation(String(contentsOf: url.appendingPathComponent("room.txt")))
    XCTAssertNotNil(score.lead)
    let files = ["MAIN0B", "SUB_01", "MAIN01", "SUB_00", "MAIN00"].map {
      URL(fileURLWithPath: path).appendingPathComponent($0 + ".BGM")
    }
    let set = try SceneSet(RoomCatalog.shared.build(files: files, recordings: []), automation: score)
    let slot = set.cues[1][2].slot
    let clip = set.clips[slot]
    XCTAssertEqual(clip.notes.filter { !$0.reverb }.count, 42)
    for dry in [false, true] {
      var clips = set.clips
      if dry {
        var notes = clip.notes
        for i in notes.indices { notes[i].reverb = false }
        clips[slot] = .init(notes: notes, gains: clip.gains, plan: clip.plan, group: 3)
      }
      let mixer = SceneBus(clips)
      mixer.select(.init(slot: set.cues[1][1].slot, replay: 1, destination: slot))
      var left = [Float](repeating: 0, count: 4096)
      var right = left
      var pcm = [Int16]()
      for base in stride(from: 0, to: 5820406, by: left.count) {
        let count = min(left.count, 5820406 - base)
        mixer.fill(count, &left, &right)
        for i in 0..<count where base + i >= 352800 {
          for sample in [left[i], right[i]] {
            guard let value = Int16(exactly: sample * 32768) else { return XCTFail("Invalid PCM") }
            pcm.append(value.littleEndian)
          }
        }
      }
      let data = pcm.withUnsafeBytes { Data($0) }
      try data.write(to: url.appendingPathComponent(dry ? "dry.s16" : "wet.s16"))
      let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
      print(dry ? "Dry" : "Wet", hash)
      XCTAssertEqual(hash, dry
        ? "2a9fdd6520a9b53f86b13d93230d84f035064baa2326f6363c4bc4e2fdd80c21"
        : "eaf58f8f6fbc0040c7db8ddf67201ff4f343d7e19f56c5dd0bc6dc2a3c7bd220")
    }
  }
}
