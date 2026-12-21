# Kendo's music in isolation

In **Full Studio → Room Mixer → R101-41C0 → Live Scenes**, choose **Window attack · SUB_00** to hear the cue from a cold start. Choose **Replay trace** to hear the preceding MAIN01 music and its reverb tail. Both use the instruments in the PC MAIN01 bank.

## What changed

In a normal PCSX-Redux run including game effects and dialogue, median stereo similarity rose from **0.549 to 0.820**. Both versions were compared with the same 17.5-second capture using the [original half-second window method](spu.md). That comparison allows local alignment. The tests below hold alignment fixed.

| Isolated comparison | Duration | Cosine similarity | Relative RMS error |
| --- | ---: | ---: | ---: |
| Stereo music, including reverb | 11 s | 0.999999945 | 0.0413% |
| Dry stereo music | 11 s | 0.999999813 | 0.0662% |
| Stereo difference signal, including dialogue intervals | 16 s | 0.999999924 | 0.0460% |
| First part of the repeat, stereo | 1.419 s | 0.999936744 | 1.125% |

These numbers describe a **trace-calibrated reconstruction of one scene**. Timing and reverb activation come from the same game route as the reference. The comparison checks the output of the synthesis and mixing code against a separate replay. It does not establish general hardware accuracy. The player contains timing metadata and generates the sound from the user's PC files.

## Separating the music

The [capture hooks](../tests/rooms/kendo.lua) operate on an isolated emulator process running US Dual Shock disc 1, SLUS_007.48, from v28 frame 1200. They leave the script, sequencing, key requests and voice allocation running. At the two volume stores they zero the output of unwanted voices. The music pass keeps handle 1, bank 5, starting at frame 475. A separate pass suppresses reverb sends. A third includes MAIN01 before the transition.

Even with the CD enable bit cleared, CD audio reached SDL. A control run with all new voice volumes zero identified that signal. Its left and right channels agreed within one sample unit. For the stereo measurement we kept all half-second intervals in the first 16 seconds where the control peak was below 0.0001. That left seconds 1–3 and 7–16. The difference signal (left minus right, divided by two) removes centered dialogue but also removes centered music. It provides an independent check of the stereo effect throughout those 16 seconds.

Each recording uses one integer offset. The music alignment uses seconds 1–1.5. The control aligns to a dialogue interval. No per-note audio fitting, local time adjustment or volume matching is applied. Relative error is the RMS of the difference divided by the reference RMS. The ordinary game comparison uses a separate run without hooks.

## Timing, allocation and reverb

- **Clock.** The [93 attacks](kendo-voices.csv) were already correct by VBlank. Inside the frame, 735 samples per update accumulated error. The repeat's first key-on is 102 samples earlier than that clock predicts. The [timing generator](../tests/rooms/kendo.py) uses 768 emulated CPU cycles per sample and the next odd service slot for key-on. It records offsets for attacks, releases and pitch writes. Automation at the repeat begins two samples before the four new voices.
- **Bends.** The driver at 0x80083CE4 uses the tone's separate upward and downward ranges, divides by 63 or 64, and combines the fractional tuning before indexing the pitch table. A downward bend on key 76 produced 5105 where the old renderer gave 5123. Bends can continue through release. Slot 6 receives one at frame 1207 before an effect takes the slot at 1209.
- **Competition.** The 93 attacks shared the game allocator with 51 other sample starts from frame 480 through 1439. Comparing the next start on each physical slot with the corresponding rendered note found no early truncation of the first-pass music. There is no need to reserve a fixed set of sound-effect slots for this route. The player still models music voices only.
- **Reverb.** All first-pass tones request reverb. The driver writes the send mask after key-on. Field 25 of each saved SPU voice one frame later showed seven dry starts at frames 547, 562, 607 (two), 840, 1335 and 1350. Live Scenes applies those exceptions only to Kendo. No change to the reflection coefficients was needed.
- **History.** With MAIN01 allowed to play, the stereo difference signal changed by about 0.043 RMS in the first 100 ms and 0.0001 RMS in the last 100 ms of the first second. These are linear full-scale units. The live handoff retains the effect state. The [long replay](shop-phase.md) reconstructs MAIN01 before the checkpoint.
- **Loop.** Voices 7 and 14 have no key-off at the repeat. The player now keeps their envelope, decoder history and interpolation phase running. This short comparison covers 1.419 seconds after the return. See the [four-pass measurements](shop-phase.md) for later timing and send changes.

## Running the comparison

Use the local prerequisites and environment variables in the [replay guide](window-trace.md). The research study must include its saved-state decoder. The control, wet, dry, prior and instrumented passes run separately. Keep the computer lightly loaded. SDL underruns can interrupt the recording even when the game trace agrees.

```sh
work="$(mktemp -d)"
RE2PLAY_COMPARE_DIR="$work/render" swift test -c release --filter SPUComparisonTests
RE2PLAY_KENDO_DIR="$work/reference" python3 -B tests/rooms/capture.py
cmp Sources/RE2PLAY/KendoClock.swift "$work/reference/KendoClock.swift"
python3 -B tests/rooms/isolation.py "$work/reference" "$work/render"
```

The runner checks the input hashes and retries interrupted SDL recordings. It writes the captured audio and logs under the private working directory. Save states, temporary disc files and memory cards stay inside the temporary replay workspace. Keep recordings out of version control.
