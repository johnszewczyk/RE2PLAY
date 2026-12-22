// Narrow SLUS_007.48 actor runner for the Kendo audio experiment.
// The input is one private initial RAM image. No BIOS, device emulation,
// interrupts, frame log, or reference sound data. Only the instruction
// subset used by this route is supported. This is not a CPU clock model.
#include <algorithm>
#include <bit>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
using U = uint32_t;
using I = int32_t;
using H = int16_t;
using L = int64_t;
// The enemy pass also includes a non-zombie actor in the shop.
bool zombiesOnly;
U omit;
U pc, n, r[32], hi, lo, d[32], c[32];
static_assert(std::endian::native == std::endian::little);
unsigned char ram[0x200400];
[[noreturn]] void fail(U w) {
  fprintf(stderr, "unsupported %x at %x ra %x frame %d\n", w, pc, r[31], n);
  exit(1);
}
unsigned char *ptr(U addr, U len) {
  U a = addr & 0x1fffffff;
  if (a >= 0x1f800000 && a <= 0x1f800400 - len)
    return ram + 0x200000 + (a - 0x1f800000);
  if (a > 0x200000 - len)
    fail(addr);
  return ram + a;
}
template <class T = U> T get(U a) {
  T v;
  memcpy(&v, ptr(a, sizeof v), sizeof v);
  return v;
}
template <class T = U> void put(U a, T v) {
  memcpy(ptr(a, sizeof v), &v, sizeof v);
}
void data(U index, U v) {
  d[index] = v;
  if (index == 30)
    d[31] = std::countl_zero(I(v) < 0 ? ~v : v);
}
// Fixed-point transforms used for motion, facing and contact geometry.
// The game reads the MAC/IR results here. GTE flags and projection FIFOs
// are outside this path.
void gte(U w) {
  int sh = w >> 19 & 1 ? 12 : 0;
  int m = w >> 17 & 3, v = w >> 15 & 3, t = w >> 13 & 3;
  auto half = [](U x, int i) { return H(x >> ((i & 1) * 16)); };
  L y[3] = {};
  switch (w & 63) {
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
// R3000 subset. The retail code schedules around load delays on this
// route. Branch delay slots must run before the destination instruction.
void run(U begin, U end) {
  U next = begin | 0x80000000;
  U deferred = 0;
  unsigned budget = 2000000;
  while (deferred || next != (end | 0x80000000)) {
    pc = next;
    if (!budget--)
      fail(0);
    U addr = pc & 0x1fffffff;
    // Counterfactuals run separately, never while generating predictions.
    if (addr == omit && (omit != 0x34d0c ||
                         (r[31] == 0x80035598 &&
                          (!zombiesOnly || (get<uint8_t>(r[4] + 8) == 31 &&
                                            get<uint8_t>(r[5] + 8) == 31))))) {
      next = r[31];
      continue;
    }
    // Elide polygon submission while retaining actor transforms.
    if (addr == 0x27bec || addr == 0x27dbc || addr == 0x2940c) {
      next = r[31];
      continue;
    }
    // Observe the same motion event boundary as the independent capture.
    if (addr == 0x16028) {
      U b = r[4] % 0x200000;
      printf("E %u %x %x %d %d %d %x %x %x %d %d %x %x %x %x\n", n, b,
             get(b + 4), get<H>(b + 0x38), get<H>(b + 0x40), get<H>(b + 0x76),
             get(b + 0x14c), get(b + 0x178), get(0xce318), get<H>(0xcfc30),
             get<H>(0xcfc38), get(0xcfbfc), get(b + 0x1f0),
             get<uint8_t>(b + 13), get<uint16_t>(b + 0x21a));
    }
    if (addr == 0x15fe8)
      printf("G %u %x %u\n", n, r[31], get(0xce318));
    // Hand off to the separate sound queue model.
    if (addr == 0x5bd6c) {
      printf("Z %u %u %u %x\n", n, r[5] % 0x200000, r[4], r[31]);
      next = r[31];
      continue;
    }
    U w = get(pc), op = w >> 26, s = w >> 21 & 31, b = w >> 16 & 31,
      k = w >> 11 & 31, h = w >> 6 & 31, f = w & 63;
    U x = r[s], y = r[b], a = x + H(w), imm = w & 65535;
    U target = pc + 4 + 4 * H(w);
    next = pc + 4;
    auto branch = [&](bool condition) {
      if (condition)
        next = target;
    };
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
        next = x;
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
      branch((I(x) < 0) != (b == 1));
      break;
    case 3:
      r[31] = pc + 8;
      [[fallthrough]];
    case 2:
      next = (pc & 0xf0000000) | ((w & 0x3ffffff) << 2);
      break;
    case 4:
      branch(x == y);
      break;
    case 5:
      branch(x != y);
      break;
    case 6:
      branch(I(x) <= 0);
      break;
    case 7:
      branch(I(x) > 0);
      break;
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
    if (deferred) {
      next = deferred;
      deferred = 0;
    } else if (next != pc + 4) {
      deferred = next;
      next = pc + 4;
    }
  }
}
int main(int argc, char **argv) {
  bool control = false;
  if (argc == 3) {
    if (!strcmp(argv[2], "control"))
      control = true;
    else if (!strcmp(argv[2], "no-enemy-contact"))
      omit = 0x34d0c;
    else if (!strcmp(argv[2], "no-zombie-pairs")) {
      omit = 0x34d0c;
      zombiesOnly = true;
    } else if (!strcmp(argv[2], "no-steering"))
      omit = 0x15558;
    else if (!strcmp(argv[2], "no-target-update"))
      omit = 0x4a808;
    else
      return 1;
  } else if (argc != 2)
    return 1;
  FILE *fp = fopen(argv[1], "rb");
  if (!fp || fread(ram, 1, 0x200000, fp) != 0x200000 || fgetc(fp) != EOF)
    return 1;
  fclose(fp);
  // Global pointer, private stack and room work area. The game switches
  // to scratchpad for its two actor passes.
  r[28] = 0x800988a4;
  r[29] = 0x801ff000;
  r[19] = 0x800cc1e8;
  for (n = 982; n + 3 < 7920; n += 2) {
    // Same assisted health rule as capture.lua. No controller input here.
    if (!control && n >= 3350)
      put<H>(0xcfd4e, 200);
    run(0x26364, 0x263b8); // Room triggers and script interpreter
    run(0x26540, 0x266c0); // Distance, enemy AI and player response
    if (control) {
      printf("H %u %d\n", n + 1, get<H>(0xcfd4e));
      if (n == 3828)
        break;
    }
    run(0x26778, 0x26954); // Skeletons and position history
    run(0x26998, 0x269a0); // Restore the main stack

    // The controller update services both 32-entry vibration queues.
    // Keep the motor values separate from the actor verification stream.
    r[31] = 0x80010000;
    r[4] = 0x800eaad8;
    run(0x396fc, 0x10000);
    U small = r[2];
    r[4] = 0x800eac28;
    run(0x396fc, 0x10000);
    printf("W %u %u %u\n", n, small, r[2]);
  }
  return ferror(stdout) ? 1 : 0;
}
