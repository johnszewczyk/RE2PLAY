import Foundation

// Offline timing for the two fingerprinted SLUS_007.48 scenes. This
// simulates the driver flush, not the CPU that calls it. All allocation,
// envelope sizing and scheduling finish before the audio callback.
struct SceneDriver {
  struct Plan {
    var clock = RE2BGMSynthesizer.SceneClock()
    var entry = [Int: Int]()
    var owners = [Int: Int]()
    var releaseFrames = Set<Int>()
  }

  private struct Request {
    let id, program, key, live, priority: Int
    let wet, tail: Bool
  }

  private struct Slot {
    var liveThrough = 0
    var freeAt = 0
    var priority = 0
    var serial = 0
    var program = -1
    var key = 0
  }

  static func identity(_ frame: Int, _ layer: Int, _ program: Int, _ key: Int) -> Int {
    ((frame * 2 + layer) * 128 + program) * 128 + key
  }

  static func prepare(_ mix: RoomMix, street: Bool, profile: [Int: Int]?) throws -> Plan {
    let first = street ? 3 : 480
    let last = street ? 865 : 7920
    let command = street ? 0 : 475
    let origin = street ? 2204 : 3675
    var releases = Set<Int>()
    var requests = [[Request]](repeating: [], count: last)
    var bends = [Set<Int>](repeating: [], count: last)
    // Run the PC score once on the nominal grid. Only lifetimes and
    // requests survive this pass. No measured attacks enter the allocator.
    for layer in mix.layers where street || layer.channel == 1 {
      let file = try layer.file()
      guard let seq = file.primarySequence else { throw BGMParseError.missingSequence }
      func repeatEvent(_ frame: Int, _ apply: (Int) -> Void) {
        let n = frame + command
        guard n >= first, n < last else { return }
        if !street && n >= 720 {
          guard n < 1440 else { return }
          for update in stride(from: n, to: last, by: 720) { apply(update) }
        } else { apply(n) }
      }
      for event in seq.events where event.kind == .noteOff {
        let sec = Double(event.tick) / Double(seq.resolution) * Double(seq.tempo) / 1_000_000
        repeatEvent(Int(ceil(sec * 60 - 1e-9)) + 1) { releases.insert($0 - command) }
      }
      if !street {
        var programs = [Int: Int]()
        for e in seq.events {
          if e.kind == .programChange { programs[e.channel] = e.a }
          if e.kind == .pitchBend {
            let sec = Double(e.tick) / Double(seq.resolution) * Double(seq.tempo) / 1_000_000
            let frame = Int(ceil(sec * 60 - 1e-9)) + 1
            repeatEvent(frame) { bends[$0].insert(programs[e.channel] ?? e.channel) }
          }
        }
      }
      _ = try RE2BGMSynthesizer.renderLayer(file: file, levels: layer.levels) { note in
        let p = note.program, k = note.key
        let main = layer.channel == 0
        var live = note.samples.count / 735
        let tail: Bool
        if street {
          // The terminating ADPCM block can precede the nominal note-off.
          if !main && p == 6 { live -= 1 }
          if !main && p == 5 { live = min(71, live) }
          tail = main ? p == 1 : p == 5 && live == 71
        } else {
          if note.start == 5 * 735 && (k == 76 || k == 77) { live = last }
          tail = (p == 8 && k == 73) || (p == 7 && k == 58 && live > 60)
        }
        repeatEvent(note.start / 735) { n in
          let id = identity(n - command, layer.channel, p, k)
          requests[n].append(Request(id: id, program: p, key: k, live: live,
                                     priority: note.priority, wet: note.reverb, tail: tail))
        }
      }
    }
    let effects = street ? DriverRoute.streetEffects : DriverRoute.shopEffects
    for i in stride(from: 0, to: effects.count, by: 2) {
      let n = effects[i], code = effects[i + 1]
      let live = try effect(code, street: street)
      requests[n].append(Request(id: -1, program: -1, key: code, live: live,
                                 priority: 0, wet: false, tail: true))
    }
    var slots = [Slot](repeating: Slot(), count: 22)
    // MAIN01 releases and sound effects already in flight at the cut.
    if !street {
      for (v, remaining) in [98,98,78,65,2,2,15,0,78,65,65,98].enumerated() where remaining > 0 {
        slots[v].liveThrough = first + remaining - 1
        slots[v].freeAt = first + remaining + [16,16,1,3,1,1,16,0,1,16,16,16][v]
      }
    }
    var mask = street ? 0x37df7e : 0xf71b4
    var serial = 0, priorStarts = 0, motor = false, shock = -1000
    var history = [Int](repeating: 0, count: 16)
    var result = Plan()
    let offsets = profile ?? (street ? DriverRoute.streetIRQ : DriverRoute.shopIRQ)
    for n in first..<last {
      if n % 128 == 0 { try Task.checkCancellation() }
      let frame = n - command
      var live = 0
      for v in slots.indices where slots[v].liveThrough >= n { live |= 1 << v }
      history[n % 16] = live
      let previous = mask
      var starts = 0
      var chord = [(Int, Int)]()
      for request in requests[n] {
        // Bank 4 uses the reserved pair beyond the 22-slot sweep.
        if request.key >= 4000 { shock = n; continue }
        let free = slots.firstIndex { $0.freeAt <= n }
        let victim = free ?? slots.indices.filter { slots[$0].priority <= request.priority }.min {
          let a = slots[$0], b = slots[$1]
          return (a.priority, a.liveThrough >= n - 1 ? 1 : 0, a.serial)
            < (b.priority, b.liveThrough >= n - 1 ? 1 : 0, b.serial)
        }
        guard let v = victim else { throw BGMParseError.missingSequence }
        serial += 1
        let finish = n + request.live
        let extra = request.tail ? ((finish + 16) % 16 == 5 ? 14 : 15) : 0
        slots[v] = Slot(liveThrough: finish, freeAt: finish + 2 + extra, priority: request.priority,
                        serial: serial, program: request.program, key: request.key)
        starts |= 1 << v
        if request.wet { mask |= 1 << v } else { mask &= ~(1 << v) }
        if request.id >= 0 { chord.append((v, request.id)) }
      }
      var occupied = starts | priorStarts
      for i in history.indices where i != 5 { occupied |= history[i] }
      priorStarts = starts
      var pitch = 0
      for v in slots.indices where starts & (1 << v) == 0 && bends[n].contains(slots[v].program) {
        pitch |= 1 << v
      }
      let old = motor
      // The two controller motors overlap in five pulses per bank-4 hit.
      switch n - shock {
      case 0, 66, 116, 142, 180: motor = true
      case 60, 78, 136, 154, 188: motor = false
      default: break
      }
      let nominal = (street ? -15024 : -8695 + n % 2) + (motor ? 73 : 0) - (old ? 20 : 0)
      let entry = nominal + (offsets[n] ?? 0)
      result.entry[n] = entry
      let work = 5428 - 21 * live.nonzeroBitCount + 20 * (22 - occupied.nonzeroBitCount)
        + 779 * pitch.nonzeroBitCount + 1046 * requests[n].count
      let cycle = (n - first) * 263 * 2146 + entry + work
      func service(_ c: Int) -> Int { origin + (c + 3) / 768 - 1 }
      result.clock.off[frame] = service(cycle - 87)
      if !chord.isEmpty {
        result.clock.on[frame] = origin + cycle / 1536 * 2
        let latched = service(cycle) == service(cycle + 130) ? mask : previous
        for (v, id) in chord {
          result.clock.sends[id] = latched & (1 << v) != 0
          result.owners[id] = v
        }
      }
      var end = cycle - 1046 * (requests[n].count - starts.nonzeroBitCount)
      for v in slots.indices.reversed() {
        if starts & (1 << v) != 0 {
          end -= 1046
        } else if pitch & (1 << v) != 0 {
          let sample = service(end - 618 - (21 - v) * 103)
          result.clock.pitch[frame * 100 + slots[v].key] = sample - frame * 735
          end -= 779
        }
      }
    }
    if !street {
      let f = 7200 - command
      guard let delta = result.clock.pitch[f * 100 + 76] else { throw BGMParseError.missingSequence }
      let start = f * 735 + delta
      result.clock.loop = start..<(start + KendoDriver.bodyCycles / 768)
    }
    result.releaseFrames = releases
    return result
  }

  // Bank / program / key encoded as 1000*b + 100*p + k. Effects
  // compete for slots but their samples are excluded from the music.
  private static func effect(_ code: Int, street: Bool) throws -> Int {
    switch code {
    case 2061, 3074: return 12
    case 2062: return 11
    case 2068: return 50
    case 3060: return street ? 12 : 42
    case 3061: return street ? 25 : 24
    case 3063: return 28
    case 3064, 3163: return 36
    case 3069: return 16
    case 3070: return 84
    case 3071: return 182
    case 3072: return 71
    case 3073: return 83
    case 3160: return 25
    case 3162: return 30
    case 3169: return 86
    case 3172: return 117
    case 4060, 4062: return 0
    default: throw BGMParseError.missingSequence
    }
  }
}
