# Running Kendo’s shop from a single state

The [CPU and interrupt study](kendo-irq.md) supersedes the clock below.
The short commands now use the CPU model and produce one false positive.
The optional interrupt capture resolves all 26 dry starts.

The original actor experiment predicts **23 of 26 dry SUB_00 attacks** with
two false positives in bodies 5–10. The normal player gets six with
one false positive. The new path uses the original game's resident
code and data, so it remains an optional research tool.

## What runs independently

The short capture restores the v28 checkpoint and replays the opening
controller inputs. It saves 2 MiB of RAM at the sound queue entry
0x8005C5E4 on resumed update 982. This is after the last long stall
and before the four zombies disengage. PCSX stops at 984. The actor
runner needs only that one RAM image. No subsequent positions, clip
changes, random calls, effect keys, voice assignments or SPU writes
are inputs. The PC score and a clock calibrated on the first four
bodies are still needed to turn gameplay into music.

[actors.cpp](../tests/rooms/actors.cpp) interprets a narrow subset of
the retail MIPS and fixed-point geometry instructions. It executes the
game's routines directly on a private copy of RAM. It skips polygon
submission and intercepts requests at 0x8005BD6C. It has no BIOS,
interrupt scheduler or cycle-accurate CPU. It models one stationary
player route on SLUS_007.48 and does not boot the game from disc.

Each actor pass advances by two video updates.

1. The room script call at 0x800263B0 precedes actor dispatch. Leaving
   out the script when starting at 1200 first changed a zombie's
   animation at 1238.
2. The enemy loop computes X/Z distance to the player at 0x800265A4
   and stores it at actor offset 0x1F0. The zombie entry at 0x8010D2C0
   normally uses the player position. A conditional path can test
   another target before the call at 0x8010D354. Direction checks use
   12-bit angles. Steering goes through 0x80015558.
3. The actor pass updates motion, resolves contacts and advances the
   player. The collision routine at 0x80035530 clears the contact index
   at offset 0x0D and visits other active actors. The list includes a
   non-zombie actor, so filtering by the caller alone changes more than
   zombie pairs. Bites emit request 3 at 0x8010F8EC.
4. The transform pass beginning at 0x80026778 updates the skeleton and
   position history. Replacing it with a position copy caused drift
   after the first withdrawal. The runner retains these calculations
   even though it draws nothing.

The assisted route restores health to 200 from update 3350. A separate
unassisted run reproduced health 0 at 3637 and −30 at 3829, as in
the [death control](kendo-driver.md). The extended comparison is
specific to the assisted branch.

## What changes the attacks

These interventions skip individual calls in separate runs. They
measure sensitivity to the removed code, including its side effects.
Bite sound requests and dry music attacks are separate counts.

| Intervention | First bite update | Bite requests through 7916 |
|---|---:|---:|
| Intact actor path | 2320 | 26 |
| Skip 0x80034D0C for zombie pairs only | 2328 | 8 |
| Skip that call across the enemy contact loop | 2298 | 32 |
| Skip steering at 0x80015558 | 3458 | 2 |
| Skip target update at 0x8004A808 | — | 0 |

## Sound and timing

The full assisted check compares ordered actor observations, RNG calls
and requests only after writing predictions. The run covers 3,468
actor passes from 982 through 7916. Observations include X/Z position,
facing angle, player distance, contact index, action flags and animation
state. All 13,872 zombie observations,
1,318 random calls and 436 requests matched. The [queue](kendo-zombies.md)
produced 426 effect starts, including all 261 in the six later bodies.
The Swift allocator begins without the captured intro effects and
matches all 294 later music slots and previous send bits.

For each score position the clock removes the estimated effect work
and normalizes CPU entry time by update parity before taking the
four-body median. Each simultaneous effect adds 1,046 cycles. The
voice scan saves 20 cycles for a busy slot and 21 for nonzero ENVX.
A silent effect usually retains its slot for 15 updates. This distinction
applies across the effect bank. The periodic sweep can reclaim it one
update early.

The model gets 278 of 294 attack sample positions exactly right. Its
three missed dry starts are at updates 6135, 6712 and 7433. The two
false positives are at 3622 and 6547. Feeding the measured key-on clock
to the same predicted owners resolves all five. The remaining problem
on this route is CPU timing.

| Bodies 5–10, one alignment over 71.990 seconds | Stereo cosine | Relative RMS error |
|---|---:|---:|
| Normal player | 0.991210 | 0.133026 |
| Single-state prediction | 0.998708 | 0.050869 |
| Measured timing and sends | 0.999866 | 0.016351 |

These are repeat measurements of the same route. They do not establish
accuracy for different player movement or original hardware.

## Reproduce locally

Follow the [emulator setup](window-trace.md), set
`RE2PLAY_TEST_BGM_DIR` to the PC BGM directory and use a C++20-capable
Clang. The short path below needs no long capture. The temporary raw
RAM image is discarded automatically.

```sh
work="$(mktemp -d)"
RE2PLAY_ACTOR_DIR="$work/model" python3 -B tests/rooms/capture.py
RE2PLAY_ACTOR_DIR="$work/model" RE2PLAY_COMPARE_DIR="$work/render" \
  swift test -c release --filter SPUComparisonTests
RE2PLAY_KENDO_TRACE="$work/render/predicted.txt" \
  "$HOME/Applications/RE2PLAY.app/Contents/MacOS/RE2PLAY"
```

Choose **Full Studio → Room Mixer → R101-41C0 → Live Scenes → Replay
trace**. The existing replay reader accepts the generated predictions.
Column five is −1 because no snapshot answer was supplied. Normal
launches retain the stock model.

For validation run the [full comparison](kendo-driver.md#reproduce-locally)
with `RE2PLAY_ACTOR_DIR="$work/reference"` added to the Swift command.
Include `"$work/render/actors.raw"` in the scorer inputs. That capture
also checks the interventions, ordered events and clock calibration.
Keep all game data, generated playback files and recordings local.
