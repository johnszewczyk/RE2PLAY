import Foundation

// Live Scenes use integer voice arithmetic. See docs/spu.md for the reference
// emulator, register captures and where the ordinary preview path differs.
struct SceneEnvelope {
  enum Stage { case attack, decay, sustain, release, done }
  let low, high: Int
  private(set) var stage = Stage.attack
  private(set) var level = 0
  private var counter = 0

  init(_ low: Int, _ high: Int) {
    self.low = low
    self.high = high
  }

  mutating func step(released: Bool) -> Int {
    if stage == .done { return 0 }
    if released { stage = .release }
    let rate: Int
    let decreasing: Bool
    let exponential: Bool
    switch stage {
    case .attack:
      rate = (low >> 8) & 127
      decreasing = false
      exponential = low & 0x8000 != 0
    case .decay:
      rate = ((low >> 4) & 15) * 4
      decreasing = true
      exponential = true
    case .sustain:
      rate = (high >> 6) & 127
      decreasing = high & 0x4000 != 0
      exponential = high & 0x8000 != 0
    case .release:
      rate = (high & 31) * 4
      decreasing = true
      exponential = high & 32 != 0
    case .done: return 0
    }
    if rate == 127 || (stage == .release && rate == 124) { return level }
    let slower = exponential && !decreasing && level >= 0x6000
    let effective = min(127, rate + (slower ? 8 : 0))
    let shift = min(26, effective / 4)
    counter += 1
    // The pinned Redux build checks the sustain threshold even on a
    // non-stepping decay sample. Preserve that count through a frozen
    // sustain so the first release step lands on the correct sample.
    if counter < (1 << max(0, shift - 11)) {
      if stage == .decay && (level >> 11) <= (low & 15) { stage = .sustain }
      return level
    }
    counter = 0
    let base = (decreasing ? -8 + effective % 4 : 7 - effective % 4) << max(0, 11 - shift)
    level += decreasing && exponential ? (base * level) >> 15 : base
    if stage == .release && level < 0 { stage = .done }
    level = min(32767, max(0, level))
    if stage == .attack && level == 32767 {
      stage = .decay
    } else if stage == .decay && (level >> 11) <= (low & 15) {
      stage = .sustain
    }
    return level
  }
}

enum SceneSPU {
  private static let predictors = [(0, 0), (60, 0), (115, -52), (98, -55), (122, -60)]

  // Decode in source order so a repeated block inherits the predictor
  // history at the loop end. Clamp only on entry to the interpolation ring.
  struct Decoder {
    var block = 0
    var loop = 0
    var nibble = 0
    var recent = 0
    var older = 0
    var taps = SIMD4<Int>(repeating: 0)
    var phase = 3 << 12

    mutating func next(_ data: [UInt8], step: Int) -> Int? {
      while phase >= 4096 {
        if block + 16 > data.count { return nil }
        let header = Int(data[block])
        let flags = data[block + 1]
        if flags & 4 != 0 { loop = block }
        let byte = Int(data[block + 2 + nibble / 2])
        let value = (byte >> ((nibble & 1) * 4)) & 15
        let (a, b) = predictors[min(4, header >> 4)]
        let residual = ((value >= 8 ? value - 16 : value) << 12) >> (header & 15)
        let next = residual + ((a * recent) >> 6) + ((b * older) >> 6)
        older = recent
        recent = next
        taps = SIMD4(taps.y, taps.z, taps.w, Int(Int16(clamping: next)))
        phase -= 4096
        nibble += 1
        if nibble == 28 {
          nibble = 0
          block = flags & 1 == 0 ? block + 16 : (flags & 2 != 0 ? loop : data.count)
        }
      }
      let sample = interpolate(taps, phase: phase >> 4)
      phase += max(1, step)
      return sample
    }
  }

  // Two sustained instruments have no key-off at the sequence repeat.
  // Rewind only the automation cursor, preserving ADPCM, pitch phase and ENVX.
  struct Sustain {
    var decoder: Decoder
    var envelope: SceneEnvelope
    let data: [UInt8]
    let changes: [(Int, Int)]
    let period: Int
    var step: Int
    var position = 0, index = 0
    // The fifth bend begins 328 cycles into a sample. Carry the fractional
    // duration so a held voice never loses an entire sample every eight loops.
    var cycleRemainder: Int?

    mutating func next() -> Int? {
      while index < changes.count && changes[index].0 <= position {
        step = changes[index].1
        index += 1
      }
      guard let sample = decoder.next(data, step: step) else { return nil }
      position += 1
      var duration = period
      if let phase = cycleRemainder, phase + KendoDriver.bodyCycles % 768 >= 768 {
        duration += 1
      }
      if position == duration {
        if let phase = cycleRemainder { cycleRemainder = (phase + KendoDriver.bodyCycles) % 768 }
        position = 0
        index = 0
      }
      return Int(Int16(clamping: (sample * envelope.step(released: false)) >> 15))
    }
  }

  static func render(
    _ data: [UInt8], tone: VABTone, pitch: Int, changes: [(Int, Int)],
    keyOff: Int, sustainLoop: Range<Int>? = nil
  ) throws -> (samples: [Float], levels: [UInt16], sustain: Sustain?) {
    var env = SceneEnvelope(tone.adsr1, tone.adsr2)
    var decoder = Decoder()
    var step = pitch
    var change = 0
    // Service on the next odd mixer cycle followed by four silent samples.
    var output = Array(repeating: Float.zero, count: 5)
    var levels = [UInt16]()
    let limit = sustainLoop?.upperBound ?? (keyOff + 4 * 44100)
    output.reserveCapacity(keyOff + 4096)
    while output.count < limit && env.stage != .done {
      let i = output.count
      if i & 8191 == 0 { try Task.checkCancellation() }
      while change < changes.count && changes[change].0 <= i {
        step = changes[change].1
        change += 1
      }
      guard let sample = decoder.next(data, step: step) else { break }
      let level = env.step(released: i >= keyOff)
      if i == 5 || i % 735 == 0 { levels.append(UInt16(level)) }
      output.append(Float(Int16(clamping: (sample * level) >> 15)) / 32768)
    }
    var sustain: Sustain?
    if let loop = sustainLoop, output.count == loop.upperBound {
      let automation = changes.filter { loop.contains($0.0) }.map { ($0.0 - loop.lowerBound, $0.1) }
      sustain = Sustain(
        decoder: decoder, envelope: env, data: data, changes: automation, period: loop.count,
        step: step)
    }
    return (output, levels, sustain)
  }

  static func interpolate(_ taps: SIMD4<Int>, phase p: Int) -> Int {
    let left = ((taps.x * rom[255 - p]) >> 14) + ((taps.y * rom[511 - p]) >> 14)
    let right = ((taps.z * rom[256 + p]) >> 14) + ((taps.w * rom[p]) >> 14)
    return (left + right) >> 1
  }

  // Fixed hardware Gaussian interpolation coefficients, in SPU ROM order.
  private static let rom = [
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 3, 3,
    3, 4, 4, 5, 5, 6, 7, 7, 8, 9, 9, 10, 11, 12, 13, 14,
    15, 16, 17, 18, 19, 21, 22, 24, 25, 27, 28, 30, 32, 33, 35, 37,
    39, 41, 44, 46, 48, 51, 53, 56, 58, 61, 64, 67, 70, 73, 77, 80,
    84, 87, 91, 95, 99, 103, 107, 111, 116, 120, 125, 130, 135, 140, 145, 150,
    156, 161, 167, 173, 179, 186, 192, 199, 205, 212, 219, 227, 234, 242, 250, 257,
    266, 274, 283, 291, 300, 309, 319, 328, 338, 348, 358, 369, 379, 390, 401, 412,
    424, 436, 448, 460, 473, 485, 498, 512, 525, 539, 553, 567, 582, 597, 612, 627,
    643, 659, 675, 692, 708, 726, 743, 761, 779, 797, 816, 835, 854, 874, 894, 914,
    935, 956, 977, 999, 1020, 1043, 1066, 1089, 1112, 1136, 1160, 1184, 1209, 1234, 1260, 1286,
    1312, 1339, 1366, 1394, 1422, 1450, 1479, 1508, 1537, 1567, 1598, 1628, 1660, 1691, 1723, 1756,
    1789, 1822, 1856, 1890, 1924, 1959, 1995, 2031, 2067, 2104, 2141, 2179, 2217, 2256, 2295, 2334,
    2374, 2415, 2456, 2497, 2539, 2582, 2624, 2668, 2712, 2756, 2801, 2846, 2892, 2938, 2985, 3032,
    3079, 3128, 3176, 3225, 3275, 3325, 3376, 3427, 3479, 3531, 3584, 3637, 3691, 3745, 3799, 3855,
    3910, 3967, 4023, 4081, 4138, 4197, 4255, 4315, 4374, 4435, 4495, 4557, 4619, 4681, 4744, 4807,
    4871, 4935, 5000, 5065, 5131, 5197, 5264, 5332, 5399, 5468, 5536, 5606, 5676, 5746, 5817, 5888,
    5959, 6032, 6104, 6177, 6251, 6325, 6400, 6475, 6550, 6626, 6702, 6779, 6856, 6934, 7012, 7091,
    7170, 7249, 7329, 7409, 7490, 7571, 7653, 7735, 7817, 7900, 7983, 8066, 8150, 8234, 8319, 8404,
    8489, 8575, 8661, 8748, 8834, 8922, 9009, 9097, 9185, 9273, 9362, 9451, 9541, 9630, 9720, 9811,
    9901, 9992, 10083, 10174, 10266, 10358, 10450, 10542, 10635, 10727, 10820, 10913, 11007, 11100,
    11194, 11288,
    11382, 11476, 11571, 11665, 11760, 11855, 11950, 12045, 12140, 12236, 12331, 12427, 12522,
    12618, 12714, 12809,
    12905, 13001, 13097, 13193, 13289, 13385, 13481, 13577, 13673, 13769, 13865, 13961, 14056,
    14152, 14248, 14343,
    14439, 14534, 14630, 14725, 14820, 14915, 15010, 15104, 15199, 15293, 15387, 15481, 15575,
    15669, 15762, 15855,
    15948, 16041, 16133, 16226, 16317, 16409, 16500, 16592, 16682, 16773, 16863, 16953, 17042,
    17131, 17220, 17308,
    17396, 17484, 17571, 17658, 17744, 17830, 17916, 18001, 18086, 18170, 18254, 18337, 18420,
    18502, 18584, 18665,
    18746, 18826, 18905, 18985, 19063, 19141, 19219, 19295, 19372, 19447, 19522, 19597, 19671,
    19744, 19816, 19888,
    19959, 20030, 20100, 20169, 20238, 20306, 20373, 20439, 20505, 20570, 20634, 20698, 20760,
    20822, 20884, 20944,
    21004, 21063, 21121, 21178, 21235, 21290, 21345, 21399, 21452, 21505, 21556, 21607, 21657,
    21706, 21754, 21801,
    21848, 21893, 21938, 21982, 22025, 22066, 22107, 22148, 22187, 22225, 22262, 22299, 22334,
    22369, 22402, 22435,
    22467, 22498, 22527, 22556, 22584, 22611, 22637, 22662, 22686, 22709, 22731, 22752, 22772,
    22791, 22809, 22826,
    22842, 22857, 22872, 22885, 22897, 22908, 22918, 22927, 22935, 22942, 22948, 22953, 22957,
    22960, 22962, 22963,
  ]
}
