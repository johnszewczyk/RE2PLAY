# How close does Live Scenes sound?

In 1.0.25 the [native driver](native-driver.md) matches the reference music in both rooms during Replay trace. The [interrupt clock](interrupt-clock.md) uses instruction counts from [one machine state per route](room-cpu.md).

The [single-state study](room-score.md) removes the four-loop Kendo calibration and checks a second room with two music layers.

Play **R100-0B01** or **R101-41C0** in **Full Studio → Room Mixer → Live Scenes → Replay trace**. The street layers SUB_01 over MAIN0B. In the gun shop, MAIN01 stops and Kendo's SUB_00 borrows its instruments. The sample comparison starts at the first SUB_00 attack and includes the remaining MAIN01 reverb.

For the ten-body sample comparison and optional playback file, see [Kendo’s SUB_00 at the sample level](kendo-pcm.md).

For Kendo’s later loops see [voice competition](kendo-competition.md). For the opening, see [the music isolation study](kendo-isolation.md). It separates the effect of pitch bends, sub-frame timing, reverb sends and the preceding room music.

## Initial listening comparison (1.0.16)

We recorded stereo output from PCSX-Redux running the US Dual Shock Disc 1 game with OpenBIOS. We compared it with RE2PLAY using PC music files. These are music-only reconstructions against a full game mix that can include effects, speech and other audio. There is no original PC gameplay reference here.

| Scene | Duration scored | Earlier Live Scenes | New voices, dry | New mixer with reverb |
| --- | ---: | ---: | ---: | ---: |
| Street, room 100 | 14 s | 0.742 | 0.772 | **0.832** |
| Kendo, SUB_00 | 17.5 s | 0.444 | 0.445 | **0.549** |

A repeat capture gave 0.764 → 0.842 for the street and 0.438 → 0.547 for Kendo.

Each value is median stereo waveform cosine similarity over consecutive half-second windows. A score of 1 means the waveforms are proportional after alignment. The scores are not percentages of accuracy. The dry intermediate run used the previous allocator and gain scaling. The last column includes all mixer changes together.

The [comparison script](../tests/rooms/spu.py) estimates the starting offset from the median best lag within half a second of the expected position. It then allows one nominal video frame of local adjustment in either direction, keeping both channels together. It never stretches the audio. This measures similarity after alignment and cannot establish exact timing. The [register trace](window-trace.md) checks timing separately, including all 93 first-pass SUB_00 attacks in order and 90 fade steps.

## Initial individual voice comparison (1.0.16)

The emulator mirrors channels 1 and 3 into two 512-sample circular buffers after the ADSR envelope and before pan, volume and reverb. Eleven windows across the two rooms were identifiable from the active music voices. Median relative RMS error fell from **10.05% to 0.035%**. The largest new error was **0.914%**. See [each measurement](spu-voices.csv).

Each observation covers about 11.6 ms. The script matches the layer, attack frame, program and note, then minimizes sample error over ring rotations and up to four frames of onset uncertainty without rescaling the signal. Two pairs of snapshots sample the same sustained notes. These short, aligned observations establish much more about individual instruments than about their combined timing or the wet mix.

## Implementation and limits

- [Voice rendering](../Sources/RE2PLAY/SceneSPU.swift) carries ADPCM history through repeat points, advances a fixed-point pitch accumulator, uses the four Gaussian taps and steps the integer attack, decay, sustain and release envelope per sample. The startup delay is fixed at five samples. Precomputed releases have a four-second safety limit.
- [Allocation](../Sources/RE2PLAY/ScenePlayer.swift) follows the driver at 0x80081774. The slot count at 0x800D7854 was 22 in both rooms. A free slot wins. Otherwise an incoming tone can replace a voice of equal or lower priority. The lowest priority loses first, then the quietest envelope, then the oldest allocation. The player samples envelope levels at nominal 60 Hz. The native driver separately schedules effect competition and send changes through ten bodies.
- [Reverb](../Sources/RE2PLAY/SceneReverb.swift) uses the captured 32 registers, base 0xF6F8 and stereo return depth 0x4080. It filters and decimates the send, runs reflections, four comb taps and two all-pass stages in shared delay memory at 22.05 kHz per side, then returns stereo at 44.1 kHz. Tone mode requests the send. MAIN0B requests dry playback, SUB_01 sends programs 0 through 7, and SUB_00 requests reverb on all its tones. Seven first-pass key-ons start dry in the captured room. The shop handoff preserves the tail. The alley stays dry pending verification.
- The regular library, static mixer and FLAC path use their existing renderer. Gun shop replay [rebuilds MAIN01 and its delay memory](shop-phase.md) before the first audible sample and schedules SUB_00 from the PC score.

The implementation targets the observed [PCSX-Redux](https://github.com/grumpycoders/pcsx-redux) build 6d083a39. See [PSX-SPX on the sound processing unit](https://psx-spx.consoledev.net/soundprocessingunitspu/) for hardware register and filter conventions.

## Repeat the measurement

The ordinary Swift tests include synthetic checks without game data. The optional measurement needs NumPy, the PC BGM folder and the [local replay study](window-trace.md) with its checkpoint decoder, matching executable, BIOS, archive and saved states. These inputs are outside the repository. Run from the project root after setting the four paths in the replay guide.

```sh
work="$(mktemp -d)"
RE2PLAY_COMPARE_DIR="$work/render" swift test -c release --filter SPUComparisonTests
RE2PLAY_SPU_DIR="$work/reference" python3 -B tests/rooms/capture.py
script="$PWD/tests/rooms/spu.py"
(cd "$work/reference" && python3 -B "$script" "$work/render")
```

The capture runner replays v28 at frame 1200 and v4 at frame 1 twice. The debugger run samples SPU RAM. The timing run disables breakpoints and save-state writes and records SDL disk output as 44.1 kHz float32 stereo. Recording during debugging caused gaps. Keep the working directory private. It contains original audio. Host scheduling can affect SDL timing.
