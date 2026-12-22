import XCTest

@testable import RE2PLAY

final class SPUCatalogTests: XCTestCase {
  // Render once per distinct score and resolved bank. Do not retain
  // entire arrangements or infer waveform accuracy from note coverage.
  func testCatalog() throws {
    let env = ProcessInfo.processInfo.environment
    guard let path = env["RE2PLAY_TEST_BGM_DIR"], let out = env["RE2PLAY_SPU_REPORT"] else {
      throw XCTSkip("Set RE2PLAY_SPU_REPORT to audit the PC collection")
    }
    let library = RE2AudioLibrary.scan(at: URL(fileURLWithPath: path))
    let mixes = RoomMix.rows(files: library.sequences, recordings: library.sapURLs)
    var seen = Set<String>()
    var report = "source,index,bank,notes,missing,expectedVoices,renderedVoices,nonzeroVoices,bends\n"
    for layer in mixes.flatMap({ $0.room?.layers ?? [] }) {
      let id = "\(layer.source),\(layer.index),\(layer.bank)"
      guard seen.insert(id).inserted else { continue }
      let file = try layer.file()
      let seq = try XCTUnwrap(file.primarySequence)
      let tones = try XCTUnwrap(file.vabs.first).tones
      var programs = [Int: Int]()
      var expected = 0, missing = 0, bends = 0, count = 0, audible = 0
      for e in seq.events {
        switch e.kind {
        case .programChange: programs[e.channel] = e.a
        case .pitchBend: bends += 1
        case .noteOn:
          let program = programs[e.channel] ?? e.channel
          let matches = tones.filter { $0.program == program && $0.keyLow <= e.a && e.a <= $0.keyHigh }
          expected += matches.count
          if matches.isEmpty { missing += 1 }
        default: break
        }
      }
      XCTAssertEqual(missing, layer.missing, id)
      _ = try RE2BGMSynthesizer.renderLayer(file: file, levels: layer.levels) { voice in
        count += 1
        if voice.samples.contains(where: { $0 != 0 }) { audible += 1 }
      }
      XCTAssertEqual(count, expected, id)
      XCTAssertEqual(audible, count, id)
      report += "\(id),\(seq.noteCount),\(missing),\(expected),\(count),\(audible),\(bends)\n"
    }
    try report.write(toFile: out, atomically: true, encoding: .utf8)
    XCTAssertEqual(seen.count, 137)
  }
}
