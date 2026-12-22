# Two rooms from single checkpoints

The [native driver](native-driver.md) brings these two reference results to normal Live Scenes playback in 1.0.23. This page documents the independent offline check.

RE2PLAY 1.0.22 can reproduce Kendo’s SUB_00 from the v28 frame 1200
room state without the four-loop calibration. A separate street test
reproduces MAIN0B and SUB_01 together. Each test starts from its own
machine state and uses the PC sequences and instruments.

| Isolated music | Stereo frames | Different frames | Peak error |
|---|---:|---:|---:|
| Gun shop, MAIN01 tail and SUB_00 | 5,467,606 | 0 | 0 |
| Same interval, SUB_00 sends disabled | 5,467,606 | 0 | 0 |
| Street, MAIN0B and SUB_01 | 635,040 | 0 | 0 |

These results apply to signed 16-bit stereo at 44.1 kHz before EQ, on
the pinned PCSX-Redux build and SLUS_007.48. The [gun shop hashes](kendo-pcm.md)
are from earlier isolated recordings. Both new Swift renders match those
hashes. The street test compares directly with a separate music capture.
It removes SDL underrun padding and uses one integer alignment. Its PCM
SHA-256 is
`5151603fe5c6c38d6b1ec083bf20a100961d997a0b5942f402065c10ab5336b3`.

## Where timing comes from

[The clock](../tests/rooms/vblank.cpp) counts untimed instructions and
operands from a fresh run of the game. It starts with the saved cycle,
scanline and interrupt state. It now follows execution through halfword
stores to the SPU. Driver RAM supplies the handle, bank, program and key
at allocation. [The projection](../tests/rooms/room_score.py) checks
the allocation against both halves of the key-on mask and calculates
which send mask reaches the voice. The exported score contains service
times and controls. No reference timestamps, fitted note offsets, recorded
audio or saved instruction trace enter this calculation.

This still requires Redux to execute the original game, including its
allocator and device interactions. The interpreter costs, store semantics
and route-specific driver layout remain part of the model. The earlier
[actor and dispatch experiment](kendo-vblank.md) independently models
more of the sound driver after the opening.

## Kendo’s shop

The saved MAIN01 voices have already advanced. Each ADPCM block
contributes 28 samples. The current block pointer is one block ahead.
The interpolation accumulator starts three source samples ahead in
16.16 units. For each candidate wrap count we subtract that initial
phase and divide by the saved pitch increment, rejecting fractional ages.
The two low voices must share a start. Their intersection and the order
of the next two voices resolve all three starts at −114594, −75646 and
−36696 samples. The saved send bit on key 43 is dry.

The earlier two releases are approximated at the next chord. Their exact
pre-restore times are unknown. The later MAIN01 starts, releases and
volume mutes come from computed stores. The player rebuilds the reverb
history from this lead-in. Exact scoring begins at the first SUB_00
attack, excluding the preceding MAIN01 passage.

The replay covers the intro and ten bodies, 123.982 seconds. All 534
attacks, 2,471 continuing pitch writes and 7,440 release boundaries
come from the same run. The intro and first four bodies have 16 dry
starts. The remaining six have 26. Two independent runs generated
identical score files. The health intervention at update 3350 keeps the
game from stopping the music. The controller route and intervention
are still required. Subsequent repeats are unverified.

## Street

Replaying v4 from frame 1 prepares a checkpoint at update 535. The
counter diverged during loading when started at frame 1, so this test
begins at the prepared room state. Six VBlanks at 0x80027CE4 encounter
a geometry command. Redux defers the interrupt until the next branch
poll 64 cycles later at 0x80027D48. All 865 predicted key-on flush
cycles agree with an independent execution.

The PC scores supply 29 MAIN0B and 185 SUB_01 attacks. The driver
header selects the room preset. The program volumes are still zero
at update 223 when the attack is issued. The script runs after that
flush. The next MAIN0B attack at 226 uses the new levels. Live Scenes
now preserves that ordering. Seventeen starts differ from the tone’s
default send, including voices that unexpectedly start wet.

On restore Redux resets the reverb cursor, filter history and channel
parity, retaining the 9,248 signed delay words. Of those, 4,888 were
−1 and the rest zero. Starting the mixer empty at the score origin
left a peak error of 27. Restoring the delay words and advancing the
effect for the 45 samples between restore and score origin reproduces
all 14.4 seconds. The test harness checks this independently of the player.

## Soundtrack coverage

The [catalog audit](spu-catalog.csv) runs the integer SPU voice path
once for each unique sequence and resolved bank in the fingerprinted PC
collection. Of 34,138 note requests, 260 lack a matching tone. Layered
tones expand the remaining requests to 35,719 voices. All generated
nonzero samples before volume and pan. The 132 fully covered sequences
still need independent timing, mix and waveform checks. The other five
are MAIN0F (100 missing), MAIN34 (4), SUB_2F (2), SUB_1B (100) and
SUB_1D (54). The audit leaves bank choices and script mutes intact.

## Reproduction

Use the [private replay prerequisites](kendo-vblank.md#reproduce-locally).
Keep all checkpoints, recordings and generated schedules outside Git.
Run each capture separately with its indicated environment variable.

```sh
work="$(mktemp -d)"
RE2PLAY_ROOM_DIR="$work/shop" python3 -B tests/rooms/capture.py
RE2PLAY_STREET_DIR="$work/street" python3 -B tests/rooms/capture.py
RE2PLAY_ROOM_DIR="$work/shop" RE2PLAY_STREET_DIR="$work/street" \
  RE2PLAY_SPU_REPORT="$work/catalog.csv" swift test -c release \
  --filter 'RoomScoreTests|StreetScoreTests|SPUCatalogTests'
python3 -B tests/rooms/spu_exact.py --street "$work/street"
```

To override the native driver for comparison, quit RE2PLAY and launch the installed executable
with the generated file. Choose Full Studio → Room Mixer → R101-41C0 →
Live Scenes → Replay trace. Normal launch needs no file.

```sh
RE2PLAY_KENDO_AUTOMATION="$work/shop/room.txt" \
  "$HOME/Applications/RE2PLAY.app/Contents/MacOS/RE2PLAY"
```
