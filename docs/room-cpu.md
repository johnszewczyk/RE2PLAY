# From a room state to the music clock

RE2PLAY 1.0.25 can regenerate the street and Kendo execution paths
without a Redux instruction stream, event log, prior workload or timing
corrections. Each run starts with **one private machine checkpoint** and
uses the original US Dual Shock Disc 1 Track 1 and a fixed controller
script. Preparing those checkpoints still uses PCSX-Redux. Rebuilding
from them needs Python 3, a little-endian host and a C++20 compiler.

The player ships the compact results. **Live Scenes → Replay trace**
uses the [Swift interrupt clock](interrupt-clock.md) and the player's
own [sound driver](native-driver.md) with the PC scores. Your Mac does
not run the game or need PSX data to play the music.

## What the game actually does

[The loader](../tests/rooms/machine.py) checks the raw track and the
machine fields consumed from each save by SHA-256. It restores registers,
main memory, OpenBIOS, scratch and hardware memory, scanline and timer
phase, disc position, SPU memory and voice state. Host video and unused
checkpoint fields are excluded. The two roots have known device defaults
and no pending load to restore.

[The interpreter](../tests/rooms/machine.cpp) fetches the game's MIPS
instructions from that memory. It runs game logic, interrupt handlers
and the sound driver on the same clock. Taken branches poll devices
after the delay slot. A pending interrupt may wait for the mask, CPU
status or a geometry command. The earlier [work compiler](../tests/rooms/interrupt.cpp)
counts operations along this path without reading interrupt timestamps.

Several devices affect which instructions execute.

* CD command pickup, acknowledgement, seek and data delivery are separate
  events. Disc DMA copies actual sectors. A missing command response
  changed the street path almost immediately and the shop after 174 updates.
* Geometry calculations affect control flow. GPU ordering tables, camera
  decoding and DMA busy flags affect how long the game waits. The model
  tracks the 20 strips of a camera transfer without rendering pixels.
* The driver reads voice envelope levels to choose victims. Envelope
  counters, pitch, ADPCM block flags and key-off time therefore affect
  CPU timing. In the shop, a difference of eight envelope units broke
  an apparent tie. A different victim changed subsequent driver work.
  The offline interpreter only models CPU-visible sound behavior.
  Swift renders the music.

The timing target is PCSX-Redux 6d083a39 with OpenBIOS. See the upstream
[CD controller](https://github.com/grumpycoders/pcsx-redux/blob/6d083a39/src/core/cdrom.cc)
and [SPU registers](https://github.com/grumpycoders/pcsx-redux/blob/6d083a39/src/spu/registers.cc).
This is a narrow model of the paths exercised here. It assumes the load
scheduling on these paths and implements only the device and geometry
behavior they need. It makes no claim about console timing, other saves
or arbitrary controller input.

## Checks

| Checked against prior independent runs | Room 100 | Kendo |
|---|---:|---:|
| Work rows including the initial callback | 865 | 7,920 |
| Driver entries after the initial callback | 864 | 7,919 |
| Logged SPU halfword writes including cycle, PC, address and value | 6,987 | 56,157 |
| Effect starts in playback order | 56 | 463 |
| Music timing, allocation and send checks against Swift | 1,214 | 10,746 |

All rows matched. The workload and effect data reproduced the 1.0.24
payloads byte for byte. The comparison runs were kept separate from
generation. A fresh street checkpoint also produced the same normalized
machine state. The [normal playback windows](native-driver.md#what-matched)
had zero differing stereo frames, including the Kendo dry control.
These checks cover isolated music before output processing.

The street holds the forward/run input. The shop uses the
[assisted route](../tests/rooms/shop_route.py) and writes health 200
from update 3350 to keep the cue running. The player still uses
route-specific voice rules and the [MAIN01 lead-in](shop-phase.md).
Starting earlier, following another route or extending the run would
require further work.

## Reproduce privately

Keep the checkpoints, raw track and working directory outside the repo.
Use the existing v28 frame 1200 shop checkpoint and the street checkpoint
taken at update 536 from v4 frame 1. To prepare the latter once, use the
[private capture prerequisites](kendo-vblank.md#reproduce-locally).

```sh
work="$(mktemp -d)"
RE2PLAY_STREET_STATE="$work/street.pb" python3 -B tests/rooms/capture.py
```

With both saves available, the following generation step runs independently.
Set SHOP_STATE and TRACK1 to the private files. The output directory must
be new. Only the two Swift files belong in the player.

```sh
python3 -B tests/rooms/machine.py --street "$work/street.pb" \
  --shop "$SHOP_STATE" --disc "$TRACK1" --out "$work/generated"
cmp "$work/generated/RouteWork.swift" Sources/RE2PLAY/RouteWork.swift
cmp "$work/generated/DriverRoute.swift" Sources/RE2PLAY/DriverRoute.swift
```

Set RE2PLAY_TEST_BGM_DIR to the PC score directory for verification.
Swift writes its plans separately from the CPU plans. The Python tests
check the SPU write hashes, both Swift sources and the plans including
duplicate events. The last command checks playback with no phase files.

```sh
RE2PLAY_PHASE_DIR="$work/generated" swift test -c release --filter NativeDriverTests
RE2PLAY_MACHINE_DIR="$work/generated" python3 -B -m unittest discover -s tests/rooms
swift test -c release --filter 'InterruptClockTests|NativeDriverTests/testNormalPlayback'
```

An optional Redux comparison can independently collect the untimed counts.

```sh
RE2PLAY_WORK_DIR="$work/reference" python3 -B tests/rooms/capture.py
cmp "$work/reference/street.work" "$work/generated/street/work.txt"
cmp "$work/reference/shop.work" "$work/generated/shop/work.txt"
```
