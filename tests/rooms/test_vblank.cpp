// Standalone synthetic checks. No disc, BIOS, or emulator required.
#include "vblank.cpp"
#include <cassert>

static Op instruction(U code, U rs = 0, U rt = 0) {
  return {0x80010000, code, rs, rt, 0, 0, 0, 0};
}

int main() {
  Clock c;
  c.step(instruction(0x18, 0xffffffff)); // MULT by a short signed operand
  c.step(instruction(0x12));             // MFLO waits for the product
  assert(c.cycle == 10);
  c.step(instruction(0x4a000001));       // RTPS
  c.step(instruction(0x48800000));       // MTC2 does not wait
  assert(c.cycle == 14);
  c.step(instruction(0xe8000000));       // SWC2 waits, then writes
  assert(c.cycle == 30);
  c.step(instruction(0xa8000000));       // SWL
  assert(c.cycle == 34);
  c.step(Op{0xbfc06de4, 0, 0, 0, 0, 0, 0, 0});
  assert(c.cycle == 56);

  assert(target(instruction(0x1422ffff, 1, 1)) == 0);
  assert(target(instruction(0x1422ffff, 1, 0)) == 0x80010000);
  assert(target(instruction(0x03e00008, 0x1234)) == 0x1234);

  Scan s;
  s.deadline = 3;
  s.status = 0x404; // IRQ disabled until RFE
  s.mask = 1;
  assert(s.step(instruction(0x10000002)));
  assert(!s.first);
  assert(s.step(instruction(0)));
  assert(s.blank == 4 && s.first == 0x8001000c && !s.epc);
  assert(s.step(instruction(0x03e00008, 0xbfc01234)));
  assert(s.step(instruction(0x42000010)));
  assert(s.entry == 8 && s.epc == 0xbfc01234 && s.expectVector);
  Scan gte = s;
  assert(gte.step(Op{0xbfc01234, 0x4a000001, 0, 0, 0, 0, 0, 0}));
  assert(!gte.epc && gte.first && !gte.expectVector);
  assert(gte.step(instruction(0x10000002)));
  assert(gte.step(instruction(0)));
  assert(gte.epc == 0x8001000c && gte.expectVector);
  Scan bad = s;
  assert(!bad.step(instruction(0)));
  assert(s.step(Op{0x80000080, 0, 0, 0, 0, 0, 0, 0}));
  assert(!s.expectVector && !(s.status & 1));
}
