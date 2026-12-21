import Foundation

/// Only the verified opening-room sequences use this path. Static mixes
/// retain their existing sound and SAP comparison scores.
struct SceneNote {
  let start, program, key, pitch: Int
  let velocity, toneVolume, tonePan, channelPan: Int
  let samples: [Float]
  var levels: [UInt16] = []
  var priority = 0
  var reverb = false
  var sustain: SceneSPU.Sustain?

  // SLUS_007.48 0x80082f4c indexes 16 fractions per semitone before
  // shifting octaves. Later bend writes can override this initial pitch.
  static func pitchWord(
    _ key: Int, _ center: Int, _ shift: Int, bend: Int = 8192, down: Int = 2, up: Int = 2
  ) -> Int {
    // 80083ce4..80083da0. The negative half borrows a semitone and
    // uses 127 as the top of its fraction before adding the tone tuning.
    let delta = (bend >> 7) - 64
    let amount = delta * (delta < 0 ? down : up)
    let divisor = delta < 0 ? 64 : 63
    let coarse = amount / divisor - (delta < 0 ? 1 : 0)
    let fine = 2 * (amount % divisor) + (delta < 0 ? 127 : 0)
    let steps = (key - center + coarse) * 16 + (shift + fine) / 8
    let octave = Int(floor(Double(steps) / 192))
    let offset = Double(steps - octave * 192) / 16
    return min(0x3fff, Int(4096 * pow(2.0, offset / 12)) << octave)
  }

  // 0x80083760. Preserve truncation at each stage and square after pan.
  func registers(master: Int, level: RE2BGMSynthesizer.Level, sequence: Int = 110) -> SIMD2<Int> {
    let base = 16383 * master * velocity / 16129
    let voice = base * level.volume * toneVolume / 16129
    var l = voice * sequence / 127
    var r = l
    for pan in [tonePan, level.pan, channelPan] {
      if pan < 64 { r = r * pan / 63 } else { l = l * (127 - pan) / 63 }
    }
    return SIMD2(l * l / 16383, r * r / 16383)
  }
}
