import Foundation

/// Pure-Swift BGM sequence synthesizer that renders pQES sequences through
/// embedded PSX SPU ADPCM waveforms.
///
/// Features:
/// - Exact SPU ADPCM loop point and one-shot handling
/// - Calibrated pitch calculation factoring in center note, fine-tune cents (`shift`),
///   and ground-truth calibration offset (+1.0 semitone)
/// - Continuous pitch bend and CC 7 (volume) / CC 10 (pan) control changes
/// - Natural attack/release envelope decay
/// - High-performance offline stereo rendering into standard 44.1 kHz PCM
struct RE2BGMSynthesizer {

    enum SynthesizerError: Error, LocalizedError {
        case unindexedContainer
        case missingWaveforms
        case emptySequence

        var errorDescription: String? {
            switch self {
            case .unindexedContainer:
                return "BGM file is unindexed or missing valid footer; run source-image extraction."
            case .missingWaveforms:
                return "Failed to decode SPU ADPCM waveforms from VAB bank."
            case .emptySequence:
                return "No playable events found in BGM sequence."
            }
        }
    }

    private struct RenderNote {
        let startTick: Int
        let endTick: Int
        let note: Int
        let channel: Int
        let velocity: Int
        let program: Int
        let volume: Int
        let pan: Int
    }

    /// Synthesize the given BGM file into 44.1 kHz stereo 16-bit PCM samples.
    static func synthesize(
        file: BGMFile,
        seqIndex: Int? = nil,
        loopCount: Int = 1,
        pitchOffset: Double = 1.0,
        reverb: Bool = true
    ) throws -> (samples: [Int16], channels: Int, sampleRate: Int) {
        try Task.checkCancellation()
        guard let index = file.index, let vab = file.vabs.first else {
            throw SynthesizerError.unindexedContainer
        }

        let bgmData = try Data(contentsOf: file.url)
        let bytes = [UInt8](bgmData)

        // 1. Decode SPU waveforms
        var waveforms: [Int: SPUWaveform] = [:]
        var pos = index.vbOffset
        for (i, units) in vab.waveformSizes.enumerated() {
            let size = units * 8
            guard pos + size <= bytes.count else { break }
            let raw = Array(bytes[pos..<pos + size])
            pos += size
            if raw.isEmpty { continue }
            if let wf = try? RE2VABDecoder.decodeSPUWaveform(raw) {
                waveforms[i] = wf
            }
        }
        guard !waveforms.isEmpty else {
            throw SynthesizerError.missingWaveforms
        }

        // 2. Select sequence
        guard let firstSequence = file.sequences.first else {
            throw SynthesizerError.emptySequence
        }
        let chosenSequence: BGMSequence
        if let idx = seqIndex, idx >= 0, idx < file.sequences.count {
            chosenSequence = file.sequences[idx]
        } else {
            // Pick sequence with the largest event count (primary BGM)
            chosenSequence = file.sequences.max(by: { $0.events.count < $1.events.count }) ?? firstSequence
        }
        guard !chosenSequence.events.isEmpty else {
            throw SynthesizerError.emptySequence
        }

        // 3. Process events & loop repetition
        var rawEvents = chosenSequence.events
        var totalTicks = chosenSequence.totalTicks

        if loopCount > 1, let lStart = chosenSequence.loopStartTick, let lEnd = chosenSequence.loopEndTick, lEnd > lStart {
            let lSpan = lEnd - lStart
            let loopBody = rawEvents.filter { $0.tick >= lStart && $0.tick < lEnd }
            let postLoop = rawEvents.filter { $0.tick >= lEnd }
            var expanded = rawEvents.filter { $0.tick < lEnd }
            for loopI in 1..<loopCount {
                let offsetTick = loopI * lSpan
                for ev in loopBody {
                    expanded.append(BGMEvent(tick: ev.tick + offsetTick, kind: ev.kind, channel: ev.channel, a: ev.a, b: ev.b))
                }
            }
            let finalOffset = (loopCount - 1) * lSpan
            for ev in postLoop {
                expanded.append(BGMEvent(tick: ev.tick + finalOffset, kind: ev.kind, channel: ev.channel, a: ev.a, b: ev.b))
            }
            totalTicks += finalOffset
            rawEvents = expanded.sorted { $0.tick < $1.tick }
        }

        // 4. Track channels & pair note-ons with note-offs
        var chanProg: [Int: Int] = [:]
        var chanVol: [Int: Int] = [:]
        var chanPan: [Int: Int] = [:]
        var bendHistory: [Int: [(tick: Int, val: Int)]] = [:]
        var pending: [Int: (tick: Int, vel: Int, prog: Int, vol: Int, pan: Int)] = [:]
        var notes: [RenderNote] = []

        func keyFor(channel: Int, note: Int) -> Int { (channel << 8) | note }

        for ev in rawEvents {
            switch ev.kind {
            case .programChange:
                chanProg[ev.channel] = ev.a
            case .controlChange:
                if ev.a == 7 {
                    chanVol[ev.channel] = ev.b
                } else if ev.a == 10 {
                    chanPan[ev.channel] = ev.b
                }
            case .pitchBend:
                bendHistory[ev.channel, default: []].append((ev.tick, ev.a))
            case .noteOn:
                let key = keyFor(channel: ev.channel, note: ev.a)
                let p = chanProg[ev.channel, default: 0]
                let v = chanVol[ev.channel, default: 127]
                let pan = chanPan[ev.channel, default: 64]
                pending[key] = (ev.tick, ev.b, p, v, pan)
            case .noteOff:
                let key = keyFor(channel: ev.channel, note: ev.a)
                if let (startTick, vel, p, v, pan) = pending.removeValue(forKey: key) {
                    notes.append(RenderNote(startTick: startTick, endTick: ev.tick, note: ev.a,
                                            channel: ev.channel, velocity: vel, program: p,
                                            volume: v, pan: pan))
                }
            default:
                break
            }
        }
        for (key, (startTick, vel, p, v, pan)) in pending {
            let note = key & 0xFF
            let ch = (key >> 8) & 0xFF
            notes.append(RenderNote(startTick: startTick, endTick: totalTicks, note: note,
                                    channel: ch, velocity: vel, program: p,
                                    volume: v, pan: pan))
        }
        notes.sort { $0.startTick < $1.startTick }

        // Tone dictionary by program ID
        var progTones: [Int: [VABTone]] = [:]
        for t in vab.tones {
            progTones[t.program, default: []].append(t)
        }

        func tickToSec(_ t: Int) -> Double {
            guard chosenSequence.resolution > 0 else { return 0 }
            return Double(t) / Double(chosenSequence.resolution) * Double(chosenSequence.tempo) / 1_000_000.0
        }

        func bendAt(channel: Int, tick: Int) -> Int {
            guard let history = bendHistory[channel] else { return 8192 }
            var val = 8192
            for item in history {
                if item.tick > tick { break }
                val = item.val
            }
            return val
        }

        let sampleRate = 44100
        let releaseSec = 0.35
        let totalSec = tickToSec(totalTicks) + releaseSec + 0.5
        let totalSamples = max(1, Int(totalSec * Double(sampleRate)))
        var outL = [Float](repeating: 0, count: totalSamples)
        var outR = [Float](repeating: 0, count: totalSamples)

        for n in notes {
            try Task.checkCancellation()
            guard let cands = progTones[n.program], !cands.isEmpty else { continue }
            let tone = cands.first(where: { $0.keyLow <= n.note && n.note <= $0.keyHigh })
                ?? cands.min(by: { abs($0.centerKey - n.note) < abs($1.centerKey - n.note) })!

            guard let wf = waveforms[tone.sampleIndex], !wf.samples.isEmpty else { continue }

            let ash = (tone.adsr1 >> 10) & 0x1F
            let rsh = tone.adsr2 & 0x1F
            let toneAttackSec = max(0.002, min(0.35, 0.003 * pow(1.32, Double(ash))))
            let toneReleaseSec = max(0.05, min(1.2, 0.04 * pow(1.18, Double(rsh))))

            let startSec = tickToSec(n.startTick)
            let endSec = tickToSec(n.endTick)
            let noteDur = max(0.01, endSec - startSec)
            let totalDur = noteDur + toneReleaseSec
            let needSamples = max(1, Int(totalDur * Double(sampleRate)))
            let noteNeedSamples = max(1, Int(noteDur * Double(sampleRate)))
            let attackSamples = min(noteNeedSamples, Int(toneAttackSec * Double(sampleRate)))

            let bendStart = bendAt(channel: n.channel, tick: n.startTick)
            let bendEnd = bendAt(channel: n.channel, tick: n.endTick)
            let fineSemi = Double(tone.shift) / 100.0

            let pcm = wf.samples
            let pcmCount = pcm.count
            let isLooping = wf.isLooping
            let loopStart = wf.loopStart
            let loopEnd = min(wf.loopEnd, pcmCount)
            let loopLen = max(1, loopEnd - loopStart)

            var phase = 0.0
            var noteSig = [Float](repeating: 0, count: needSamples)

            for i in 0..<needSamples {
                if i & 8191 == 0 { try Task.checkCancellation() }
                let ratio = min(1.0, Double(i) / Double(noteNeedSamples))
                let currentBend = Double(bendStart) + (Double(bendEnd) - Double(bendStart)) * ratio
                let bendSemitones = ((currentBend - 8192.0) / 8192.0) * 2.0
                let factor = pow(2.0, (Double(n.note - tone.centerKey) + pitchOffset + bendSemitones + fineSemi) / 12.0)

                if isLooping && loopLen > 1 {
                    let p: Double
                    if phase < Double(loopStart) {
                        p = phase
                    } else {
                        p = Double(loopStart) + (phase - Double(loopStart)).truncatingRemainder(dividingBy: Double(loopLen))
                    }
                    let i0 = Int(p)
                    let i1 = (i0 + 1 < pcmCount) ? (i0 + 1) : loopStart
                    let frac = Float(p - Double(i0))
                    let s0 = Float(pcm[i0]) / 32768.0
                    let s1 = Float(pcm[i1]) / 32768.0
                    noteSig[i] = s0 * (1.0 - frac) + s1 * frac
                } else {
                    let i0 = Int(phase)
                    if i0 + 1 < pcmCount {
                        let frac = Float(phase - Double(i0))
                        let s0 = Float(pcm[i0]) / 32768.0
                        let s1 = Float(pcm[i0 + 1]) / 32768.0
                        noteSig[i] = s0 * (1.0 - frac) + s1 * frac
                    } else if i0 < pcmCount {
                        noteSig[i] = Float(pcm[i0]) / 32768.0
                    } else {
                        noteSig[i] = 0.0
                    }
                }
                phase += factor

                // ADSR Envelope
                var env: Float = 1.0
                if attackSamples > 0 && i < attackSamples {
                    env = Float(i) / Float(attackSamples)
                } else if i >= noteNeedSamples {
                    let relSpan = needSamples - noteNeedSamples
                    env = (relSpan > 0) ? (1.0 - Float(i - noteNeedSamples) / Float(relSpan)) : 0.0
                }
                noteSig[i] *= env
            }

            // Volume & Panning
            let gain = (Float(n.velocity) / 127.0) * (Float(n.volume) / 127.0) * (Float(tone.volume) / 127.0)
            let panVal = (Float(n.pan) / 64.0) + (Float(tone.pan - 64) / 127.0)
            let clampedPan = max(0.0, min(2.0, panVal))
            let leftGain = (1.0 - max(0.0, clampedPan - 1.0)) * gain
            let rightGain = (1.0 - max(0.0, 1.0 - clampedPan)) * gain

            let startIdx = Int(startSec * Double(sampleRate))
            let mixCount = min(needSamples, totalSamples - startIdx)
            if startIdx < totalSamples && mixCount > 0 {
                for i in 0..<mixCount {
                    outL[startIdx + i] += noteSig[i] * leftGain
                    outR[startIdx + i] += noteSig[i] * rightGain
                }
            }
        }

        if reverb {
            try applySPUReverb(left: &outL, right: &outR, wet: 0.18)
        }

        // Peak normalization to 0.85
        var peak: Float = 1e-6
        for i in 0..<totalSamples {
            peak = max(peak, abs(outL[i]), abs(outR[i]))
        }
        let normFactor: Float = 0.85 / peak

        var interleaved = [Int16]()
        interleaved.reserveCapacity(totalSamples * 2)
        for i in 0..<totalSamples {
            if i & 16383 == 0 { try Task.checkCancellation() }
            let sl = max(-32768, min(32767, Int(outL[i] * normFactor * 32767.0)))
            let sr = max(-32768, min(32767, Int(outR[i] * normFactor * 32767.0)))
            interleaved.append(Int16(sl))
            interleaved.append(Int16(sr))
        }

        return (interleaved, 2, sampleRate)
    }

    /// Stereo Schroeder/Moorer SPU hall reverb implementation.
    public static func applySPUReverb(left: inout [Float], right: inout [Float], wet: Float = 0.18) throws {
        let delaysL = [1557, 1617, 1491, 1422]
        let delaysR = [1567, 1627, 1501, 1433]
        let gComb: Float = 0.78
        let total = left.count

        for (chIdx, delays) in [(0, delaysL), (1, delaysR)] {
            let sig = (chIdx == 0) ? left : right
            var combOut = [Float](repeating: 0, count: total)
            for d in delays {
                var buf = [Float](repeating: 0, count: d)
                var pos = 0
                for i in 0..<total {
                    if i & 16383 == 0 { try Task.checkCancellation() }
                    let delayed = buf[pos]
                    buf[pos] = sig[i] + delayed * gComb
                    pos = (pos + 1) % d
                    combOut[i] += delayed
                }
            }
            var apSig = combOut
            for d in [225, 341] {
                var buf = [Float](repeating: 0, count: d)
                var pos = 0
                let gAp: Float = 0.5
                for i in 0..<total {
                    if i & 16383 == 0 { try Task.checkCancellation() }
                    let delayed = buf[pos]
                    let newVal = apSig[i] + delayed * gAp
                    buf[pos] = newVal
                    pos = (pos + 1) % d
                    apSig[i] = -gAp * newVal + delayed
                }
            }
            let dry = 1.0 - wet
            if chIdx == 0 {
                for i in 0..<total { left[i] = dry * left[i] + wet * apSig[i] }
            } else {
                for i in 0..<total { right[i] = dry * right[i] + wet * apSig[i] }
            }
        }
    }
}
