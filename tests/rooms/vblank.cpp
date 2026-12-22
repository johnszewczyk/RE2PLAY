// Streaming instruction accounting for the pinned Redux interpreter.
// The 32-byte CPU records contain instructions and operands, no clock.
// Never reset the clock or align the stream at a host callback boundary.
#include <algorithm>
#include <cstdint>
#include <cstdio>

namespace {
using U = uint32_t;
using T = int64_t;
struct Op {
  U pc, code, rs, rt, rd, hilo, cop, mem;
};
static_assert(sizeof(Op) == 32);

struct Clock {
  T cycle = 0, md = 0, gte = 0;

  void step(const Op &o) {
    U op = o.code >> 26, f = o.code & 63, r = (o.code >> 21) & 31;
    cycle += 2;
    if ((o.pc & 0xffc00000) == 0xbfc00000) cycle += 20;
    if (!op) {
      // MFHI/MFLO interlock, MTHI/MTLO cancel. MULT latency depends on rs.
      if (f == 16 || f == 18) cycle = std::max(cycle, md);
      if (f == 17 || f == 19) md = 0;
      if (f == 24 || f == 25) {
        U v = f == 24 && int32_t(o.rs) < 0 ? ~o.rs : o.rs;
        md = cycle + 2 + (v < 2048 ? 6 : v < 1048576 ? 9 : 13);
      }
      if (f == 26 || f == 27) md = cycle + 38;
    }
    // New GTE commands and reads stall. Writes to GTE registers do not.
    if ((op == 18 && (r >= 16 || r == 0 || r == 2)) || op == 58)
      cycle = std::max(cycle, gte);
    if (op == 18 && r >= 16) {
      static constexpr int latency[64] = {
          0,15,0,0,0,0,8,0,0,0,0,0,6,0,0,0,
          8,8,8,19,13,0,44,0,0,0,0,17,11,0,14,0,
          30,0,0,0,0,0,0,0,5,8,17,0,0,5,6,0,
          23,0,0,0,0,0,0,0,0,0,0,0,0,5,5,39};
      gte = cycle + 2 + latency[f];
    }
    if (op >= 32) ++cycle;
    if (op == 42 || op == 46) ++cycle; // SWL/SWR read-modify-write
  }
};

// Redux polls after the delay slot of a taken branch. Resolve the branch
// from its original operands, before seeing the following instruction.
U target(const Op &b) {
  bool taken;
  switch (b.code >> 26) {
  case 0: return (b.code & 62) == 8 ? b.rs : 0;
  case 1: taken = (int32_t(b.rs) >= 0) == bool(b.code & 65536); break;
  case 2: case 3: return ((b.pc + 4) & 0xf0000000) | ((b.code & 0x3ffffff) << 2);
  case 4: taken = b.rs == b.rt; break;
  case 5: taken = b.rs != b.rt; break;
  case 6: taken = int32_t(b.rs) <= 0; break;
  case 7: taken = int32_t(b.rs) > 0; break;
  default: return 0;
  }
  return taken ? b.pc + 4 + 4 * int16_t(b.code) : 0;
}

struct Scan {
  Clock clock;
  Op prior{};
  T deadline = 0, blank = 0, entry = 0;
  U status = 0, mask = 0, first = 0, epc = 0;
  int frame = 981;
  bool expectVector = false;
  FILE *out = nullptr, *stores = nullptr;

  bool step(const Op &o) {
    if (expectVector && o.pc != 0x80000080) {
      // Redux defers an IRQ at a COP2 command until the next branch
      // poll. Verify the predicted PC and opcode before allowing it.
      if (o.pc != epc || (o.code & 0xfe000000) != 0x4a000000) return false;
      epc = 0;
    }
    expectVector = false;
    if (o.pc == 0x80000080)
      status = (status & ~63u) | ((status << 2) & 63);
    if ((o.code & 0xffe0ffff) == 0x40806000) status = o.rt; // MTC0 Status
    if (o.code == 0x42000010) status = (status & ~15u) | ((status >> 2) & 15);
    U op = o.code >> 26;
    if ((op == 41 || op == 43) &&
        ((o.rs + int16_t(o.code)) & 0x1fffffff) == 0x1f801074) mask = o.rt;

    if (first && o.pc == 0x800862f8) {
      if (!epc || fprintf(out, "%d %lld %x %lld %x %lld\n", frame, blank, first,
                          entry, epc, clock.cycle) < 0) return false;
      first = epc = 0;
    }
    if (stores && op == 41) {
      U address = (o.rs + int16_t(o.code)) & 0x1fffffff;
      if (address >= 0x1f801c00 && address < 0x1f801e00)
        if (fprintf(stores, "%d %lld %x %x %x\n", frame, clock.cycle,
                    o.pc, address - 0x1f801c00, o.rt & 65535) < 0) return false;
    }
    clock.step(o);
    if (clock.cycle >= deadline || (first && !epc)) {
      if (U pc = target(prior)) {
        if (clock.cycle >= deadline) {
          if (first) return false;
          ++frame;
          first = pc;
          blank = clock.cycle;
          deadline += 263 * 2146;
        }
        // RFE can re-enable delivery after a nested exception.
        if ((status & 0x401) == 0x401 && (mask & 1)) {
          entry = clock.cycle;
          epc = pc;
          expectVector = true;
        }
      }
    }
    prior = o;
    return true;
  }
};
Scan scan;
} // namespace

extern "C" int beginClock(double cycle, double line, U status, U mask) {
  scan.clock.cycle = T(cycle);
  scan.deadline = T(line) + 263 * 2146;
  scan.status = status;
  scan.mask = mask;
  scan.out = fopen("cpu.txt", "w");
  if (!scan.out) return 0;
  setvbuf(scan.out, nullptr, _IOLBF, 0);
  return 1;
}

extern "C" int countOps(const Op *ops, int count) {
  for (int i = 0; i < count; ++i)
    if (!scan.step(ops[i])) return 0;
  return 1;
}

extern "C" int beginScore() {
  scan.frame = 0;
  scan.stores = fopen("stores.txt", "w");
  if (!scan.stores) return 0;
  setvbuf(scan.stores, nullptr, _IOLBF, 0);
  return 1;
}
