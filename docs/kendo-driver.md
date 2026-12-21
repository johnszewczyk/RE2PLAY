# Why Kendo’s music stops

The player dies. On US Dual Shock disc 1, resuming the v28 frame 1200
checkpoint and leaving the controls alone after update 525 eventually
lets the enemies kill the player. The same SUB_00 sequence continues
through ten complete bodies when the player survives.

| Resumed update | Unassisted run |
|---:|---|
| 3361 | 20 HP remaining |
| 3637 | Damage would put health at −10. The game writes 0 and sets flag 0x1000 |
| 3829 | Another hit leaves health at −30 |
| 3852 | The game issues three sequence stops |
| 3853 | SUB_00 handle changes from 1 to 2. Voice volumes go to zero and key-off mask 0x297FE3 is written |

The health store at 0x8004025C targets 0x800CFD4E. The guard at
0x80040284–0x800402B8 explains why zero alone did not stop playback.
The calls with return addresses 0x80190444, 0x8019044C and 0x80190454
pass 0x02000000, 0x12000000 and 0x22000000 to 0x8005B6F0.
The upper nibble selects the handle and the next selects operation 2.
The stop path calls 0x8007F018 and 0x8007EAF8 and stores state 2 at
0x8005B970. This is separate from the [90-update room fade](window-trace.md).

In an isolated emulator replay the harness restored health to 200 at
every VSync from update 3350. Enemies continued hitting the player.
The SUB_00 handle stayed at 1 through update 7950, just into body 11.
The experiment changes transient emulator RAM only. It leaves the disc,
saved checkpoint, enemy flags and retail audio code intact.

## Timing and reverb

A body spans 720 updates × 263 lines × 2146 cycles, or **529123.125
samples** at 768 cycles per sample. The [player](../Sources/RE2PLAY/KendoDriver.swift)
uses the first four bodies to estimate the CPU cycle of each attack,
then advances in cycles. It quantizes each key-on to the even sample
boundary used by the renderer. The two held voices keep their decoder
and envelope state and carry the fractional loop duration into their bends.

All 294 attacks on bodies 5–10 requested reverb. The driver wrote key-on
at 0x80079598 and the send mask at 0x80081CC0 **130 cycles later**.
If a sample boundary falls between the writes, PCSX-Redux starts the
voice with the old bit for that physical slot. Otherwise it uses the new
bit. The prediction uses the previous update’s mask and the allocated
slot. Field 25 of each voice one update later is an independent check.
The interpreter hooks precede the stores. Adding three cycles to each
hook time for this comparison fits the ten bodies. Other nearby offsets
also fit these data. This does not establish the precise hardware delay.

**Standalone playback in 1.0.19** predicts all six later downbeats and 256 of
294 attack samples exactly. Repeating body four got 115. Without the
game’s sound effects the old slot bit is uncertain. The fallback assumes
wet unless all four earlier allocations had a clear bit. It got 268 of
294 sends right, including only 1 of 26 dry starts, with 1 false dry.
This conservative rule was selected after comparing alternatives on
this run. The later bodies are calibration evidence for that choice.

**With a local trace** the player instead consumes key-on cycles, mask
write cycles and the previous and requested bits. The latch rule
matched all 294 snapshots, including the 26 dry starts. The player
ignores the snapshot answer column. Measured timing is an input in this
mode. After the last supplied body, prediction resumes. Both modes
reuse the fourth body’s per-note envelopes, releases and bend shapes.
Later pitch writes and effect allocations remain sources of error.

## Stereo comparison in 1.0.19

See [voice competition](kendo-competition.md) for the newer standalone model.

| Body | Fixed fourth body | Standalone clock | Local trace |
|---:|---:|---:|---:|
| 5 | 0.990441 | 0.991599 | 0.999989 |
| 6 | 0.988031 | 0.991514 | 0.999962 |
| 7 | 0.983812 | 0.988785 | 0.999922 |
| 8 | 0.983327 | 0.987047 | 0.999843 |
| 9 | 0.982350 | 0.988887 | 0.999772 |
| 10 | 0.983962 | 0.991204 | 0.999707 |
| All six | 0.985321 | 0.989836 | 0.999866 |

These are stereo waveform cosines over the health-assisted route.
The [scorer](../tests/rooms/shop_score.py) removed 52230 frames of SDL
padding, aligned on the first second of body five and used one offset
of 29223 samples for the entire 71.99 seconds. This avoids earlier
recording stalls. The [shorter run](shop-phase.md) has different
gameplay, a partial fifth pass and a stereo difference metric.

## Reproduce locally

Use the [same prerequisites](shop-phase.md) and run from the repository
root. Allow several GB of free disk space. Keep the system idle during
audio capture. The harness runs the control, the instrumented branch
and a separate audio pass. It checks health and handles and reads the
SPU snapshots before temporary files are removed.

```sh
work="$(mktemp -d)"
RE2PLAY_DRIVER_DIR="$work/reference" python3 -B tests/rooms/capture.py
RE2PLAY_DRIVER_DIR="$work/reference" RE2PLAY_COMPARE_DIR="$work/render" \
  swift test -c release --filter SPUComparisonTests
python3 -B tests/rooms/shop_score.py "$work/reference/driver.raw" \
  "$work/render/observed.raw" "$work/render/fixed.raw" "$work/render/dynamic.raw"
```

To hear the local trace, quit the app and run the executable with the
optional file for this session. Select **Full Studio → Room Mixer →
R101-41C0 → Live Scenes → Replay trace**. Launch normally to use the
standalone clock.

```sh
RE2PLAY_KENDO_TRACE="$work/reference/attacks.txt" \
  "$HOME/Applications/RE2PLAY.app/Contents/MacOS/RE2PLAY"
```
