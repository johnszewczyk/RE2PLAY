import Foundation

// Optional offline ten-body replay. Times use the SUB_00 command as zero.
// Each row stores the score frame, key and sample of a driver write.
struct KendoAutomation {
  private(set) var attacks = [Int: Int]()
  private(set) var releases = [Int: Int]()
  private(set) var pitch = [Int: Int]()
  private(set) var dry = Set<Int>()
  private var starts = Set<Int>()
  let loop: Range<Int>

  static func local() throws -> Self? {
    guard let path = ProcessInfo.processInfo.environment["RE2PLAY_KENDO_AUTOMATION"] else { return nil }
    return try Self(String(contentsOfFile: path, encoding: .utf8))
  }

  init(_ text: String) throws {
    let invalid = CocoaError(.fileReadCorruptFile)
    for line in text.split(separator: "\n") {
      let row = line.split(separator: " ")
      guard row.count == 4, let frame = Int(row[1]), (3125..<7445).contains(frame),
        let key = Int(row[2]), (0..<100).contains(key), let sample = Int(row[3]),
        (frame * 735 - 1024...frame * 735).contains(sample)
      else { throw invalid }
      let id = frame * 100 + key
      switch row[0] {
      case "dry", "wet":
        guard starts.insert(id).inserted, attacks[frame] == nil || attacks[frame] == sample
        else { throw invalid }
        attacks[frame] = sample
        if row[0] == "dry" { dry.insert(id) }
      case "off":
        guard key == 0, releases.updateValue(sample, forKey: frame) == nil else { throw invalid }
      case "bend":
        guard [63, 64, 66, 76].contains(key),
          pitch.updateValue(sample - frame * 735, forKey: id) == nil else { throw invalid }
      default: throw invalid
      }
    }
    // Beyond the experiment repeat the final body, retaining the SPU history.
    let frame = 7200 - 475
    guard starts.count == 294, attacks.count == 168, releases.count == 4320,
      pitch.count == 1467, let delta = pitch[frame * 100 + 76]
    else { throw invalid }
    let start = frame * 735 + delta
    loop = start..<(start + KendoDriver.bodyCycles / 768)
  }

  func validate(_ notes: [SceneNote]) throws {
    // Check the replay against the actual PC tone expansion. Missing or
    // misplaced attacks must never silently fall back to the nominal grid.
    let first = KendoDriver.firstNote + KendoDriver.bodyNotes
    let invalid = CocoaError(.fileReadCorruptFile)
    guard notes.count == first + starts.count else { throw invalid }
    var expected = Set<Int>()
    for (i, note) in notes.dropFirst(first).enumerated() {
      let prototype = notes[KendoDriver.firstNote + i % KendoDriver.bodyNotes]
      let frame = (prototype.start + 367) / 735 + 720 * (1 + i / KendoDriver.bodyNotes)
      guard note.key == prototype.key, note.program == prototype.program,
        note.start == attacks[frame] else { throw invalid }
      expected.insert(frame * 100 + note.key)
    }
    guard expected == starts else { throw invalid }
  }
}
