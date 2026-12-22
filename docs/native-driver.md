# Live Scenes sound driver

In RE2PLAY 1.0.23 choose **Full Studio → Room Mixer → Live Scenes → Replay trace**.
Use R100-0B01 with **Include SUB_01** checked, or R101-41C0 for Kendo.
The player prepares both scores from your PC files. No emulator, save
state, exported schedule or special launch command is needed.

## What matched

The test feeds the normal replay targets through SceneBus in blocks of
1,021 frames and compares signed 16-bit stereo at 44.1 kHz with the
[isolated music reference hashes](room-score.md). It covers the source
before output gain, EQ, resampling or device processing.

| Replay | Stereo frames | Different frames |
|---|---:|---:|
| Street, MAIN0B and SUB_01 | 635,040 | 0 |
| Kendo, MAIN01 tail plus SUB_00 | 5,467,606 | 0 |
| Kendo with SUB_00 sends disabled | 5,467,606 | 0 |

The street window is the first 14.4 seconds. The shop window starts at
the first SUB_00 attack (frame 352,800) and ends just before frame
5,820,406. The intro and ten bodies include 534 attacks and 42 dry
starts, 26 of them in bodies 5–10. Disabling SUB_00 sends still lets
the preceding MAIN01 reverb decay. The UI finishes its camera sequence
at update 394 or 1680. Audio keeps the same replay ID through that last
camera and pause/resume so the effect history survives.

The target is the pinned PCSX-Redux interpreter running SLUS_007.48.
The shop route restores health from update 3350 to keep the cue playing.
No claim extends to other movement, later loops, original hardware,
the full game mix, the library renderer or FLAC export.

## What the player computes

[SceneDriver](../Sources/RE2PLAY/SceneDriver.swift) first reads the PC
score on a nominal 60 Hz grid. It expands the shop's 720-update body,
advances held voices, and interleaves sound effects with both music
layers in the street. Effects influence timing without entering the
audio mix. Simultaneous requests retain their order.

The sweep tracks 22 ordinary slots. A voice can fall silent before the
driver reclaims its slot. The occupancy test uses current and previous
starts and a rolling 16-entry activity mask with one position skipped.
The reserved bank-4 effects cost time outside that sweep. They also
trigger five overlapping controller vibration pulses.

For these two routes the modeled flush takes 5,428 cycles minus 21 per
live voice, plus 20 per idle slot, 779 per continuing pitch write and
1,046 per start. Each update advances 263 × 2,146 cycles. The release
write precedes key-on by 87 cycles. The send mask arrives 130 cycles
later. If that crosses a 768-cycle service boundary, the attack inherits
its slot's previous send bit. Key-ons use even sample boundaries. The
driver walks the flush backwards to date pitch writes in voice order.

With the full entry phases, comparison against the separate
[game execution](room-score.md) agreed on all 214 street and 534 shop
music slot assignments and sends, 138 and 301 attack groups, 2,471
pitch writes and 8,302 release boundaries. Many updates have no musical
release. Matching service samples does not establish every CPU cycle.

## What still depends on the route

[DriverRoute](../Sources/RE2PLAY/DriverRoute.swift) contains inputs for
two specific runs. Street delay memory is encoded as alternating runs
of −1 and zero, advanced 45 samples. The shop keeps the existing
[MAIN01 lead-in](shop-phase.md), including its timed starts and mutes.
Initial slot lifetimes, send masks, effect durations, tail rules and
the nominal interrupt phases are specific to these scenes.

Effect requests are stored as update and bank/program/key pairs. The
street, shop opening and reserved effects come from game allocations.
The later 426 ordinary shop effects come from the [actor simulation](kendo-vblank.md).
The player does not run the game's AI or firmware.

A fixed entry phase with parity and vibration adjustments still misses
sample boundaries. These are comparisons with that phase alone, keeping
the other route inputs unchanged. Cosine uses the whole stereo vector
without alignment or gain fitting.

| Without entry corrections | Changed stereo frames | Peak absolute error | Cosine |
|---|---:|---:|---:|
| Street | 284,399 | 4,058 | 0.994087 |
| Kendo | 5,350,484 | 7,396 | 0.997224 |
| Kendo, SUB_00 sends disabled | 4,851,606 | 5,629 | 0.999899 |

The phase error changes three street attack groups and five shop groups,
seven and eight send decisions, and 47 shop pitch writes. A one-sample
bend error can shift a sustained voice for many seconds.

The shipped profile keeps **12 street and 52 shop entry corrections**
in CPU cycles. They are measured at 0x8007D720 before the sound driver
flush. The selection test keeps an update only if it changes a music
attack, relevant release, pitch write or send. It never fits to audio.
Runtime playback is independent of Redux. Predicting all interrupt
delays from the room state alone remains open.

## Reproduce

Set RE2PLAY_TEST_BGM_DIR to the verified PC BGM directory. This check
requires only the PC scores and banks.

```sh
swift test -c release --filter NativeDriverTests/testNormalPlayback
node tests/scenes.test.cjs
```

To audit the phase corrections, use the [private replay prerequisites](kendo-vblank.md#reproduce-locally).
Keep all generated data outside the repository.

```sh
work="$(mktemp -d)"
RE2PLAY_PHASE_DIR="$work/phase" python3 -B tests/rooms/capture.py
RE2PLAY_PHASE_DIR="$work/phase" swift test -c release --filter NativeDriverTests
```

The optional test compares the regenerated corrections with the shipped
tables. It writes entry differences (.irq), full predictions (.plan)
and both sets of stereo renders (.s16) in the private phase directory.

For a separate check of every modeled service boundary and voice,
generate the two [single-state runs](room-score.md#reproduction) in
the same work directory. Compare their CPU-derived predictions with
the full-phase Swift plans. Sorting only normalizes row order.

```sh
for room in street shop; do
  LC_ALL=C sort "$work/$room/reference.plan" > "$work/game"
  LC_ALL=C sort "$work/phase/$room.plan" > "$work/player"
  diff -u "$work/game" "$work/player" || exit 1
done
```
