# Live Scenes

Open **Full Studio → Room Mixer** and choose **R100-0B01**, **R101-41C0**
or **R102-00FF**. Click **Live Scenes** to stop normal playback and prepare
the three rooms. This requires verified MAIN0B, SUB_01, MAIN01, SUB_00 and
MAIN00 files. The scene player uses its own [SPU mix](spu.md) and volume control.
Closing it stops audio and leaves the static mixes intact.
The [native sound driver](native-driver.md) reproduces the reference street and gun shop music without running an emulator. The music continues after the last camera change.

- **Replay trace** in 100 or 101 follows the [measured street and gun shop transitions](window-trace.md).
- **Start tour** plays the opening route from the street. Pause freezes
  playback and tour progress. End tour leaves the current mix playing.
  The tour finishes in the alley with the last mix still running.
- **Play** holds the selected scene. Drag the dot into a numbered gate or
  use the camera buttons. Entering a gate changes which gates are active.
  The drawing shows switch regions on the X/Z plane, without collision
  walls, floor art or pathfinding. A camera button jumps to a waypoint.
- **100** starts with MAIN0B and SUB_01. Uncheck Include SUB_01 to isolate
  the ambient bed. Listen for P0 moving right, then falling silent at C8.
  P1 falls from 70 to 40. Levels are volume/pan, with 64 at center.
- **101** opens silent. Select Start MAIN01, then Kendo, then Fade out.
  The Kendo event stops MAIN01 and plays SUB_00 using MAIN01 bank 5 at
  volume 89. Cameras 5–12 have no outgoing position gates in these files.
  Select C0–C4 to resume free movement. Changing cameras leaves music alone.
- **102** keeps P0 muted. P1/P2 are 60/50, rise to 70/50 at C4, then
  70/60 at C5. The C2 → C6 → C7 branch retains the base mix.

## What drives playback

The US Dual Shock disc 1 switch handler at 0x80054020 reads a signed
halfword from 0x800D47EC + 2 × variable. Variable 0x1A therefore selects
the camera at 0x800D4820. Room 100 main function 4 at switch 0x13FA and
room 102 main function 17 at 0x1D38 dispatch 9 and 8 cases respectively.
The generator checks each 0x14 case, contiguous 0x51 commands and break,
and verifies identical geometry and control values on Claire's disc.
The player displays Leon offsets. Room 101 uses event blocks at 23A2,
20EA and 1A6E. Their preview order and timing are authored here.

The [RDT format notes](https://github-wiki-see.page/m/pmandin/reevengi-tools/wiki/.RDT-%28Resident-Evil-2%29)
describe the camera switch quadrilaterals. In these three rooms we treat
the first record of each camera as its envelope and subsequent records as
directed gates. A drag samples at most 64 game units apart, in table order.
The tour uses this same check along a chosen path through street and alley.
The shop uses staged cuts and independent music triggers. This models a
subset of the scripts. Scenario flags, collision, revisit logic, disc delays
and exact boundary rules remain outside this preview.

The player prepares individual voices from the local sequences and samples the
selected program settings at key-on. Changing cameras preserves held
voices. The shop handoff stops MAIN01, then SUB_00 starts on the shared
bank. Its fade follows the measured 90 updates. The automated tour has
a chosen path and dwell times. Replay trace schedules the measured
transitions separately on the audio thread.

## Snapshot validation

[Per-state predictions](scene-ram.csv) compare MAIN master and program
volume/pan against the retained headers. Of 250 distinct RAM dumps,
216 passed the [room, pointer and sequence filters](room-mixer.md).
The camera test uses candidate signed X/Z fields at 0x800CFC3C and
0x800CFC40. All 211 nonzero positions are inside their recorded camera
envelopes. None would immediately switch under the gate rule. This is
a consistency test with a known starting camera. Sparse captures cannot
establish an exact crossing frame or uniquely recover a camera from X/Z.

| Room | MAIN settings matched | What the comparison uses |
|---|---:|---|
| 100 | 103/111 | Camera alone, all nine cuts represented |
| 101 | 69/69 | Transport bytes at 0x800D75C0 and 0x800D75C8, 10 idle and 59 MAIN |
| 102 | 36/36 | Camera alone, cuts 0–5 represented |

The [follow-up replays](window-trace.md) identify five retained street
headers on the title menu and three opening states before the first
camera write. The original snapshot set contains no active SUB_00
capture. The follow-up records a full pass and the beginning of its
repeat. The alley branch at C6 and C7 still lacks snapshot coverage.

## Reproduce

Use the two local paths described in the [mixer guide](room-mixer.md).
Run from the project root after generating the room catalog.

```sh
python3 -B tests/rooms/scenes.py
python3 -B tests/rooms/ram.py
node tests/scenes.test.cjs
swift test -c release
```

The Node test uses the checked-in evidence, tests gate direction and
runs the full tour on a simulated clock. Swift exercises held
voices, loop phase, register predictions, offline AVAudioEngine output and WebKit controls.
