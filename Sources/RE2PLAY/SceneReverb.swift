// Retail rooms 100 and 101. SPU register order from 1f801dc0 to 1f801dfe.
// Delay addresses are in units of four signed samples.
final class SceneReverb {
  private static let regs = [
    177, 127, 28912, 20392, -17184, 17680, -16656, -19264, 21120, 20160,
    2308, 1899, 2084, 1631, 1954, 1558, 1900, 1517, 1516, 1070, 1295, 773,
    1122, 695, 1071, 613, 612, 434, 256, 128, -32768, -32768,
  ]
  private static let fir = [
    -1, 2, -10, 35, -103, 266, -616, 1332, -2960, 10246,
    10246, -2960, 1332, -616, 266, -103, 35, -10, 2, -1,
  ]
  private var delay = [Int](repeating: 0, count: (65536 - 0xf6f8) * 4)
  private var input = [SIMD2<Int>](repeating: .zero, count: 64)
  private var output = [SIMD2<Int>](repeating: .zero, count: 32)
  private var cursor = 0, time = 0
  private var active = false
  // On a Redux restore the cursor and filters reset, but delay RAM survives.
  // Seed only a fresh offline mixer, before its first sample.
  func seed(_ words: [Int16], elapsed: Int) -> Bool {
    guard !active, words.count == delay.count, (0...44100).contains(elapsed) else { return false }
    delay = words.map(Int.init)
    beginClock()
    for _ in 0..<elapsed { _ = process(.zero) }
    return true
  }

  func beginClock() { active = true }
  // Copy into preallocated storage. Sharing a Swift array here would
  // trigger copy-on-write allocation on the audio thread.
  func restore(_ seed: SceneReverb) {
    for i in delay.indices { delay[i] = seed.delay[i] }
    for i in input.indices { input[i] = seed.input[i] }
    for i in output.indices { output[i] = seed.output[i] }
    cursor = seed.cursor
    time = seed.time
    active = seed.active
  }
  func reset() {
    guard active else { return }
    for i in delay.indices { delay[i] = 0 }
    for i in input.indices { input[i] = .zero }
    for i in output.indices { output[i] = .zero }
    active = false
    cursor = 0
    time = 0
  }
  private func sat(_ x: Int) -> Int { Int(Int16(clamping: x)) }
  private func tap(_ offset: Int, _ extra: Int = 0) -> Int {
    (cursor + offset * 4 + extra + delay.count) % delay.count
  }
  private func reflect(_ source: Int, _ dest: Int, _ x: Int) {
    let r = Self.regs
    let wall = sat(((delay[tap(source)] * r[7]) >> 15) + x)
    let old = delay[tap(dest, -1)]
    delay[tap(dest)] = sat(((wall * r[2]) >> 15) + ((old * (32768 - r[2])) >> 15))
  }
  // One side per sample. Both channels share the same 22.05 kHz delay RAM.
  func process(_ send: SIMD2<Int>) -> SIMD2<Int> {
    if !active && send == .zero { return .zero }
    active = true
    let r = Self.regs
    let q = time & 1
    let half = time >> 1
    input[time] = send
    var filtered = input[(time - 19) & 63][q] * 16384
    for i in Self.fir.indices { filtered += input[(time - 2 * i) & 63][q] * Self.fir[i] }
    let x = (sat(filtered >> 15) * r[30 + q]) >> 15
    reflect(r[16 + q], r[10 + q], x)
    reflect(r[25 - q], r[18 + q], x)
    var y = 0
    for i in 0..<4 {
      let addr = (i < 2 ? 12 : 16) + 2 * i + q
      y += (delay[tap(r[addr])] * r[3 + i]) >> 15
    }
    y = sat(y)
    for i in 0..<2 {
      let dest = r[26 + 2 * i + q]
      let gain = r[8 + i]
      let echo = delay[tap(dest - r[i])]
      let value = sat(y - ((echo * gain) >> 15))
      delay[tap(dest)] = value
      y = sat(((value * gain) >> 15) + echo)
    }
    output[half][q] = (y * 0x4080) >> 15
    var wet = SIMD2<Int>.zero
    var up = 0
    for i in Self.fir.indices { up += output[(half - i) & 31][q] * Self.fir[i] }
    wet[q] = up >> 14
    wet[1 - q] = output[(half - 10 + q) & 31][1 - q]
    if q == 1 { cursor = (cursor + 1) % delay.count }
    time = (time + 1) & 63
    return wet
  }
}
