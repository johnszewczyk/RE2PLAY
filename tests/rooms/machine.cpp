// SLUS_007.48 opening rooms. Narrow execution model for the pinned saves.
// Only timing-visible device behavior is modeled. No video or audio output.
// See docs/room-cpu.md for input provenance and verification boundaries.
#include "interrupt.cpp"
#include <bit>
#include <cstdlib>
#include <cstring>
static_assert(std::endian::native == std::endian::little);
using I = int32_t;
using H = int16_t;
using L = int64_t;
U r[32], lo, hi, cp[32], d[32], c[32], pc, gpu, n;
T line, t2, t1, sio = 0;
Clock cpu;
unsigned char ram[0x200000], io[65536], rom[0x80000];
[[noreturn]] void fail(U w) {
  fprintf(stderr, "unknown %x PC %x n=%u cycle=%lld\n", w, pc, n, cpu.cycle);
  exit(1);
}
unsigned char *ptr(U addr, U len) {
  U a = addr & 0x1fffffff;
  if (len > sizeof ram)
    fail(addr);
  if (a <= sizeof ram - len)
    return ram + a;
  if (len <= sizeof io && a >= 0x1f800000 && a <= 0x1f810000 - len)
    return io + (a & 65535);
  if (len <= sizeof rom && a >= 0x1fc00000 && a <= 0x1fc80000 - len)
    return rom + (a & 0x7ffff);
  fail(addr);
}
U irq, mask, status = 5, indexPad = 0, ctrl = 0, buttons = 0xffff,
             mode = 0x1400;
bool city;
T dma[7]{};
U mdec = 0;
uint16_t ports[256];
unsigned char sound[524288];
// Checkpoint extension field 21, fields 1 through 19 in wire order.
struct Voice {
  T on, service, off, keyed, steps, stage, level, counter, active;
  T block, loop, ignoreLoop, remaining, position, pitch, ended;
  T reserved, initialBlock, initialLoop;
};
static_assert(sizeof(Voice) == 19 * sizeof(T));
Voice voices[24];
// Restore the per-voice ENVX walk, including the partially decoded block.
// Values are used for stealing and cleanup, even for inaudible effects.
U envelope(int v) {
  auto &p = voices[v];
  auto a = ports[v * 8 + 4], b = ports[v * 8 + 5];
  if (!p.keyed || p.ended)
    return 0;
  int stage = p.stage, vol = p.level, counter = p.counter;
  T first = p.service + 4;
  while (first + p.steps <= cpu.cycle / 768) {
    if (stage == 4)
      return 0;
    while (p.position >= 65536) {
      if (!p.remaining) {
        if (p.block < 0 || p.block >= T(sizeof(sound)) - 1) {
          p.ended = 1;
          return 0;
        }
        U flags = sound[p.block + 1];
        if ((flags & 4) && !p.ignoreLoop)
          p.loop = p.block;
        p.block = flags & 1 ? (flags == 3 ? p.loop : 0xfffffffe) : p.block + 16;
        p.remaining = 28;
      }
      --p.remaining;
      p.position -= 65536;
    }
    p.position += p.pitch;
    if (p.off > p.on && first + p.steps > p.off / 768)
      stage = 3;
    ++p.steps;
    int rate = stage == 0   ? (a >> 8) & 127
               : stage == 1 ? ((a >> 4) & 15) * 4
               : stage == 2 ? (b >> 6) & 127
                            : (b & 31) * 4;
    if (rate == 127 || (stage == 3 && rate == 124))
      continue;
    bool dec = stage == 1 || stage == 3 || (stage == 2 && (b & 0x4000));
    bool exp = stage == 1 || (stage == 0   ? (a & 32768)
                              : stage == 2 ? (b & 32768)
                                           : (b & 32));
    if (exp && !dec && vol >= 24576)
      rate = std::min(127, rate + 8);
    int shift = std::min(26, rate / 4);
    if (++counter >= (1 << std::max(0, shift - 11))) {
      counter = 0;
      int base =
          (dec ? -8 + rate % 4 : 7 - rate % 4) * (1 << std::max(0, 11 - shift));
      vol += dec && exp ? (base * vol) >> 15 : base;
      if (stage == 3 && vol < 0)
        stage = 4;
      vol = std::clamp(vol, 0, 32767);
      if (!stage && vol == 32767) {
        stage = 1;
        continue;
      }
    }
    if (stage == 1 && (vol >> 11) <= (a & 15))
      stage = 2;
  }
  p.stage = stage;
  p.level = vol;
  p.counter = counter;
  return vol;
}
void soundWrite(U reg, U v) {
  ports[reg / 2] = v;
  if (reg < 384 && (reg & 15) == 4) {
    envelope(reg / 16);
    voices[reg / 16].pitch = (v & 16383) * 16;
  }
  if (reg < 0x188 || reg >= 0x190)
    return;
  for (int i = 0; i < 16; ++i)
    if (v >> i & 1) {
      int j = i + (reg & 2) * 8;
      if (j >= 24)
        break;
      auto &p = voices[j];
      if (reg & 4)
        p.off = cpu.cycle;
      else {
        p = {};
        p.on = cpu.cycle;
        p.service = cpu.cycle / 1536 * 2 + 3;
        p.keyed = 1;
        p.block = ports[j * 8 + 3] * 8;
        p.loop = ports[j * 8 + 7] * 8;
        p.position = 3 * 65536;
        p.pitch = (ports[j * 8 + 2] & 16383) * 16;
      }
    }
}
// Command pickup, seek, sector delivery and completion are separate.
// Time constants refer to build 6d083a39, before randomized CD delays.
struct Drive {
  FILE *f;
  U reg = 0, cause = 0, stat = 2, cmd = 0, stage = 0, param[16]{}, params = 0,
    bytes[16]{}, length = 0, offset = 0;
  U pos = 0, seek = 0, mode = 160, filter = 1, channel = 1;
  U queued = 0;
  T ack = 0, finish = 0, sector = 0;
  bool seeking = false;
  unsigned char buf[2352]{};
  static T us(T x) { return x * 338688 / 10000; }
  U read(U a) {
    switch (a & 3) {
    case 0:
      return 0x18 | (offset ? 64 : 0) | reg | (length ? 32 : 0);
    case 1:
      return length ? bytes[--length] : 0;
    case 3:
      return 224 | (reg == 1 ? cause : 7);
    default:
      return 0;
    }
  }
  void write(U a, U v) {
    switch (a & 3) {
    case 0:
      reg = v & 3;
      break;
    case 1:
      if (!reg) {
        cmd = v;
        ack = cpu.cycle + us(797);
      }
      break;
    case 2:
      if (!reg && params < 16)
        param[params++] = v;
      break;
    case 3:
      if (reg == 1) {
        cause &= ~v;
        if (ack || queued)
          ack = cpu.cycle + us(797);
      }
      break;
    }
  }
  void signal(U code) {
    if (cause) {
      queued = code;
      return;
    }
    cause = code;
    irq |= 4;
    length = 1;
    bytes[0] = stat;
  }
  static U number(U b) { return b / 16 * 10 + b % 16; }
  static U bcd(U v) { return v / 10 * 16 + v % 10; }
  void poll() {
    T now = cpu.cycle;
    if (ack && now >= ack) {
      ack = 0;
      if (queued) {
        signal(queued);
        queued = 0;
        return;
      }
      signal(3);
      switch (cmd) {
      case 1:
        break;
      case 2:
        seek =
            (number(param[0]) * 60 + number(param[1])) * 75 + number(param[2]);
        break;
      case 6:
      case 27:
        seeking = true;
        sector = now + us(20000);
        break;
      case 9:
        stage = 0;
        finish = now + us(stat == 2 ? 200 : 35000);
        stat = 2;
        sector = 0;
        break;
      case 13:
        filter = param[0];
        channel = param[1];
        break;
      case 14:
        mode = param[0];
        break;
      case 17: {
        bytes[7] = bytes[6] = 1;
        for (int j = 0; j < 2; j++) {
          U t = pos - (j ? 150 : 0);
          bytes[3 * j] = bcd(t % 75);
          bytes[3 * j + 1] = bcd(t / 75 % 60);
          bytes[3 * j + 2] = bcd(t / 4500);
        }
        length = 8;
        break;
      }
      case 21:
        stage = 1;
        finish = now + us(15000);
        break;
      default:
        fail(cmd);
      }
      params = 0;
    }
    if (finish && now >= finish) {
      if (stage == 1) {
        stage = 2;
        stat = 66;
        finish = now + us(167000 + 3 * abs(int(pos) - int(seek)));
      } else {
        if (stage == 2)
          pos = seek;
        stat = 2;
        signal(2);
        finish = 0;
      }
    }
    if (sector && now >= sector) {
      T delay = (mode & 128) ? 6666 : 13333;
      if (seeking) {
        seeking = false;
        stat = 66;
        sector = now + us(1000 + 3 * abs(int(pos) - int(seek)) + delay);
        pos = seek;
      } else {
        sector = now + us(delay);
        if (pos < 150 || fseek(f, long(pos - 150) * 2352, SEEK_SET) ||
            fread(buf, 2352, 1, f) != 1)
          fail(pos);
        ++pos;
        stat = 34;
        offset = mode & 32 ? 12 : 24;
        if (!(mode & 64) || !(buf[18] & 4))
          signal(1);
      }
    }
  }
} drive;
template <class V = U> V get(U addr) {
  U a = addr & 0x1fffffff;
  if (a >= 0x1f801000 && a < 0x1f810000) {
    if (a >= 0x1f801c00 && a < 0x1f801e00) {
      if (a < 0x1f801d80 && (a & 15) == 12)
        return envelope((a >> 4) & 31);
      return ports[(a & 511) / 2];
    }
    switch (a & 65535) {
    case 0x1070:
      return irq;
    case 0x1074:
      return mask;
    case 0x1120:
    case 0x1124:
      while (cpu.cycle >= t2 + 65535) {
        mode |= 4096;
        t2 += 65535;
      }
      if (a == 0x1f801120)
        return cpu.cycle - t2;
      {
        U v = mode;
        mode = 1024;
        return v;
      }
    case 0x1800:
    case 0x1801:
    case 0x1802:
    case 0x1803:
      return drive.read(a);
    case 0x1128:
      return 0;
    case 0x1110:
      return (cpu.cycle - t1) / 2146;
    case 0x1044:
      return status;
    case 0x104a:
      return ctrl;
    case 0x1040: {
      if (!(status & 2))
        return V(255);
      status &= ~2u;
      if (ctrl & 0x2000)
        return V(255);
      switch (indexPad) {
      case 2:
        return 0x41;
      case 3:
        return 0x5a;
      case 4:
        return buttons & 255;
      case 5:
        return buttons >> 8;
      default:
        return V(255);
      }
    }
    case 0x1814:
      return gpu | 0x8000000;
    }
  }
  V value;
  memcpy(&value, ptr(a, sizeof(V)), sizeof(V));
  return value;
}
template <class V = U> void put(U addr, V v) {
  U a = addr & 0x1fffffff;
  if (a >= 0x1f801000 && a < 0x1f810000) {
    if (a >= 0x1f801c00 && a < 0x1f801e00) {
      soundWrite(a & 511, U(v) & 65535);
      return;
    }
    switch (a & 65535) {
    case 0x1800:
    case 0x1801:
    case 0x1802:
    case 0x1803:
      drive.write(a, v & 255);
      return;
    // The camera decoder sends 20 strips of 16 x 240 pixels. Only its DMA
    // busy and completion behavior is needed by the game on these routes.
    case 0x1824:
      return;
    case 0x1088:
    case 0x1098:
      if (U(v) & 0x1000000) {
        int ch = (a >> 4) & 1;
        U count = get(a - 4);
        U words = (count >> 16) * (count & 65535);
        if (ch)
          dma[1] = cpu.cycle + 8 * words;
        else if ((get(0x1f801820) >> 28) == 3) {
          io[0x1827] = 32;
          mdec = 0;
        } else
          dma[0] = cpu.cycle + words / 4;
      }
      break;
    case 0x10c8:
      if (U(v) == 0x1000201) {
        U m = get(0x1f8010c0) & 0x1ffffc, bcr = get(0x1f8010c4);
        U size = (bcr >> 16) * (bcr & 65535);
        U dest = ports[0x1a6 / 2] * 8;
        if (size > (sizeof sound - dest) / 4)
          fail(size);
        memcpy(sound + dest, ptr(m, size * 4), size * 4);
        dma[4] = cpu.cycle + size / 2;
      }
      break;
    case 0x10b8:
      if (U(v) & 0x1000000) {
        U m = get(0x1f8010b0) & 0x1ffffc, sz = (get(0x1f8010b4) & 65535) * 4;
        if (sz + drive.offset > 2352)
          fail(sz);
        memcpy(ptr(m, sz), drive.buf + drive.offset, sz);
        drive.offset += sz;
        dma[3] = cpu.cycle + sz / 4;
      }
      break;
    case 0x1814:
      if ((U(v) >> 24) == 4)
        gpu = (gpu & ~0x60000000) | ((U(v) & 3) << 29);
      return;
    case 0x10f4: {
      U old = get(0x1f8010f4);
      U nv = (U(v) & 0xffffff) | (old & ~U(v) & 0x7f000000);
      if ((nv & 0x800000) && (nv & 0x7f000000))
        nv |= 0x80000000;
      memcpy(io + 0x10f4, &nv, 4);
      return;
    }
    case 0x10e8:
      if (U(v) & 0x1000000) {
        U m = get(0x1f8010e0) & 0x1ffffc, sz = get(0x1f8010e4) & 65535;
        for (U j = 0; j < sz; ++j) {
          put(m, j + 1 == sz ? 0xffffffu : (m - 4) & 0xffffff);
          m = (m - 4) & 0x1ffffc;
        }
        dma[6] = cpu.cycle + sz;
      }
      break;
    case 0x10a8:
      if (U(v) & 0x1000000) {
        U m = get(0x1f8010a0), size = 1;
        if (v & 1024) {
          do {
            U header = get(m & 0x1ffffc);
            size += 1 + (header >> 24);
            m = header & 0xffffff;
          } while (!(m & 0x800000) && size < 2000000);
        } else
          size =
              ((v & 1) ? 7 : get(0x1f8010a4) & 65535) * (get(0x1f8010a4) >> 16);
        dma[2] = cpu.cycle + size;
      }
      break;
    case 0x1070:
      irq &= U(v);
      return;
    case 0x1074:
      mask = v;
      return;
    case 0x104a:
      ctrl = U(v) & ~16u;
      if (v & 16)
        status &= ~512u;
      if (!v || (v & 64)) {
        status = 5;
        indexPad = 0;
        sio = 0;
      }
      return;
    case 0x1040:
      status |= 2;
      indexPad++;
      if (indexPad < 5 && !(ctrl & 0x2000))
        sio = cpu.cycle + 136 * 8;
      return;
    }
  }
  memcpy(ptr(a, sizeof(V)), &v, sizeof(V));
}
void data(U index, U v) {
  d[index] = v;
  if (index == 30)
    d[31] = std::countl_zero(I(v) < 0 ? ~v : v);
}
// Fixed-point transforms used for motion, facing and contact geometry.
// Projection and clipping feed branches and primitive submission costs.
void gte(U w) {
  int sh = w >> 19 & 1 ? 12 : 0;
  int m = w >> 17 & 3, v = w >> 15 & 3, t = w >> 13 & 3;
  auto half = [](U x, int i) { return H(x >> ((i & 1) * 16)); };
  L y[3] = {};
  switch (w & 63) {
  case 1:
  case 0x30: {
    U flags = 0;
    for (int v = 0; v < ((w & 63) == 1 ? 1 : 3); v++) {
      int coord[2];
      for (int i = 0; i < 3; i++) {
        L q = L(I(c[5 + i])) * 4096;
        for (int j = 0; j < 3; j++) {
          int k = 3 * i + j;
          q += half(c[k / 2], k) * half(d[v * 2 + j / 2], j);
        }
        int z = q >> 12;
        d[25 + i] = z;
        d[9 + i] = std::clamp(z, -32768, 32767);
        if (I(d[9 + i]) != z)
          flags |= 1 << (24 - i);
      }
      d[16] = d[17];
      d[17] = d[18];
      d[18] = d[19];
      d[19] = std::clamp(I(d[27]), 0, 65535);
      if (d[19] != d[27])
        flags |= 1 << 18;
      U h = c[26] & 65535, z = d[19], ratio = 131071;
      if (h >= z * 2)
        flags |= 1 << 17;
      else {
        U s = std::countl_zero(z) - 16, D = z << s;
        int idx = (D - 0x7fc0) >> 7;
        int approx =
            std::clamp(((0x40000 / (idx + 256) + 1) / 2) - 257, 0, 255) + 257;
        int corr = (0x2000080 - D * approx) >> 8;
        int recip = (0x80 + corr * approx) >> 8;
        ratio = std::min<L>(131071, ((L(h) << s) * recip + 32768) >> 16);
      }
      for (int i = 0; i < 2; i++) {
        L xy = (I(c[24 + i]) + L(I(d[9 + i])) * ratio) >> 16;
        coord[i] = std::clamp<L>(xy, -1024, 1023);
        if (xy != coord[i])
          flags |= 1 << (14 - i);
      }
      d[12] = d[13];
      d[13] = d[14];
      d[15] = d[14] = (coord[0] & 65535) | (U(coord[1]) << 16);
      d[24] = I(c[28]) + L(H(c[27])) * ratio;
      d[8] = std::clamp(I(d[24]) >> 12, 0, 4096);
    }
    c[31] = flags | (flags & 0x7f87e000 ? 0x80000000 : 0);
    return;
  }
  case 6: {
    L sum = 0;
    for (int i = 0; i < 3; i++)
      sum += L(H(d[12 + i])) *
             (half(d[12 + (i + 1) % 3], 1) - half(d[12 + (i + 2) % 3], 1));
    d[24] = sum;
    c[31] = 0;
    return;
  }
  case 0x2d:
  case 0x2e: {
    int count = (w & 63) == 0x2d ? 3 : 4;
    U sum = 0;
    for (int i = 0; i < count; ++i)
      sum += d[19 - i] & 65535;
    d[24] = sum * H(c[26 + count]);
    d[7] = std::clamp(I(d[24]) >> 12, 0, 65535);
    c[31] = 0;
    return;
  }
  case 0x1b:
  case 0x3f: {
    for (int v = 0; v < ((w & 63) == 0x1b ? 1 : 3); ++v) {
      gte(0x80012 | (1 << 17) | (v << 15) | (3 << 13) | 1024);
      gte(0x80012 | (2 << 17) | (3 << 15) | (1 << 13) | 1024);
      U rgb = d[6] & 0xff000000;
      for (int i = 0; i < 3; i++) {
        d[25 + i] = ((d[6] >> (8 * i) & 255) * d[9 + i]) >> 8;
        d[9 + i] = std::min(32767u, d[25 + i]);
        rgb |= std::min(255u, d[25 + i] >> 4) << (i * 8);
      }
      d[20] = d[21];
      d[21] = d[22];
      d[22] = rgb;
    }
    return;
  }
  case 0x12: // MVMVA
    if (m == 3)
      fail(w);
    for (int i = 0; i < 3; i++) {
      if (t != 3)
        y[i] = L(I(c[5 + t * 8 + i])) * 4096;
      for (int j = 0; j < 3; j++) {
        int k = 3 * i + j;
        y[i] += half(c[m * 8 + k / 2], k) *
                (v == 3 ? H(d[9 + j]) : half(d[2 * v + j / 2], j));
      }
    }
    break;
  case 12: // OP
    for (int i = 0; i < 3; i++) {
      int j = (i + 1) % 3, k = (i + 2) % 3;
      y[i] = H(c[2 * j]) * H(d[9 + k]) - H(c[2 * k]) * H(d[9 + j]);
    }
    break;
  case 0x28: // SQR
    for (int i = 0; i < 3; i++)
      y[i] = H(d[9 + i]) * H(d[9 + i]);
    break;
  case 0x3d:
  case 0x3e: // GPF, GPL
    for (int i = 0; i < 3; i++)
      y[i] =
          H(d[8]) * H(d[9 + i]) + ((w & 1) ? 0 : L(I(d[25 + i])) * (1 << sh));
    break;
  default:
    fail(w);
  }
  for (int i = 0; i < 3; i++) {
    d[25 + i] = U(y[i] >> sh);
    d[9 + i] = std::clamp(I(d[25 + i]), (w & 1024) ? 0 : -32768, 32767);
  }
}
void exception(U cause) {
  cp[13] = cause;
  cp[14] = pc;
  cp[12] = (cp[12] & ~63u) | ((cp[12] << 2) & 63);
  pc = 0x80000080;
}
// The entry point accepts only a seed and disc checked by machine.py.
// No reference timing, route work or instructions are loaded from logs.
int main(int argc, char **argv) {
  if (argc != 4)
    return 2;
  FILE *f = fopen(argv[1], "rb");
  drive.f = fopen(argv[2], "rb");
  if (!f || !drive.f)
    return 2;
  city = strcmp(argv[3], "street") == 0;
  if (!city && strcmp(argv[3], "shop"))
    return 2;
  auto read = [&](auto &x) {
    if (fread(&x, sizeof x, 1, f) != 1)
      exit(2);
  };
  read(r);
  read(lo);
  read(hi);
  read(cp);
  read(d);
  read(c);
  read(pc);
  read(gpu);
  read(cpu.cycle);
  read(line);
  read(t2);
  read(t1);
  read(ram);
  read(io);
  read(rom);
  read(ports);
  read(sound);
  read(voices);
  read(drive.pos);
  read(drive.seek);
  if (fgetc(f) != EOF)
    return 2;
  fclose(f);
  memcpy(&irq, io + 0x1070, 4);
  memcpy(&mask, io + 0x1074, 4);
  if (!beginWork(cp[12], mask))
    return 2;
  if (city)
    buttons ^= 32784;
  U jump = 0;
  const U stop = city ? 865 : 7920;
  // Validation outputs only. Neither stream drives execution.
  FILE *stores = fopen("stores.txt", "w"), *events = fopen("frames", "w");
  if (!stores || !events)
    return 2;
  U calls = 0;
  // The seeds are taken at a taken-branch boundary with no pending load.
  // The code on these paths schedules independent work in load delays.
  // A taken branch redirects execution only after its delay slot.
  for (int i = 0; i < 2000000000 && n < stop; ++i) {
    if (pc == 0x8007d720) {
      if (n != calls++)
        fail(n);
      printf("%u %d %lld\n", n, i, cpu.cycle);
    }
    U w = get(pc), op = w >> 26, s = w >> 21 & 31, b = w >> 16 & 31,
      k = w >> 11 & 31, h = w >> 6 & 31, f = w & 63;
    U x = r[s], y = r[b], a = x + H(w), imm = w & 65535;

    if (pc == 0x80079598) {
      // Key-on arguments and slot records, as in the separate driver-score
      // probe.
      U starts = (r[6] & 65535) | ((r[7] & 255) << 16);
      for (U slot = 0; slot < 24; ++slot) {
        if (!(starts & (1u << slot)))
          continue;
        auto field = [&](U offset) -> U {
          return get<uint16_t>(0xcbcd0 + slot * 54 + offset);
        };
        fprintf(events, "N %u %u %u %u %u %u\n", n, slot, field(16), field(24),
                field(20), field(14));
      }
    }
    U port = a & 0x1fffffff;
    if (op == 41 && port >= 0x1f801c00 && port < 0x1f801e00)
      fprintf(stores, "%u %lld %x %x %x\n", n, cpu.cycle, pc, port - 0x1f801c00,
              y & 65535);
    Op ins{pc, w, x, y, r[k], 0, 0, 0};
    if (!compiler.step(ins))
      fail(w);
    cpu.step(ins);
    U delayed = target(ins);
    bool syscall = !op && f == 12;
    switch (op) {
    case 0:
      switch (f) {
      case 0:
        r[k] = y << h;
        break;
      case 2:
        r[k] = y >> h;
        break;
      case 3:
        r[k] = I(y) >> h;
        break;
      case 4:
        r[k] = y << (x & 31);
        break;
      case 6:
        r[k] = y >> (x & 31);
        break;
      case 7:
        r[k] = I(y) >> (x & 31);
        break;
      case 9:
        r[k] = pc + 8;
        [[fallthrough]];
      case 8:

        break;
      case 12:
        break;
      case 17:
        hi = x;
        break;
      case 19:
        lo = x;
        break;
      case 16:
        r[k] = hi;
        break;
      case 18:
        r[k] = lo;
        break;
      case 24:
      case 25: {
        uint64_t prod = f == 24 ? L(I(x)) * I(y) : uint64_t(x) * y;
        hi = prod >> 32;
        lo = prod;
        break;
      }
      case 26:
      case 27: {
        L p = I(x), q = I(y);
        if (f == 27) {
          p = x;
          q = y;
        }
        if (!q)
          fail(w);
        lo = p / q;
        hi = p % q;
        break;
      }
      case 32:
      case 33:
        r[k] = x + y;
        break;
      case 34:
      case 35:
        r[k] = x - y;
        break;
      case 36:
        r[k] = x & y;
        break;
      case 37:
        r[k] = x | y;
        break;
      case 38:
        r[k] = x ^ y;
        break;
      case 39:
        r[k] = ~(x | y);
        break;
      case 42:
        r[k] = I(x) < I(y);
        break;
      case 43:
        r[k] = x < y;
        break;
      default:
        fail(w);
      }
      break;
    case 1:
      if (b & 16)
        r[31] = pc + 8;
      break;
    case 3:
      r[31] = pc + 8;
      break;
    case 2:
    case 4:
    case 5:
    case 6:
    case 7:
      break; // target() handles redirects
    case 8:
    case 9:
      r[b] = a;
      break;
    case 10:
      r[b] = I(x) < H(w);
      break;
    case 11:
      r[b] = x < U(H(w));
      break;
    case 12:
      r[b] = x & imm;
      break;
    case 13:
      r[b] = x | imm;
      break;
    case 14:
      r[b] = x ^ imm;
      break;
    case 15:
      r[b] = imm << 16;
      break;
    case 16:
      if (s == 0)
        r[b] = cp[k];
      else if (s == 4)
        cp[k] = y;
      else if (w == 0x42000010)
        cp[12] = (cp[12] & ~15u) | ((cp[12] >> 2) & 15);
      else
        fail(w);
      break;
    case 18:
      if (s == 0)
        r[b] = d[k];
      else if (s == 2)
        r[b] = c[k];
      else if (s == 4)
        data(k, y);
      else if (s == 6)
        c[k] = y;
      else
        gte(w);
      break;
    case 32:
      r[b] = get<int8_t>(a);
      break;
    case 33:
      r[b] = get<H>(a);
      break;
    case 35:
      r[b] = get(a);
      break;
    case 36:
      r[b] = get<uint8_t>(a);
      break;
    case 37:
      r[b] = get<uint16_t>(a);
      break;
    case 40:
      put<uint8_t>(a, y);
      break;
    case 41:
      put<H>(a, y);
      break;
    case 43:
      put(a, y);
      break;
    case 34:
    case 38:
    case 42:
    case 46: {
      int j = a & 3;
      int len = (op & 4) ? 4 - j : j + 1;
      auto p = ptr((op & 4) ? a : a - j, len);
      auto q = (unsigned char *)&r[b] + ((op & 4) ? 0 : 3 - j);
      if (op & 8)
        memcpy(p, q, len);
      else
        memcpy(q, p, len);
      break;
    }
    case 50:
      data(b, get(a));
      break;
    case 58:
      put(a, d[b]);
      break;
    default:
      fail(w);
    }
    r[0] = 0;
    if (syscall)
      exception(0x20);
    else if (jump) {
      pc = jump;
      drive.poll();
      for (int ch : {0, 1, 2, 3, 4, 6})
        if (dma[ch] && cpu.cycle >= dma[ch]) {
          dma[ch] = 0;
          if (ch == 1 && ++mdec == 20) {
            io[0x1827] = 0;
            io[0x108b] &= ~1;
          }
          io[0x108b + 16 * ch] &= ~1;
          if (io[0x10f6] >> ch & 1) {
            io[0x10f7] |= 128 | (1 << ch);
            irq |= 8;
          }
        }
      if (sio && cpu.cycle >= sio) {
        sio = 0;
        irq |= 128;
        status |= 512;
      }
      // Same controller inputs and health assistance as shop_route.py.
      if (cpu.cycle >= line + 564398) {
        line += 564398;
        ++n;
        irq |= 1;
        if (!city) {
          if (n == 5 || n == 245)
            buttons = 65535 - 128;
          if (n == 95 || n == 335)
            buttons = 65535 - 32784;
          if (n == 62 || n == 210 || n == 290 || n == 525)
            buttons = 65535;
          if (n >= 3350)
            put<H>(0xcfd4e, 200);
        }
      }
      if ((irq & mask) && (cp[12] & 0x401) == 0x401 &&
          (get(pc) & 0xfe000000) != 0x4a000000)
        exception(0x400);
    } else
      pc += 4;
    jump = delayed;
  }
  if (calls != stop || n != stop || fflush(stdout) || fclose(compiler.out) ||
      fclose(stores) || fclose(events))
    return 2;
  return 0;
}
