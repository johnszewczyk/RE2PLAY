import Foundation

extension RoomMix {
  static func rows(files: [SequenceInfo], recordings: [String: URL]) -> [SequenceInfo] {
    let catalog = RoomCatalog.shared.build(
      files: files.map(\.url), recordings: Array(recordings.values))
    var names = Set<String>()
    return catalog.compactMap { mix in
      guard names.insert(mix.id).inserted,
        var item = files.first(where: { $0.url == mix.layers[0].url })
      else { return nil }
      item.room = mix
      return item
    }
  }

  // Compare all used program levels in bank order, including MAIN01's
  // additional programs addressed only by the SUB handle.
  var observationKey: String? {
    guard ["R100-0B01", "R101-41C0", "R102-00FF"].contains(id) else { return nil }
    var values: [Int: Strip] = [:]
    for layer in layers where layer.bank.hasPrefix("MAIN") {
      for strip in layer.strips { values[strip.id] = strip }
    }
    return id + "|"
      + values.values.sorted { $0.id < $1.id }.map {
        "\($0.volume)/\($0.pan)"
      }.joined(separator: ",")
  }

  var web: [String: Any] {
    let channels: [[String: Any]] = layers.map { layer in
      [
        "source": layer.source, "bank": layer.bank, "channel": layer.channel,
        "active": layer.active, "missing": layer.missing, "notes": layer.notes,
        "strips": layer.strips.map { ["id": $0.id, "volume": $0.volume, "pan": $0.pan] },
      ]
    }
    let options: [[String: Any]] = presets.enumerated().map { index, block in
      var snapshot = self
      snapshot.apply(index)
      return [
        "label": block.label, "commands": block.commands,
        "ram": RoomObservations.counts[snapshot.observationKey ?? ""] ?? 0,
      ]
    }
    return [
      "name": id, "ram": RoomObservations.counts[observationKey ?? ""] ?? 0, "selected": selected,
      "summary": summary, "audible": audible,
      "reference": reference, "references": recordings.keys.sorted(),
      "layers": channels, "presets": options, "focus": focus.source + " S\(focus.index + 1)",
    ]
  }

  var exportDescription: String {
    let values = layers.filter(\.active).map { layer in
      let settings = layer.strips.map { "\($0.id)=\($0.volume)/\($0.pan)" }.joined(separator: " ")
      return "\(layer.source) S\(layer.index+1) via \(layer.bank) " + settings
    }
    return summary + " • " + values.joined(separator: " + ")
  }

  mutating func change(_ payload: [String: Any]) -> Bool {
    if let index = payload["preset"] as? Int {
      guard (-2..<presets.count).contains(index) else { return false }
      apply(index)
      if let sap = payload["reference"] as? String, recordings[sap] != nil { reference = sap }
    } else if let ref = payload["reference"] as? String, recordings[ref] != nil {
      reference = ref
    } else if let channel = payload["channel"] as? Int,
      let i = layers.firstIndex(where: { $0.channel == channel })
    {
      if let only = payload["only"] as? Int, only >= 0,
        layers[i].strips.contains(where: { $0.id == only })
      {
        let source = layers[i]
        var preset = self
        preset.apply(selected)
        for j in layers.indices { layers[j].active = j == i }
        for strip in source.strips {
          let restored = preset.layers[i].strips.first { $0.id == strip.id }?.volume ?? 0
          let level = strip.volume > 0 ? strip.volume : restored > 0 ? restored : 100
          let volume = strip.id == only || strip.id < 0 ? level : 0
          edit(channel: channel, strip: strip.id, volume: volume, pan: strip.pan)
        }
        reference = source.references.first ?? reference
      } else if let active = payload["active"] as? Bool {
        layers[i].active = active
      } else if payload["solo"] as? Bool == true {
        for j in layers.indices { layers[j].active = j == i }
        reference = layers[i].references.first ?? reference
      } else if let id = payload["strip"] as? Int, let volume = payload["volume"] as? Int,
        let pan = payload["pan"] as? Int, (0...127).contains(volume), (0...127).contains(pan)
      {
        edit(channel: channel, strip: id, volume: volume, pan: pan)
      } else {
        return false
      }
      edited = true
    } else {
      return false
    }
    return true
  }
}

struct RoomMatch: Decodable {
  let room, label, key: String
  let score: Double
  static let table = try! JSONDecoder().decode(
    [String: RoomMatch].self, from: Data(RoomRanks.json.utf8))

  // Decline stale or incomplete matches when the local source changes.
  func resolve(_ target: RoomMix, sap: String) -> Int? {
    guard target.id == room, target.recordings[sap] != nil else { return nil }
    let index = label == "Entry" ? -1 : target.presets.firstIndex { $0.label == label }
    guard let index else { return nil }
    var candidate = target
    candidate.apply(index)
    return candidate.stateKey == key ? index : nil
  }
}
