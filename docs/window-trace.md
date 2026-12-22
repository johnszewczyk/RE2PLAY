# The gun shop window attack and the street transition

Use **Full Studio → Room Mixer → R100-0B01 or R101-41C0 → Live Scenes → Replay trace**.
This starts a new sequence clock. Street replay starts with SUB_01 and two
muted MAIN0B programs. Gun shop replay [rebuilds MAIN01’s playing phase](shop-phase.md)
and carries the room reverb into Kendo’s window attack. The trace ends with SUB_00 still playing. Use **Fade out**
to hear the separate script fade. The regular tour uses staged timing.

## Street exceptions

The original [snapshot score](scene-ram.csv) remains 103/111. All eight
outliers have an explanation. Compare [the new frame traces](scene-transitions.csv).

- **Three opening frames.** v1, v4 and r8 frame 600 captured the starting
  position (18802, −3164) with active handles and both program levels at zero.
  Resuming v1 and r8 frame 600 produced the first camera levels at resumed
  VSync 165 in both runs. Replaying v4 from frame 1 reproduced the opening
  state around 600. Both handles were running by 536. The controller first
  wrote P0 119/50 and P1 70/64 at 758, visible in RAM at 759.
  The [driver replay](room-score.md) resolves the ordering within update
  223. The program-0 attack is still silent. New gains apply from the
  following update, with the first audible MAIN0B attack at 226.
- **Five title screens.** r2 frames 2400, 3000 and 3600, plus r4 frames
  3000 and 3600, retain the previous header after gameplay ends. The saved
  screenshots show the title menu. Resuming r2 at 1800 and r4 at 2400
  showed a health word of 0x8000 and both handles in state 2. Both handles
  reached zero by 106 and 137 respectively. X/Z and the camera cleared at
  107 and 139. The retained P0 levels were still 105/85 and 80/127 at
  resumed frame 600. A room ID, sequence bytes and valid header pointer
  can survive the game returning to its title screen.

Camera and music clocks separate during a cut. Running from C0 to C1 in
v1 took 44 VSyncs from camera change to visible level change (193 → 237).
The v4 replay also took 44 (787 → 831). The walking route produced 28,
28 and 30 VSyncs on the first three cuts. Live Scenes uses the v4
observations for Replay trace. Manual camera selections take effect on
the next key-ons without an imposed universal delay.

In the v1 run, SPU voice 2 keyed on at 210 with program 0, note 61,
left/right 4747/2990. No further volume writes or key-off for this voice
occurred through 254, including the script change at 236. At 255 it keyed
off and voice 4 took note 62 at 1434/3227. The player now preserves the
original gains on held ambient notes across cuts and loop boundaries.

## Gun shop

The starting checkpoint is the retained v28 frame 1200. A left turn
and run across the shop followed by a return turn and run triggered
the window sequence through the controller. No new gameplay RAM writes
were used for this run. The earlier study used health assistance in
preparing the checkpoint. The later fade test is a separate branch.

| Resumed VSync | Observed event |
|---:|---|
| 420 | Camera 12 begins |
| 475 | Two calls to the 0x80057E20 BGM handler |
| 476 | MAIN state 2 and SUB state 1. MAIN voices muted and key-off issued |
| 477 | SUB bank byte changes from 6 to 5 |
| 479 | First four note requests at 0x80082754 |
| 480 | SPU key-on mask 0x7080 activates voices 7, 12, 13 and 14 |
| 604 | Camera 9. Save state verifies active voices, exact SUB_00 sequence and MAIN01 sample data |
| 936 | Camera 2. SUB remains active |
| 1439 | First request of the repeated loop body |
| 1680 | SUB still active |

The [93 note rows](kendo-voices.csv) include the voice, start offset,
pitch and left/right register writes. The first four notes have pitches
5467, 3013, 1506 and 5160. At 604, voices 7 and 14 still point at sample
0x4B5E0 with left and right volume 1437. The entire MAIN01 wave region
matches at 0x42FC0. Every request matches the sequence in order and
its selected VAG offset, with a corresponding hardware key-on. This
ties the sequence to active voices beyond the earlier bank residency test.

For these 93 attacks, key-on VSync equals 475 + ceil(tick × 5/8) + 1.
The Swift tests compare all 93 initial pitch words, keys, programs, both
volume words and key-on frames. The 16-step pitch fractions follow the
driver at 0x80082F4C. A bend before key-on at tick 581 affects the older
voices. A bend after key-on at tick 677 also affects the new voice.
The 0x80083760 volume calculation truncates between stages, applies
pan separately for tone, program and channel, then squares each side.
The observed sequence volume was 110 and MAIN01 master volume was 89.

**Fade experiment.** From the new VSync 936 save, a diagnostic branch set
group 6 flags 0x3E–0x41 at resumed VSync 85 to satisfy the script's four
enemy checks. The original function 3 issued the fade at 86. The
[90 successive left-volume writes](kendo-fade.csv) for held voice 7
fall from 1411 to 47 over frames 88–177, consistent with sequence levels
109 down to 20. Key-off occurs at 177. The player uses this stepped
curve. No natural elapsed time from window break to defeating all four
enemies has been established.

## Scope and reproduction

Results are for US Dual Shock Disc 1, SLUS_007.48, interpreted PCSX-Redux
6d083a39 with OpenBIOS and the retained b7f2aae5 snapshots. The original
emulator executable did not launch here. Frame numbers are relative
to the restored state. A call logged during frame N can first appear
in the sampled RAM at N+1. The player uses 735 samples per nominal
60 Hz update at 44.1 kHz. UI positions are sparse illustrative points.
Audio transitions are scheduled on the audio thread. [Kendo’s sub-frame timing](kendo-isolation.md) corrects the nominal sample offsets for individual attacks, releases and bends.

For the later voice, allocation and reverb work see the [SPU comparison](spu.md).
The register checks here cover the sequence commands. Game effects and XA
are absent from playback. The static renders and SAP rankings are unchanged.

From the project root set RE2PLAY_PSX_STUDY and RE2PLAY_TEST_BGM_DIR as
in the [room guide](room-mixer.md). Set RE2PLAY_PCSX and RE2PLAY_OPENBIOS
to the local executable and BIOS. The macOS runner verifies the source
archive, track, emulator and BIOS, uses 7zz, temporary disc files and
private memory cards, and removes the temporary states on exit.

```sh
python3 -B tests/rooms/capture.py
swift test -c release
node tests/scenes.test.cjs
```

The capture writes only the three measurement CSVs into the project.
The Swift and Node tests use the checked-in measurements without running
the emulator. The full audio test needs the local verified BGM files.
