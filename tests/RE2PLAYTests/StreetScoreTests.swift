import CryptoKit
import XCTest

@testable import RE2PLAY

final class StreetScoreTests: XCTestCase {
  func testStreetScore() throws {
    let env = ProcessInfo.processInfo.environment
    guard let path = env["RE2PLAY_TEST_BGM_DIR"], let root = env["RE2PLAY_STREET_DIR"] else {
      throw XCTSkip("Set RE2PLAY_STREET_DIR for the two-layer replay")
    }
    let url = URL(fileURLWithPath: root)
    let text = try String(contentsOf: url.appendingPathComponent("street.txt"))
    var clock = RE2BGMSynthesizer.SceneClock()
    var headers = [Int: [Int]]()
    var events = [[Int]: [Int]]()
    let lines = text.split(separator: "\n")
    let elapsed = try XCTUnwrap(lines.first.flatMap { Int($0) })
    for line in lines.dropFirst() {
      let row = try line.split(separator: " ").map { try XCTUnwrap(Int($0)) }
      if row.count == 5 {
        headers[row[0]] = Array(row.dropFirst())
      } else if row.count == 3 {
        clock.on[row[0]] = row[1]
        clock.off[row[0]] = row[2]
      } else {
        let id = Array(row.prefix(4))
        guard row.count == 8 else { return XCTFail("Malformed event") }
        XCTAssertNil(events.updateValue(row, forKey: id))
      }
    }
    XCTAssertEqual(clock.on.count, 865)
    XCTAssertEqual(events.count, 214)
    let files = ["MAIN0B", "SUB_01"].map {
      URL(fileURLWithPath: path).appendingPathComponent($0 + ".BGM")
    }
    let rooms = RoomCatalog.shared.build(files: files, recordings: [])
    var mix = try XCTUnwrap(rooms.first { $0.id == "R100-0B01" })
    mix.apply(-1)
    let initial = mix.layers
    let data = try JSONDecoder().decode([SceneSet.Map].self, from: Data(SceneEvidence.json.utf8))
    let changes = try [0, 1].map { index in
      let label = data[0].labels[index]
      mix.apply(try XCTUnwrap(mix.presets.firstIndex { $0.label == label }))
      return try XCTUnwrap(mix.layers.first { $0.channel == 0 }).levels
    }
    var clips = [SceneSet.Clip]()
    var changed = 0
    for layer in initial {
      var notes = [SceneNote]()
      var gains = [SIMD2<Int>]()
      _ = try RE2BGMSynthesizer.renderLayer(file: layer.file(), levels: layer.levels, clock: clock) { note in
        guard note.start < 864 * 735 else { return }
        let frame = (note.start + 367) / 735
        let id = [frame, layer.channel, note.program, note.key]
        guard let row = events.removeValue(forKey: id) else { return XCTFail("Unexpected note \(id)") }
        XCTAssertEqual(note.pitch, row[4])
        var voice = note
        voice.reverb = row[7] == 1
        if voice.reverb != note.reverb { changed += 1 }
        notes.append(voice)
        var levels = layer.levels
        if layer.channel == 0 {
          guard let header = headers[frame] else { return XCTFail("Missing MAIN header") }
          if header[0] == 0 && header[2] == 0 {
            levels[0]?.volume = 0
            levels[1]?.volume = 0
          } else {
            guard let preset = changes.first(where: { preset in
              [preset[0]?.volume, preset[0]?.pan, preset[1]?.volume, preset[1]?.pan] == header
            }) else { return XCTFail("Unknown script levels \(header)") }
            levels = preset
          }
        }
        guard let master = levels[-1], let level = levels[note.program] else {
          return XCTFail("Missing program")
        }
        let gain = note.registers(master: master.volume, level: level)
        XCTAssertEqual(gain, SIMD2(row[5], row[6]), "Gain at \(id)")
        gains.append(gain)
      }
      print(layer.source, notes.count, "attacks")
      clips.append(.init(notes: notes, gains: gains,
                         plan: .init(frames: 865 * 735, start: 0, loop: nil), group: layer.channel))
    }
    XCTAssertTrue(events.isEmpty)
    XCTAssertEqual(changed, 17)
    guard clips.count == 2 else { return XCTFail("Expected both layers") }
    let mixer = SceneBus(clips)
    let delay = try Data(contentsOf: url.appendingPathComponent("delay.s16"))
    let words = delay.withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
    XCTAssertTrue(mixer.effect.seed(words, elapsed: elapsed))
    mixer.select(.init(slot: 0, overlay: 1))
    var l = [Float](repeating: 0, count: 864 * 735)
    var r = l
    mixer.fill(l.count, &l, &r)
    let raw = zip(l, r).flatMap { [$0, $1] }
    var pcm = [Int16]()
    for sample in raw {
      guard let value = Int16(exactly: sample * 32768) else { return XCTFail("Invalid PCM") }
      pcm.append(value.littleEndian)
    }
    let hash = pcm.withUnsafeBytes { SHA256.hash(data: Data($0)) }
    XCTAssertEqual(hash.map { String(format: "%02x", $0) }.joined(),
                   "5151603fe5c6c38d6b1ec083bf20a100961d997a0b5942f402065c10ab5336b3")
    try raw.withUnsafeBytes { try Data($0).write(to: url.appendingPathComponent("street.raw")) }
  }
}
