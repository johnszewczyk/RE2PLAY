// Optional compiler for untimed route workloads. Use the instruction cost
// model and branch decoder only. No scanline, interrupt or sound timestamps.
#include "vblank.cpp"

namespace {
struct Work {
  T instructions = 0, rom = 0, accesses = 0, stalls = 0;
  Work operator-(const Work &b) const {
    return {instructions - b.instructions, rom - b.rom,
            accesses - b.accesses, stalls - b.stalls};
  }
  bool operator==(const Work &b) const {
    return instructions == b.instructions && rom == b.rom &&
           accesses == b.accesses && stalls == b.stalls;
  }
  void write(FILE *out) const {
    fprintf(out, " %lld %lld %lld %lld", instructions, rom, accesses, stalls);
  }
};
struct Poll {
  Work work;
  U target, flags;
};

struct Compiler {
  Clock cost;
  Op prior{};
  Work total, previous, vector, dispatch;
  U status = 0, mask = 0, pending = 0;
  static constexpr int capacity = 65536;
  Poll ring[capacity]{};
  int next = 0, end = 0, start = 0;
  bool armed = false;
  FILE *out = nullptr;

  const Poll &at(int i) const { return ring[i % capacity]; }
  Work block(int i) const { return at(i).work - at(i-1).work; }
  bool same(int i, int j) const {
    return at(i).target == at(j).target && at(i).flags == at(j).flags &&
           block(i) == block(j);
  }
  bool emit() {
    if (end <= start || next - end > capacity - 128 ||
        !(at(end-1).work == vector)) return false;
    const int earliest = std::max(start, next - capacity);
    // Discard the iteration count for repeated interruptible loops. Back
    // up to the first identical block and emit just one trip around.
    int first = std::max(earliest, end - 32), count = end - first;
    bool loop = false;
    for (int p = 1; p <= 8 && end - earliest > p * 3; ++p) {
      int i = end - 1;
      while (i - p > earliest && at(i).flags == 1 && same(i, i-p)) --i;
      if (end - 1 - i >= 2*p) {
        first = i + 1 - p;
        count = p;
        loop = true;
        break;
      }
    }
    Work base = first == start ? previous : at(first-1).work;
    fprintf(out, "%d", loop ? -count : count);
    (base - previous).write(out);
    (dispatch - vector).write(out);
    (total - dispatch).write(out);
    for (int i = first; i < first + count; ++i) {
      fprintf(out, " %u", at(i).flags);
      (at(i).work - (i == first ? base : at(i-1).work)).write(out);
    }
    previous = total;
    start = next;
    return fprintf(out, "\n") > 0;
  }

  bool step(const Op &o) {
    if (pending) {
      U flags = (status & 0x401) == 0x401 && (mask & 1) ? 1 : 0;
      if ((o.code & 0xfe000000) == 0x4a000000) flags |= 2;
      ring[next++ % capacity] = {total, pending, flags};
    }
    if (o.pc == 0x80000080) {
      vector = total;
      end = next;
      status = (status & ~63u) | ((status << 2) & 63);
    }
    if (o.pc == 0x800862f8) { dispatch = total; armed = true; }
    if (armed && o.pc == 0x8007d720) {
      armed = false;
      if (!emit()) return false;
    }
    if ((o.code & 0xffe0ffff) == 0x40806000) status = o.rt;
    if (o.code == 0x42000010) status = (status & ~15u) | ((status >> 2) & 15);
    U op = o.code >> 26;
    if ((op == 41 || op == 43) &&
        ((o.rs + int16_t(o.code)) & 0x1fffffff) == 0x1f801074) mask = o.rt;
    const T before = cost.cycle;
    cost.step(o);
    const int rom = (o.pc & 0xffc00000) == 0xbfc00000;
    const int accesses = (op >= 32) + (op == 42 || op == 46);
    ++total.instructions;
    total.rom += rom;
    total.accesses += accesses;
    total.stalls += cost.cycle - before - 2 - 20*rom - accesses;
    pending = target(prior);
    prior = o;
    return true;
  }
};
Compiler compiler;
} // namespace

extern "C" int beginWork(U status, U mask) {
  compiler.status = status;
  compiler.mask = mask;
  compiler.out = fopen("work.txt", "w");
  if (!compiler.out) return 0;
  setvbuf(compiler.out, nullptr, _IOLBF, 0);
  return 1;
}
extern "C" int addWork(const Op *ops, int count) {
  for (int i = 0; i < count; ++i)
    if (!compiler.step(ops[i])) return 0;
  return 1;
}
