# Kendo’s shop interrupt timing

The [full checkpoint experiment](kendo-vblank.md) now reproduces these
results without supplying measured interrupt times.

On the health-assisted SLUS_007.48 route, the driver model predicts
**all 294 key-on cycles and all 26 dry starts** in bodies 5–10 when
given the first game interrupt dispatch time per update. That capture
has no sound hooks. Without the dispatch log, the model gets 23 dry
starts with one false positive. Both runs use the same PC score and
[room simulation](kendo-actors.md).

| Input | Exact attack samples | Dry hits | False dry | Stereo cosine | Relative RMS error |
|---|---:|---:|---:|---:|---:|
| Normal player | 256 | 6 | 1 | 0.991210 | 0.133026 |
| Earlier actor clock | 278 | 23 | 2 | 0.998708 | 0.050869 |
| Single state with CPU model | 290 | 23 | 1 | 0.999322 | 0.036828 |
| Same state plus interrupt times | 294 | 26 | 0 | 0.999866 | 0.016351 |

The earlier actor row comes from the previous recording. The other rows
use a fresh music-only recording and one alignment for all 71.990 seconds
of the six bodies. The scorer removed 2,836 SDL padding frames and used
an offset of 24,297 samples. The interrupt-driven render and the render
using measured key-ons were byte-identical. The remaining 1.64% relative
RMS error is against PCSX-Redux audio.

## From VBlank to the SPU

The interpreter charges two cycles per instruction plus one per data
access. The interval from the first dispatch at 0x800862F8 to 0x8007D720
is 502 cycles at update 480 and throughout the scored section. Intermediate
PCs are 0x8007D690, 0x8008B2FC and 0x8007D6AC. The four intervals are
112, 63, 316 and 11 cycles. Earlier stalls preclude a general rule.

The [scheduler](../tests/RE2PLAYTests/KendoScheduler.swift) counts the
following work from 0x8007D720 through the key-on store hook.

| Destination | Increment in cycles |
|---|---:|
| 0x80081F28 | 55 |
| 0x80082050 | 1,878 − 21 per nonzero ENVX |
| 0x80082158 | 1,320 + 20 per clear slot |
| 0x800822B0 | 2,036 + 779 per pitch-only write + 1,046 per full start |
| 0x80079598 | 139 |

With diagnostic counters, this accounts for every cycle in 7,470
updates starting at 480. Prediction reconstructs the counters. The
22-slot scan tests silence across 15 entries of a 16-update ring,
skipping the entry with update number 5 modulo 16. Both current and
previous starts block cleanup. A released slot still gets pitch writes
for programs 9 and 10 until reassignment. The bend offsets, envelope
lifetimes, sustained slots and intro workload are specific to this cue.

The initial four starts, 11 live envelopes and seven clear slots cost
9,521 cycles. Adding that cost and 502 to dispatch 480 and rounding down
to a multiple of 1,536 gives the service origin. For the short run the
driver entry phase relative to that origin advances by 564,398 cycles
per update, with even and odd offsets of −8,695 and −8,694. These are
median phases from dispatches in the first four bodies. Neither path
reads key-on times to schedule the six later bodies. The existing player
still uses its calibrated intro and first four bodies, and checks replay
files against its normal timing range.

The short run also executes 0x800396FC for the two vibration queues.
The firmware usually takes 53 extra cycles while either motor is on,
73 on activation and −20 on release relative to idle. The model uses
the last even update at or before three updates ago. These offsets and
the three-cycle SPU hook adjustment are interpreter calibrations.

## The five original errors

With a dry previous owner, a start remains dry when the 130-cycle
gap before the send mask write crosses a 768-cycle service boundary.
The table shows (key-on cycle + 3) modulo 768. Phases 638–767 are dry.

| Update | Earlier phase | Single state | With dispatch | Snapshot |
|---|---:|---:|---:|---|
| 3622 | 738 | 3 | 6 | Wet |
| 6135 | 17 | 765 | 765 | Dry |
| 6547 | 648 | 628 | 247 | Wet |
| 6712 | 582 | 635 | 639 | Dry |
| 7433 | 575 | 648 | 643 | Dry |

Motor activity explains the wrap at 3622 and activation changes the
decision at 7433. At 6135 one fewer cleanup costs 20 fewer cycles.
At 6547 VBlank arrived at firmware PC 0x1DDC with a 206-cycle wait
for interrupt entry. The short model gets the send right despite
missing the large phase shift.

The short run still misses 6712 by four cycles and introduces two
new problem updates. At 5085 a 21-cycle difference moves both notes
from phase 624 to 645. At 5407 a 409-cycle interrupt wait at PC
0x2670 contributes to a shift from 670 to 307. Predicting the
interrupted instruction and firmware path remains open. These repeated
runs test one route under one interpreter, with no hardware validation.

## Reproduce

Follow the [actor prerequisites](kendo-actors.md#reproduce-locally).
Use fresh output directories. The first command saves a private room
seed temporarily and logs health and interrupt dispatch only. Omit
RE2PLAY_IRQ for the short run that stops at 984.

```sh
work="$(mktemp -d)"
RE2PLAY_ACTOR_DIR="$work/model" RE2PLAY_IRQ=1 python3 -B tests/rooms/capture.py
RE2PLAY_ACTOR_DIR="$work/model" RE2PLAY_COMPARE_DIR="$work/render" \
  swift test -c release --filter SPUComparisonTests
```

The short prediction is in `predicted.txt`. With interrupts the render
directory also contains `irq-predicted.txt`. Either works with the
[replay launcher](kendo-actors.md#reproduce-locally). To check the
predictions against separate instrumented and isolated audio passes, run

```sh
RE2PLAY_DRIVER_DIR="$work/reference" python3 -B tests/rooms/capture.py
RE2PLAY_DRIVER_DIR="$work/reference" RE2PLAY_ACTOR_DIR="$work/model" \
  RE2PLAY_COMPARE_DIR="$work/render" swift test -c release --filter SPUComparisonTests
python3 -B tests/rooms/shop_score.py "$work/reference/driver.raw" \
  "$work/render/observed.raw" "$work/render/dynamic.raw" \
  "$work/render/actors.raw" "$work/render/irq.raw"
cmp "$work/render/observed.raw" "$work/render/irq.raw"
```

Keep captures, game data and generated replay files local.
