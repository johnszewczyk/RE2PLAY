import Foundation

// Optional offline ten-body replay. Times use the SUB_00 command as zero.
// Each row stores the score frame, key and sample of a driver write.
struct KendoAutomation {
  private(set) var attacks = [Int: Int]()
  private(set) var releases = [Int: Int]()
  private(set) var pitch = [Int: Int]()
  private(set) var dry = Set<Int>()
  private var starts = Set<Int>()
  let lead: ShopTiming?
  let loop: Range<Int>

  static func local() throws -> Self? {
    guard let path = ProcessInfo.processInfo.environment["RE2PLAY_KENDO_AUTOMATION"] else { return nil }
    return try Self(String(contentsOfFile: path, encoding: .utf8))
  }

  init(_ text: String) throws {
    let invalid = CocoaError(.fileReadCorruptFile)
    let lines = text.split(separator: "\n")
    let full = lines.first?.hasPrefix("room ") == true
    lead = full ? try ShopTiming(lines.prefix(12)) : nil
    for line in lines.dropFirst(full ? 12 : 0) {
      let row = line.split(separator: " ")
      guard row.count == 4, let frame = Int(row[1]), ((full ? 5 : 3125)..<7445).contains(frame),
        let key = Int(row[2]), (0..<(full ? 2048 : 100)).contains(key), let sample = Int(row[3]),
        (frame * 735 - 1024...frame * 735).contains(sample)
      else { throw invalid }
      let id = frame * (full ? 2048 : 100) + key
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
          pitch.updateValue(sample - frame * 735, forKey: frame * 100 + key) == nil else { throw invalid }
      default: throw invalid
      }
    }
    // Beyond the experiment repeat the final body, retaining the SPU history.
    let frame = 7200 - 475
    guard starts.count == (full ? 534 : 294), attacks.count == (full ? 301 : 168),
      releases.count == (full ? 7440 : 4320), pitch.count == (full ? 2471 : 1467), let delta = pitch[frame * 100 + 76]
    else { throw invalid }
    let start = frame * 735 + delta
    loop = start..<(start + KendoDriver.bodyCycles / 768)
  }

  func isDry(_ frame: Int, _ program: Int, _ key: Int) throws -> Bool {
    guard lead != nil else { return dry.contains(frame * 100 + key) }
    let id = frame * 2048 + program * 128 + key
    guard starts.contains(id) else { throw CocoaError(.fileReadCorruptFile) }
    return dry.contains(id)
  }

  func validate(_ notes: [SceneNote]) throws {
    // Check the replay against the actual PC tone expansion. Missing or
    // misplaced attacks must never silently fall back to the nominal grid.
    let first = KendoDriver.firstNote + KendoDriver.bodyNotes
    let invalid = CocoaError(.fileReadCorruptFile)
    if lead != nil {
      guard notes.count == starts.count else { throw invalid }
      return
    }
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
