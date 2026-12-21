import CryptoKit
import Foundation

struct RoomCatalog: Decodable {
  struct Pair: Decodable {
    let code: String
    let main, sub: Int
    let origin: String
  }
  struct Block: Codable, Hashable {
    let label: String
    let commands: [[Int]]
  }
  let pairs: [Pair]
  let blocks: [String: [Block]]
  let hashes: [String: String]
  let same: [String]
  static let shared = try! JSONDecoder().decode(
    RoomCatalog.self, from: Data(RoomEvidence.json.utf8))

  func known(_ url: URL) -> Bool {
    guard let expected = hashes[url.lastPathComponent.uppercased()],
      let data = try? Data(contentsOf: url, options: .mappedIfSafe)
    else { return false }
    return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() == expected
  }

  func build(files: [URL], recordings: [URL]) -> [RoomMix] {
    var result: [RoomMix] = []
    let folders = Dictionary(grouping: files, by: { $0.deletingLastPathComponent() })
    for folder in folders.keys.sorted(by: { $0.path < $1.path }) {
      var parsed: [String: BGMFile] = [:]
      var refs: [String: URL] = [:]
      for url in folders[folder] ?? [] {
        if Task.isCancelled { return [] }
        guard known(url) else { continue }
        parsed[url.deletingPathExtension().lastPathComponent.uppercased()] = try? BGMParser.parse(
          url: url)
      }
      guard !parsed.isEmpty else { continue }
      for url in Set(recordings) where url.deletingLastPathComponent() == folder {
        if Task.isCancelled { return [] }
        if known(url) { refs[url.deletingPathExtension().lastPathComponent.uppercased()] = url }
      }
      var covered = Set<String>()
      func add(_ pair: Pair, main: String?, sub: String?, standalone: Bool) {
        var layers: [RoomMix.Layer] = []
        var missing: [String] = []
        for source in [main, sub].compactMap({ $0 }) {
          guard let file = parsed[source] else {
            missing.append(source)
            continue
          }
          for (i, seq) in file.sequences.enumerated() where seq.noteCount > 0 {
            let channel = source == main ? 0 : i + 1
            // Only SUB_00 has a bank select in the fingerprinted collection.
            let selects = seq.events.filter { $0.kind == .controlChange && $0.a == 0 }
            var bank = source
            if !selects.isEmpty {
              guard source == "SUB_00", main == "MAIN01",
                selects.allSatisfy({ $0.tick == 0 && $0.b == 5 })
              else {
                missing.append("bank 5 for \(source)")
                continue
              }
              bank = "MAIN01"
            }
            guard let bankFile = parsed[bank], let vab = bankFile.vabs.first else {
              missing.append(bank)
              continue
            }
            var programs = [Int: Int]()
            var used = Set<Int>()
            var lost = 0
            for e in seq.events {
              if e.kind == .programChange { programs[e.channel] = e.a }
              if e.kind == .noteOn {
                let id = programs[e.channel] ?? e.channel
                if vab.tones.contains(where: {
                  $0.program == id && $0.keyLow <= e.a && e.a <= $0.keyHigh
                }) {
                  used.insert(id)
                } else {
                  lost += 1
                }
              }
            }
            let ref = channel == 0 ? source : SUBEvidence.recordings["\(source)_\(i)"]
            let names = refs.keys.filter { key in
              guard let ref else { return false }
              return key == ref || key.hasPrefix(ref + "_")
            }.sorted()
            let enabled =
              standalone
              || (channel == 0 ? pair.main & 0xc0 == 0 : pair.sub & (1 << (channel + 5)) == 0)
            layers.append(
              .init(
                source: source, url: file.url, bank: bank, bankURL: bankFile.url,
                channel: channel, index: i, active: enabled, references: names,
                missing: lost, notes: seq.noteCount, duration: seq.durationSeconds,
                strips: ([-1] + used.sorted()).map { id in
                  .init(
                    id: id, volume: id < 0 ? vab.masterVolume : vab.programs[id].volume,
                    pan: id < 0 ? vab.masterPan : vab.programs[id].pan)
                }))
            covered.insert(source)
          }
        }
        guard !layers.isEmpty else { return }
        let available = Set(layers.flatMap(\.references))
        let presets = (blocks[pair.code] ?? []).filter { block in
          block.commands.contains { cmd in
            layers.contains { $0.channel == cmd[0] || ($0.channel > 0 && cmd[0] > 0 && cmd[3] > 0) }
          }
        }
        let label = standalone ? "Unassigned" : "Room " + pair.code
        let ident =
          standalone
          ? "Free-" + layers[0].source
          : String(format: "R%@-%02X%02X", pair.code, pair.main, pair.sub)
        let detail =
          layers.map(\.source).filter { !same.contains($0) }.isEmpty ? "" : " • PC variant"
        let warning = missing.isEmpty ? "" : " • Missing " + missing.joined(separator: ", ")
        var mix = RoomMix(
          id: ident, title: label + " · " + [main, sub].compactMap { $0 }.joined(separator: " + "),
          origin: pair.origin + detail + warning, initial: layers, presets: presets,
          recordings: refs.filter { available.contains($0.key) }, layers: layers)
        mix.chooseDefault()
        result.append(mix)
      }
      for pair in pairs {
        if Task.isCancelled { return [] }
        let main = pair.main == 255 ? nil : String(format: "MAIN%02X", pair.main & 63)
        let sub = pair.sub == 255 ? nil : String(format: "SUB_%02X", pair.sub & 63)
        guard [main, sub].compactMap({ $0 }).allSatisfy({ parsed[$0] != nil }) else { continue }
        add(pair, main: main, sub: sub, standalone: false)
      }
      for source in parsed.keys.sorted() where !covered.contains(source) {
        let main = source.hasPrefix("MAIN")
        add(
          .init(code: "", main: 255, sub: 255, origin: "Standalone • no complete room pairing"),
          main: main ? source : nil, sub: main ? nil : source, standalone: true)
      }
    }
    return result
  }
}

struct RoomMix: Hashable {
  struct Strip: Hashable, Codable {
    let id: Int
    var volume, pan: Int
  }
  struct Layer: Hashable {
    let source: String
    let url: URL
    let bank: String
    let bankURL: URL
    let channel, index: Int
    var active: Bool
    let references: [String]
    let missing, notes: Int
    let duration: Double
    var strips: [Strip]
    var audible: Bool {
      active && strips[0].volume > 0 && strips.dropFirst().contains { $0.volume > 0 }
    }
    var levels: [Int: RE2BGMSynthesizer.Level] {
      Dictionary(
        uniqueKeysWithValues: strips.map { ($0.id, .init(volume: $0.volume, pan: $0.pan)) })
    }
    func file() throws -> BGMFile {
      let original = try BGMParser.parse(url: url)
      guard original.sequences.indices.contains(index) else { throw BGMParseError.missingSequence }
      let donor = bankURL == url ? original : try BGMParser.parse(url: bankURL)
      return BGMFile(
        url: bankURL, sequences: [original.sequences[index]], vabs: donor.vabs, index: donor.index)
    }
  }
  let id, title, origin: String
  let initial: [Layer]
  let presets: [RoomCatalog.Block]
  let recordings: [String: URL]
  var layers: [Layer]
  var selected = -1
  var reference = ""
  var edited = false
  var stateKey: String {
    layers.filter(\.audible).map { layer in
      "\(layer.source).\(layer.index+1)@"
        + layer.strips.map { "\($0.volume)/\($0.pan)" }.joined(separator: ",")
    }.joined(separator: "+")
  }
  var audible: Bool { layers.contains(where: \.audible) }
  var focus: Layer { layers.first(where: \.audible) ?? layers[0] }
  var summary: String {
    let label = selected == -2 ? "Open programs" : selected < 0 ? "Entry" : presets[selected].label
    return origin + " • " + label + (edited ? " • Edited" : "")
  }

  mutating func chooseDefault() {
    apply(-1)
    if audible { return }
    for i in presets.indices {
      apply(i)
      if audible { return }
    }
    apply(-2)
  }

  // Each contiguous control block starts again from the table and VAB defaults.
  mutating func apply(_ index: Int) {
    guard index == -2 || index == -1 || presets.indices.contains(index) else { return }
    selected = index
    edited = false
    layers = initial
    if index == -2 {
      for i in layers.indices {
        layers[i].active = true
        for j in layers[i].strips.indices where layers[i].strips[j].volume == 0 {
          layers[i].strips[j].volume = 100
        }
      }
    } else if index >= 0 {
      for c in presets[index].commands {
        for i in layers.indices {
          let channel = layers[i].channel
          if channel == c[0], c[1] != 0 { layers[i].active = c[1] == 1 || c[1] == 3 }
          // SUB 1 and SUB 2 point at the same header. CC0 can switch
          // the note bank without redirecting script header writes.
          guard layers[i].bank.hasPrefix("MAIN") == (c[0] == 0),
            let j = layers[i].strips.firstIndex(where: { $0.id == c[2] - 1 })
          else { continue }
          if c[3] > 0 { layers[i].strips[j].volume = c[3] - 1 }
          if c[4] > 0 { layers[i].strips[j].pan = c[4] - 1 }
        }
      }
    }
    reference = focus.references.first ?? recordings.keys.sorted().first ?? ""
  }

  mutating func edit(channel: Int, strip: Int, volume: Int, pan: Int) {
    guard (0...127).contains(volume), (0...127).contains(pan),
      let layer = layers.first(where: { $0.channel == channel }),
      layer.strips.contains(where: { $0.id == strip })
    else { return }
    for i in layers.indices where layers[i].bank == layer.bank {
      if let j = layers[i].strips.firstIndex(where: { $0.id == strip }) {
        layers[i].strips[j] = Strip(id: strip, volume: volume, pan: pan)
      }
    }
    edited = true
  }
}

extension RoomMix {
  func render(reverb: Bool, loopCount: Int) throws -> (samples: [Int16], loop: Range<Int>?) {
    let enabled = layers.filter(\.audible)
    guard !enabled.isEmpty else {
      throw NSError(
        domain: "RoomMixer", code: 1,
        userInfo: [
          NSLocalizedDescriptionKey:
            "Silent snapshot. Enable a layer and raise its bank and program levels."
        ])
    }
    let rate = 44100
    var combined = RE2BGMSynthesizer.Stereo(left: [], right: [])
    var region: Range<Int>?
    for layer in enabled.sorted(by: { $0.duration > $1.duration }) {
      try Task.checkCancellation()
      let source = try layer.file()
      let audio = try RE2BGMSynthesizer.renderLayer(
        file: source, loopCount: loopCount, levels: layer.levels)
      let seq = source.primarySequence
      let loop = RE2LoopPlan.markedRange(
        start: seq?.loopStartSeconds, end: seq?.loopEndSeconds,
        rate: rate, frames: audio.left.count)
      if combined.left.isEmpty {
        combined = audio
        region = loop
        continue
      }
      let frames = combined.left.count
      let plan = RE2LoopPlan(frames: audio.left.count, start: 0, loop: loop)
      for i in 0..<frames {
        if i & 16383 == 0 { try Task.checkCancellation() }
        let j = plan.frame(after: i)
        if j >= audio.left.count { break }
        combined.left[i] += audio.left[j]
        combined.right[i] += audio.right[j]
      }
      if region != loop { region = nil }
    }
    let pcm = try RE2BGMSynthesizer.finish(combined, reverb: reverb, normalize: false)
    return (pcm.samples, region)
  }
}
