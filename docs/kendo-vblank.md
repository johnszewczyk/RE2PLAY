# Kendo’s shop from one machine checkpoint

The [single-state study](room-score.md) removes the four-loop Kendo calibration and checks a second room with two music layers.

The [sample-level study](kendo-pcm.md) extends these predictions to
pitch writes and releases and compares the resulting PCM with Redux.

The health-assisted SLUS_007.48 replay predicts **26 of 26 dry starts
with zero false positives** in bodies 5–10 of SUB_00. All 294 key-on
cycles agree with the separate register capture. The computed render
matches the measured-timing render byte for byte.

| Input after the opening route | Exact attack samples | Dry hits | False dry |
|---|---:|---:|---:|
| 2 MiB actor seed and typical interrupt phase | 290/294 | 23 | 1 |
| Actor seed and measured dispatch times | 294/294 | 26 | 0 |
| Full machine checkpoint and CPU re-execution | 294/294 | 26 | 0 |

The third run needs the same game, BIOS, PC score, health intervention
and pinned PCSX-Redux interpreter. It starts from one checkpoint taken
at update 981, with the controller neutral thereafter. The checkpoint
includes CPU registers, timer phase and device state. The 2 MiB actor
snapshot by itself lacks these. This is an offline experiment. Normal
playback is unchanged.

## What the experiment predicts

The [harness](../tests/rooms/vblank.py) starts a fresh process from
the checkpoint. Moving the checkpoint back from 982 to 981 lets the
first restored branch finish before the actor seed is needed. Restoring
at 982 shifted the first dispatch by 19 cycles. With the earlier start
the actor seed at 982 passes the same SHA-256 check as the uninterrupted
run. It is generated inside the run.

Redux supplies the executed instructions and operands as it runs the
whole game. The [counter](../tests/rooms/vblank.cpp) processes them in
memory without timestamps. It never resets its clock between batches.
No saved instruction trace, interrupt timestamps, key-on timestamps,
SPU snapshots or per-attack answers are supplied to the prediction.
The instruction stream still includes the game's sound code and
exception paths. Redux determines control flow and device behavior.
This does not establish a standalone CPU implementation or hardware
accuracy.

* Each instruction costs two cycles with a 20-cycle ROM surcharge.
  Memory accesses, unaligned stores, multiply/divide interlocks and
  geometry engine stalls add work.
* Timer 3 provides the initial line boundary. Each VBlank deadline
  advances by 263 × 2,146 cycles. The model resolves taken branches
  from operands and checks the deadline after the delay slot.
* The predicted branch target gives the PC at the VBlank poll. CP0
  Status, exception nesting, RFE and the interrupt mask determine
  when the vector can run. The model checks the next opcode's address
  against the expected vector and fails on unexpected deferral.
* The counter follows OpenBIOS execution up to game dispatch at
  0x800862F8. The [sound scheduler](kendo-irq.md) predicts subsequent
  work from the simulated voice pool. The first computed dispatch,
  projected back to update 480, selects the intro service boundary.
  The existing calibrated intro, score and SPU latch rule still apply.

## What changed at the last three updates

A separate uninterrupted run checked the VBlank PC and cycle, exception
PC (EPC), vector entry cycle and dispatch cycle. **All 6,938 updates
matched**, covering 982 through 7919 inclusive. Of these, 6,897 entered
immediately and 41 waited 130–455 cycles. Every delayed case reached
VBlank inside the OpenBIOS exception or syscall handler and took the
interrupt at 0xBFC06DE4 in `changeThread`, after return from exception.
That instruction is `jr $ra`, immediately following the `syscall` at
0xBFC06DE0. At update 5407 the poll happened on `andi $v0, $v0, 0x3c`
in the earlier exception handler. The return address makes the
distinction between the two PCs visible.

| Update | VBlank PC | Cycles past deadline | Wait | EPC | Vector to dispatch | Send phase |
|---|---|---:|---:|---|---:|---|
| 5085 | 80077E84 | 2 | 0 | 80077E84 | 17,135 | 624 → 645 |
| 5407 | 00002670 | 6 | 409 | BFC06DE4 | 17,159 | 670 → 307 |
| 6712 | 8008605C | 14 | 0 | 8008605C | 17,158 | 635 → 639 |

The last column compares the RAM-only estimate with CPU execution,
modulo 768. With a dry previous owner, phases 638–767 latch dry.
The first change recovers two notes in one chord. The second eliminates
a false dry start. Four cycles decide the third. Only the second case
needed interrupt deferral.

The waveform comparison here checks equality between two RE2PLAY
renders. The [previous isolated emulator comparison](kendo-irq.md)
scored 0.999866 stereo cosine over 71.99 seconds for that same timing.
The remaining synthesis difference is outside this timing result.

## Reproduce locally

Use the [actor prerequisites](kendo-actors.md#reproduce-locally). Run
from the project root with the PC BGM directory configured. Keep all
game data, snapshots and outputs private. The temporary checkpoint and
compiled library are removed automatically.

```sh
work="$(mktemp -d)"
python3 -B tests/rooms/test_vblank.py
clang++ -std=c++17 tests/rooms/test_vblank.cpp -o "$work/check"
"$work/check"
RE2PLAY_CPU_DIR="$work/model" python3 -B tests/rooms/capture.py
RE2PLAY_CPU_DIR="$work/model" RE2PLAY_COMPARE_DIR="$work/render" \
  swift test -c release --filter SPUComparisonTests
```

The model writes `cpu.txt` with the update, VBlank cycle, PC in hex,
vector cycle, EPC in hex and dispatch cycle. The Swift test consumes
the projected pairs in `cpu-clock.txt`. Its replay file is
`$work/render/cpu-predicted.txt`. Use the
[replay instructions](kendo-actors.md#reproduce-locally) with this file.

For independent timing and waveform checks, run the following afterwards.

```sh
RE2PLAY_VERIFY_CPU_DIR="$work/model" python3 -B tests/rooms/capture.py
RE2PLAY_DRIVER_DIR="$work/reference" python3 -B tests/rooms/capture.py
RE2PLAY_CPU_DIR="$work/model" RE2PLAY_DRIVER_DIR="$work/reference" \
  RE2PLAY_COMPARE_DIR="$work/render" swift test -c release --filter SPUComparisonTests
cmp "$work/render/cpu.raw" "$work/render/observed.raw"
```
