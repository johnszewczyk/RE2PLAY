import AVFoundation
import os

struct SceneSet {
  struct Map: Decodable {
    let labels: [String]
  }
  struct Clip {
    let notes: [SceneNote]
    let gains: [SIMD2<Int>]
    var fade = [SIMD2<Int>]()
    var prelude: ShopPrelude?
    var streetHistory: SceneReverb?
    var priorSends = [Bool]()
    let plan: RE2LoopPlan
    let group: Int

    init(notes: [SceneNote], gains: [SIMD2<Int>], plan: RE2LoopPlan, group: Int) {
      self.notes = notes
      self.gains = gains
      self.plan = plan
      self.group = group
    }

    init(_ layer: RoomMix.Layer, group: Int, sharing previous: Clip?,
         clock: RE2BGMSynthesizer.SceneClock? = nil, leadTiming: ShopTiming? = nil, automation: KendoAutomation? = nil) throws {
      let levels = layer.levels
      let notes: [SceneNote]
      let plan: RE2LoopPlan
      if let previous {
        notes = previous.notes
        plan = previous.plan
      } else {
        let file = try layer.file()
        var events = [SceneNote]()
        let dry = try RE2BGMSynthesizer.renderLayer(file: file, loopCount: group == 3 ? (automation == nil && clock == nil ? 4 : 10) : 1,
          levels: levels, kendo: group == 3, clock: clock, layer: layer.channel, automation: automation) {
          events.append($0)
        }
        try automation?.validate(events)
        let seq = file.primarySequence
        let loop =
          group == 3
          ? clock?.loop ?? automation?.loop ?? KendoRepeats.loop
          : RE2LoopPlan.markedRange(
            start: seq?.loopStartSeconds, end: seq?.loopEndSeconds,
            rate: 44100, frames: dry.left.count)
        notes = events
        plan = RE2LoopPlan(frames: dry.left.count, start: 0, loop: loop)
      }
      let gains = notes.map { $0.registers(master: levels[-1]!.volume, level: levels[$0.program]!) }
      self.init(notes: notes, gains: gains, plan: plan, group: group)
      if group == 1 {
        var lead = [SceneNote]()
        _ = try RE2BGMSynthesizer.renderLayer(file: layer.file(), levels: levels, shop: true, lead: leadTiming) {
          lead.append($0)
        }
        let registers = lead.map { $0.registers(master: levels[-1]!.volume, level: levels[$0.program]!) }
        prelude = ShopPrelude(lead, gains: registers, timing: leadTiming)
      }
      // The 90 observed sequence-volume updates also affect held notes.
      if group == 3 {
        if automation == nil && clock == nil { priorSends = previous?.priorSends ?? KendoCompetition.priorSends(notes) }
        for volume in stride(from: 109, through: 20, by: -1) {
          for event in notes {
            fade.append(
              event.registers(
                master: levels[-1]!.volume, level: levels[event.program]!, sequence: volume))
          }
        }
      }
    }
  }
  struct Cue: Encodable {
    let slot: Int
    let levels: String
  }
  static let rooms = ["R100-0B01", "R101-41C0", "R102-00FF"]
  var clips = [Clip]()
  var cues = [[Cue]]()
  var intro = -1
  var driverEvents = [KendoDriver.Attack]()

  func replayTarget(_ room: Int, overlay: Bool, id: Int) -> SceneBus.Target {
    .init(slot: cues[room][room].slot, overlay: room == 0 && overlay ? intro : -1,
          replay: id, destination: cues[room][room + 1].slot)
  }

  enum Timing { case route, nominal, legacy }

  init(_ rooms: [RoomMix], automation: KendoAutomation? = nil, timing: Timing = .route) throws {
    let maps = try JSONDecoder().decode([Map].self, from: Data(SceneEvidence.json.utf8))
    var slots = [String: Int]()
    for (r, id) in Self.rooms.enumerated() {
      guard var mix = rooms.first(where: { $0.id == id }) else {
        throw BGMParseError.missingSequence
      }
      var clock: RE2BGMSynthesizer.SceneClock?
      if timing != .legacy && r < 2 && automation == nil
        && ProcessInfo.processInfo.environment["RE2PLAY_KENDO_TRACE"] == nil {
        clock = try SceneDriver.prepare(mix, street: r == 0, profile: timing == .nominal ? [:] : nil).clock
      }
      var row = [Cue]()
      for label in maps[r].labels {
        try Task.checkCancellation()
        let index = mix.presets.firstIndex(where: { $0.label == label })
        guard label == "Entry" || index != nil else { throw BGMParseError.missingSequence }
        mix.apply(index ?? -1)
        if r == 0 {
          for i in mix.layers.indices where mix.layers[i].channel != 0 {
            mix.layers[i].active = false
          }
        }
        guard mix.audible else {
          row.append(
            Cue(slot: -1, levels: label == "Entry" ? "Silent entry" : "Fade SUB_00 → silence"))
          continue
        }
        let key = mix.stateKey
        if slots[key] == nil {
          let group = r == 1 && mix.focus.channel != 0 ? 3 : r
          slots[key] = clips.count
          clips.append(
            try Clip(mix.focus, group: group, sharing: clips.first { $0.group == group },
                     clock: group == 1 ? nil : clock, leadTiming: automation?.lead, automation: group == 3 ? automation : nil))
        }
        let strips = mix.focus.strips.filter { r == 1 ? $0.id == -1 : $0.id >= 0 }
        let levels = strips.map { ($0.id < 0 ? "Bank" : "P\($0.id)") + " \($0.volume)/\($0.pan)" }
          .joined(separator: "  ·  ")
        row.append(Cue(slot: slots[key]!, levels: mix.focus.source + "  ·  " + levels))
      }
      cues.append(row)
      if r == 0 {
        mix.apply(-1)
        for i in mix.layers.indices { mix.layers[i].active = mix.layers[i].channel == 1 }
        intro = clips.count
        clips.append(try Clip(mix.focus, group: 4, sharing: nil, clock: clock))
        if clock != nil {
          let history = SceneReverb()
          let words = DriverRoute.delayRuns.enumerated().flatMap {
            Array(repeating: Int16($0.offset.isMultiple(of: 2) ? -1 : 0), count: $0.element)
          }
          guard history.seed(words, elapsed: 45) else { throw BGMParseError.missingSequence }
          clips[intro].streetHistory = history
        }
      }
    }
    if automation == nil, let path = ProcessInfo.processInfo.environment["RE2PLAY_KENDO_TRACE"],
      let clip = clips.first(where: { $0.group == 3 })
    {
      driverEvents = try KendoDriver.read(String(contentsOfFile: path, encoding: .utf8), notes: clip.notes)
    }
  }
}

// A camera change selects gains for future key-ons. Voices retain their
// original clip until release. Only sequence fades scale held voices.
final class SceneBus {
  struct Target: Equatable {
    var slot = -1
    var overlay = -1
    var fade = false
    var replay = 0
    var destination = -1
  }
  private struct Track {
    var slot = -1
    var frame = 0
    var next = 0
    var fadeFrame = -1
    var ordinal = 0
    var pending: KendoDriver.Attack?
  }
  private struct Voice {
    var slot = -1
    var note = 0
    var age = 0
    var serial = 0
    var wet = false
    var sustain: SceneSPU.Sustain?
  }
  private let requested = OSAllocatedUnfairLock(initialState: Target())
  private var current = Target()
  private var elapsed = 0
  private var waitingForStreet = false
  private let clips: [SceneSet.Clip]
  private var tracks = Array(repeating: Track(), count: 5)
  private var voices = Array(repeating: Voice(), count: 22)
  private var serial = 0
  let effect = SceneReverb()

  private let observed: [KendoDriver.Attack]
  private let extrapolate: Bool

  init(_ clips: [SceneSet.Clip], observed: [KendoDriver.Attack] = [], extrapolate: Bool = true) {
    self.clips = clips
    self.observed = observed
    self.extrapolate = extrapolate
    _ = KendoDriver.template.count
  }
  func select(_ target: Target) {
    requested.withLock { $0 = target }
  }

  private func apply(_ target: Target) {
    if target.replay != current.replay || target.slot < 0 && !target.fade
      || target.slot >= 0 && current.slot >= 0
        && clips[target.slot].group != clips[current.slot].group
    {
      effect.reset()
    }
    if target.replay != current.replay {
      if target.replay > 0 {
        for g in tracks.indices { stop(g) }
        elapsed = 0
        if target.overlay >= 0, let history = clips[target.overlay].streetHistory {
          effect.restore(history)
        }
      }
      waitingForStreet = target.replay > 0 && clips[target.slot].group == 0
    }
    for g in tracks.indices {
      let slot =
        target.slot >= 0 && clips[target.slot].group == g
        ? target.slot
        : (target.overlay >= 0 && clips[target.overlay].group == g ? target.overlay : -1)
      if target.fade && g == 3 && tracks[g].slot >= 0 {
        if tracks[g].fadeFrame < 0 { tracks[g].fadeFrame = 0 }
        continue
      }
      if slot < 0 {
        stop(g)
      } else {
        tracks[g].slot = slot
        tracks[g].fadeFrame = -1
      }
    }
    current = target
  }

  private func stop(_ group: Int) {
    guard tracks[group].slot >= 0 else { return }
    tracks[group] = Track()
    for i in voices.indices where voices[i].slot >= 0 && clips[voices[i].slot].group == group {
      voices[i].slot = -1
    }
  }

  private func trigger(_ slot: Int, _ index: Int, wet: Bool? = nil) {
    let incoming = clips[slot].notes[index]
    guard !incoming.samples.isEmpty else { return }
    // SLUS_007.48 80081774. Within one priority, prefer the quietest
    // envelope, then the earliest allocation (including same-tick notes).
    var candidate: Int?
    var best = (Int.max, Int.max, Int.max)
    for i in voices.indices {
      let v = voices[i]
      if v.slot < 0 {
        candidate = i
        break
      }
      let held = clips[v.slot].notes[v.note]
      guard held.priority <= incoming.priority else { continue }
      let tick = v.age / 735
      let level =
        v.sustain?.envelope.level
        ?? (held.levels.indices.contains(tick) ? Int(held.levels[tick]) : 0)
      let rank = (held.priority, level, v.serial)
      if rank < best {
        best = rank
        candidate = i
      }
    }
    guard let candidate else { return }
    serial &+= 1
    voices[candidate] = Voice(slot: slot, note: index, serial: serial, wet: wet ?? incoming.reverb)
  }

  func fill(
    _ frames: Int, _ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>
  ) {
    if let next = requested.withLockIfAvailable({ $0 }), next != current { apply(next) }
    for j in 0..<frames {
      // The UI displays the cuts. Audio follows the measured command
      // frames even if WebKit misses an animation callback.
      if current.replay > 0 {
        if clips[current.slot].group == 0 {
          // Update 223 flushes its MAIN0B attack before the script
          // unmutes the programs. Only subsequent attacks use the cut.
          if elapsed == 224 * 735 { waitingForStreet = false }
          if elapsed == 296 * 735 { tracks[0].slot = current.destination }
        } else if let prelude = clips[current.slot].prelude {
          if elapsed < prelude.left.count {
            left[j] = prelude.left[elapsed]
            right[j] = prelude.right[elapsed]
            elapsed += 1
            continue
          }
          if elapsed == prelude.left.count {
            stop(1)
            effect.restore(prelude.history)
            tracks[3].slot = current.destination
            tracks[3].frame = elapsed - 475 * 735
          }
        } else if elapsed == 475 * 735 {
          stop(1)
          tracks[3].slot = current.destination
        }
        elapsed += 1
      }
      if tracks[3].fadeFrame >= 90 * 735 { stop(3) }
      for g in tracks.indices where tracks[g].slot >= 0 {
        let slot = tracks[g].slot
        let clip = clips[slot]
        if g == 3, extrapolate, clip.plan.loop == KendoRepeats.loop,
          tracks[g].frame >= KendoRepeats.loop.upperBound
        {
          if tracks[g].pending == nil {
            tracks[g].pending = observed.first ?? KendoDriver.predict(0, priorSends: clip.priorSends)
          }
          while let attack = tracks[g].pending, attack.sample <= tracks[g].frame {
            let ordinal = tracks[g].ordinal
            trigger(slot, KendoDriver.firstNote + ordinal % KendoDriver.bodyNotes, wet: attack.wet)
            let next = ordinal + 1
            tracks[g].ordinal = next
            tracks[g].pending = next < observed.count ? observed[next] : KendoDriver.predict(next, priorSends: clip.priorSends)
          }
          tracks[g].frame += 1
          continue
        }
        if let loop = clip.plan.loop, tracks[g].frame == loop.upperBound {
          tracks[g].frame = loop.lowerBound
          tracks[g].next = 0
          while tracks[g].next < clip.notes.count
            && clip.notes[tracks[g].next].start < loop.lowerBound
          {
            tracks[g].next += 1
          }
        }
        while tracks[g].next < clip.notes.count
          && clip.notes[tracks[g].next].start == tracks[g].frame
        {
          if g != 0 || !waitingForStreet { trigger(slot, tracks[g].next) }
          tracks[g].next += 1
        }
        tracks[g].frame += 1
      }
      var mix = SIMD2<Int>.zero
      var send = SIMD2<Int>.zero
      for i in voices.indices where voices[i].slot >= 0 {
        let v = voices[i]
        let clip = clips[v.slot]
        let note = clip.notes[v.note]
        let fade = tracks[clip.group].fadeFrame
        let gains =
          fade < 0 ? clip.gains[v.note] : clip.fade[fade / 735 * clip.notes.count + v.note]
        let sample: Int
        if v.age < note.samples.count {
          sample = Int(note.samples[v.age] * 32768)
          voices[i].age += 1
          if voices[i].age == note.samples.count {
            voices[i].sustain = note.sustain
            if extrapolate && clip.group == 3 && clip.plan.loop == KendoRepeats.loop {
              voices[i].sustain?.cycleRemainder = 328
            }
            if note.sustain == nil { voices[i].slot = -1 }
          }
        } else if let next = voices[i].sustain?.next() {
          sample = next
        } else {
          voices[i].slot = -1
          continue
        }
        let voice = SIMD2(sample * gains.x / 16384, sample * gains.y / 16384)
        mix &+= voice
        if v.wet && clip.group != 2 { send &+= voice }
      }
      if tracks[3].fadeFrame >= 0 { tracks[3].fadeFrame += 1 }
      mix &+= effect.process(send)
      left[j] = Float(Int16(clamping: mix.x * 16383 / 16384)) / 32768
      right[j] = Float(Int16(clamping: mix.y * 16383 / 16384)) / 32768
    }
  }
}

@MainActor
final class ScenePlayer {
  private let engine = AVAudioEngine()
  private let bus: SceneBus
  private let set: SceneSet
  var volume: Float {
    get { engine.mainMixerNode.outputVolume }
    set { engine.mainMixerNode.outputVolume = newValue }
  }
  init(_ set: SceneSet) {
    self.set = set
    let bus = SceneBus(set.clips, observed: set.driverEvents)
    self.bus = bus
    let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
    let source = AVAudioSourceNode(format: format) { _, _, count, output in
      let buffers = UnsafeMutableAudioBufferListPointer(output)
      guard buffers.count == 2, let l = buffers[0].mData, let r = buffers[1].mData else {
        return -50
      }
      bus.fill(
        Int(count), l.assumingMemoryBound(to: Float.self), r.assumingMemoryBound(to: Float.self))
      return noErr
    }
    engine.attach(source)
    engine.connect(source, to: engine.mainMixerNode, format: format)
  }
  func change(_ r: Int, _ cue: Int, overlay: Bool, playing: Bool, replay: Int = 0) throws {
    guard set.cues.indices.contains(r), set.cues[r].indices.contains(cue) else { return }
    if replay > 0 && r < 2 {
      bus.select(set.replayTarget(r, overlay: overlay, id: replay))
    } else {
      bus.select(
        .init(
          slot: set.cues[r][cue].slot, overlay: r == 0 && overlay ? set.intro : -1,
          fade: r == 1 && cue == 3))
    }
    if playing {
      if !engine.isRunning { try engine.start() }
    } else if engine.isRunning {
      engine.pause()
    }
  }
  func stop() { engine.stop() }

  func offline() throws {
    try engine.enableManualRenderingMode(
      .offline, format: AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!,
      maximumFrameCount: 4096)
  }

  func peak() throws -> Float {
    let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 4096)!
    guard try engine.renderOffline(4096, to: buffer) == .success else {
      throw CocoaError(.fileReadUnknown)
    }
    return (0..<2).map { c in
      UnsafeBufferPointer(start: buffer.floatChannelData![c], count: Int(buffer.frameLength))
        .reduce(Float.zero) { max($0, abs($1)) }
    }.max()!
  }
}
