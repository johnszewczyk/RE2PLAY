# Kendo’s SUB_00 at the sample level

For current playback and its remaining timing inputs, see the [native driver](native-driver.md).

The [single-state study](room-score.md) removes the four-loop Kendo calibration and checks a second room with two music layers.

This test compares the PC score and MAIN01 instruments in RE2PLAY with
the isolated music of the health-assisted SLUS_007.48 replay. The target
is the pinned PCSX-Redux interpreter and its SPU implementation. Other
emulators, original hardware and other routes remain untested.

## Comparison

The score runs from stereo frame 352,800 inclusive through 5,820,406
exclusive. That is 123.982 seconds from the first SUB_00 key-on through
the end of body ten. The preceding MAIN01 audio and the transition
after the last body are outside the comparison.

| Pass | Stereo frames | Different frames | Peak absolute difference |
|---|---:|---:|---:|
| Music with reverb | 5,467,606 | 0 | 0 |
| SUB_00 sends disabled | 5,467,606 | 0 | 0 |

The wet PCM SHA-256 was
`eaf58f8f6fbc0040c7db8ddf67201ff4f343d7e19f56c5dd0bc6dc2a3c7bd220`.
SDL inserted 2,351,698 zero frames during the wet run. Three gaps
were a single frame long. The offset after removing padding was 27,637
frames. These recording details can change with host load.

The dry PCM SHA-256 was
`2a9fdd6520a9b53f86b13d93230d84f035064baa2326f6363c4bc4e2fdd80c21`.
An initial dry capture failed fixed alignment during a busy build.
The fresh dry pass removed 194,901 padding frames and used an offset
of 43,214. No sections from different recordings were spliced.

At the time of this study, exact agreement required the optional timing file. On bodies 5–10 the
earlier normal launch scored 0.991208 stereo cosine. The older key-on-only
replay scored 0.999864 with the revised envelope. Its timing approximation
still accumulates pitch error.

## Where the error came from

Correct key-ons and send latches left a growing error on later passes.
The earlier player reused the fourth body's per-note samples and bend
times. A sustained instrument keeps its fractional source position, so
even moving one pitch write by a sample can affect the entire next body.
The dry mix reached about 82 PCM units RMS error in body ten.

The diagnostic used a separate register pass to vary release and bend
timing independently. On bodies 5–10, updating the pitch times reduced
dry RMS error from 56.01 to 1.30 units. Correcting the release times as
well gave 1.29. The final replay computes these times from the
[machine checkpoint](kendo-vblank.md).

* **Pitch and key-off.** The scheduler visits all 720 updates per body,
  including updates without music starts. The key-off hook is 87 cycles
  before key-on. Working backwards, a continuing pitch write precedes
  key-on by 618 cycles plus 103 per higher slot, 779 per higher pitch
  update and 1,046 per higher full start. The store lands three cycles
  after the hook. Seven bends in the calibrated opening needed a one-sample
  correction. The PC score supplies pitch values.
* **ADSR.** In an isolated key 76 pass the held level was consistent
  with 32,767. Waiting for the first slow decay step reduced it to
  32,759. The pinned build checks the sustain threshold on a decay
  sample even when the step counter has yet to expire. The counter
  carries through frozen sustain. Skipping decay entirely left roughly
  one sample in 22 wrong in the dry mix, concentrated every fourth
  sample during releases. Keeping that one count resolved the pattern.
* **Interpolation and mixing.** A 700,000-sample held-voice window
  matched after the timing and envelope fixes. The Gaussian taps,
  ADPCM predictor, per-voice volume and master arithmetic were unchanged.
* **Reverb.** Both passes play MAIN01 with its existing sends and
  preserve its tail. The dry pass suppresses new SUB_00 sends only.
  The wet pass includes all computed latches, including the 26 dry
  starts in the final six bodies. The delay and FIR coefficients are
  unchanged.

The timing file covers six bodies after the four calibrated bodies.
It contains 294 per-key starts, 1,467 pitch updates and 4,320 release
checkpoints. Only a score note-off uses a release checkpoint. A whole
update can have unrelated effect work without changing any music sample.
The PCM comparison tests the music result, not every effect register.

## Reproduce locally

Follow the [checkpoint prerequisites](kendo-vblank.md#reproduce-locally).
Use fresh directories and keep the game, checkpoint, timing files and
audio local. The first two commands below generate the prediction
without reading the comparison recording.

```sh
work="$(mktemp -d)"
RE2PLAY_CPU_DIR="$work/model" python3 -B tests/rooms/capture.py
RE2PLAY_CPU_DIR="$work/model" RE2PLAY_COMPARE_DIR="$work/render" \
  swift test -c release --filter SPUComparisonTests
RE2PLAY_EXACT_DIR="$work/reference" python3 -B tests/rooms/capture.py
python3 -B tests/rooms/spu_exact.py "$work/reference" "$work/render"
```

The comparison temporarily sets the CD mute bit in a private copy of
the v28 frame 1200 checkpoint. This excludes centered dialogue that
reaches SDL separately. Game logic still issues sound effects and
competes for voices. The capture hooks zero unwanted voice volumes.
The source checkpoint and disc remain unchanged.

The scorer treats a stereo zero run ending at a 1,024-frame boundary
as SDL padding, including a singleton. It retains the startup prefix
and all other zeros. A real silent sample exactly on that boundary
can also be removed, which can cause an alignment failure. Repeat the
capture with the machine idle if this happens. The scorer
chooses one integer offset per recording using the first second of
body five. It never slides individual notes, adjusts gain to fit, or
resamples. Redux divides signed PCM by 32,767 and RE2PLAY divides by
32,768. The scorer requires lossless float32 round trips under the
respective conventions and checks both channels as signed 16-bit
integers before the player's EQ and system audio output.

To hear the computed version in the installed player, quit any running
copy and start it with

```sh
RE2PLAY_KENDO_AUTOMATION="$work/render/automation.txt" \
  "$HOME/Applications/RE2PLAY.app/Contents/MacOS/RE2PLAY"
```

Select **Full Studio → Room Mixer → R101-41C0 → Live Scenes → Replay
trace**. This optional mode repeats the last body after ten passes.
Normal launches use the lightweight timing model. The envelope and
opening bend corrections apply to normal Live Scenes playback too.
