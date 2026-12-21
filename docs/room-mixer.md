# Room Mixer

In **Full Studio**, click **Room Mixer**. Choose a room or search by cue,
room code, table or SAP. Selecting a row inspects it. Double-click to play.
Each row remembers edits until you exit this view or change the audio source.
The regular library and SUB Study retain their own synthesis settings.

Use [Live Scenes](live-scenes.md) in the opening three rooms for real-time camera transitions and a timed tour. The snapshot rules below apply to the static mixer.

## Listening routes

- **R101-41C0** opens on Kendo's cutscene. Look for Leon main 13 at
  20EA. MAIN stops, the first SUB handle starts, and SUB_00 plays through
  MAIN01. Notice the shared bank volume of 89. Try the entry state to see
  the silent combination, then Leon main 22 to hear MAIN01 instead.
- **R100-0B01** exposes the city route. Leon main 4 contains several
  different volume and pan pairs. Use Solo on MAIN0B to hear the changes
  separately from SUB_01.
- **R102-00FF** has alley settings at 1D42, 1DAA and 1DC4 that match
  retained MAIN00 headers. Switch among MAIN00, MAIN00_1 and MAIN00_2 in
  Compare. Load the strongest tested match for each to explore how
  different the recordings are.
- **R400-0F99** at 1728 raises MAIN0F programs 0 and 1 to 90 and 100,
  with pan 64 and 30. Try Only on each program. Program 2 has no tones.
  The unassigned SUB_1B uses the same notes. Its positive levels in the
  manual preview are a listening aid.
- **R410-14F6** lets you solo both SUB_36 sequences. Compare the first
  with unassigned SUB_1D. The missing 54 requests in SUB_1D stay unresolved.

## Using the controls

Snapshot lists initial levels, a manual preview and individual blocks of
adjacent music commands. Script labels identify disc character, init or
main script, function index and hexadecimal RDT byte offset. T1–T6 denote
table order on disc. A room can have multiple table or script variants.
The suffix after the room code contains the two raw selection bytes.

A new snapshot starts from the table and VAB settings. The default is entry
when audible, otherwise the first audible block. When neither produces
active levels, the clearly labeled manual preview enables all layers and
raises zeros to 100. Reset restores the selected snapshot. Solo enables
one sequence. Only isolates one program, restoring a muted level from the
snapshot or using 100. The bank and program sliders use 0–127, with pan
centered at 64. Handles sharing a bank also share its controls.
The inspector describes the first enabled layer with positive levels.
An edit rerenders a playing mix and seeks to the previous position where
possible. It can briefly interrupt playback. The FLAC export uses the same
mix and reverb, with flat preview EQ. SAP mode plays the original recording.

A RAM tag means the MAIN master and program volume/pan values match a
retained state in that room. It says nothing about voice activity or SUB
timing. The SAP score is a separate comparison with a dry render. Load
selects the best tested snapshot for that SAP across the indexed library
and replaces edits on the destination row. Turn off reverb and use flat
EQ for a closer listening comparison. The score does not update for
arbitrary manual edits.

## Evidence and modeling limits

The [retail investigation](retail-banks.md) establishes the bank and
command paths. The index uses the US Dual Shock SLUS_007.48 dispatch
table at 0x800A74C8. The script pointer increments for 8A–8E at 59378,
593C8, 5941C, 54E4C and 57D78 (relative to 0x80000000) are 6, 6, 8,
24 and 24 bytes. With these additions the study parser walks all 1,000
sections in 500 RDTs without reported gaps. That checks boundaries,
not execution order or complete opcode semantics.

- 2,068 controls form 1,289 contiguous blocks. The index also reads
  256 table writes, combining both operand words as the game does.
  It merges identical nonempty assignments from the six initial tables
  and writes. It excludes the terminal zero pair and FF FF assignments.
  The 340 distinct assignments across 124 room codes include variants
  without playable material. The clean folder yields 340 **player rows**
  including standalone entries. These are different counts that happen
  to coincide. The script codes 11D, A1B, D00, D01, D03, D05, G00 and G04
  lack a matching room key. Their 273 controls are indexed but unassigned.
- Controls are alternatives for the same room code. Branch conditions,
  player scenario, event scheduling, carry-over from earlier rooms and
  CD load transitions are not simulated. A block from one route may be
  unreachable with a particular table variant. High bits estimate entry
  mutes. Start/restart enable a layer, stop/pause/fade select its inactive
  endpoint. A zero volume or pan operand leaves the field alone. Nonzero
  operands write the value minus one to the master or indexed program.
- All 116 PC BGM files and 137 note-bearing sequences are available with
  the clean collection. Exact SHA-256 matches and a common directory are
  required for cross-file links. 112 PC files equal Disc 1. MAIN1C differs.
  MAIN3D, MAIN3E and SUB_3E have no Disc 1 namesake. No original PC
  executable was available. SUB_00 is the only bank-select sequence here.
  It requires MAIN01 and a compatible room assignment. Missing programs
  and out-of-range keys never borrow arbitrary instruments.
- Layers start together. A shorter marked loop repeats under a longer
  layer. One-shots end. An identical native loop region can repeat in
  transport, otherwise the combined buffer repeats. The renderer uses the
  study tuning, linear master/program gain and additive pan approximation.
  It sums floating-point layers, applies shared reverb once and limits
  peaks without boosting quiet mixes. It does not emulate SPU voice
  allocation, exact envelopes, hardware gain law or dynamic script timing.
- The original saved emulator probes include a health override. Of 250
  distinct 2 MiB RAM dumps examined, 216 passed the three-room checks for
  room pair, bank pointer and sequence bytes. All 15 distinct MAIN header
  settings reproduced in the mixer. See [observations](room-ram.csv).

## SAP audit

[Room comparisons](room-comparisons.csv) contain 590 distinct active
entry/script mixes, deduplicated by audible sequence and settings. 503
had at least one candidate, giving 688 comparisons across 100 SAPs. The
other 18 recordings lack a supported association. MAIN links use the
filename family, SUB links use the [reviewed candidates](sub-study.md).
The first occurrence of a mix supplies its example row. Levels list the
bank then used programs in ascending order, as volume/pan.

The zero columns average centered spectral cosine over the common
duration from time zero. Fit columns use the earlier bounded lag search
over up to 60 seconds. Positive lag moves forward in the SAP. The
standard columns hold study tuning and the selected sequence/bank fixed
with program mixing disabled. They are blank for simultaneous layers.
No correction was made for alternate starts, scene edits or loop counts.

| Zero-lag comparison | Pairs | Higher | Within 0.001 | Lower | Baseline median | Mix median |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| All single-layer settings | 480 | 84 | 162 | 234 | 0.764 | 0.728 |
| One best single-layer setting per SAP | 93 | 22 | 68 | 3 | 0.8341 | 0.8342 |
| Manual solo pass | 114 | 15 | 97 | 2 | 0.824 | 0.824 |

The [solo pass](room-solo.csv) checks all 137 sequences including SUB_1B
and SUB_23 sequence 1, which had no active entry/script render. 106 had
recording candidates. The best-per-SAP row has selection bias. In the UI
the search includes multi-layer mixes as well. A high score cannot verify
a scenario, gain or timing. Many real room settings fit a particular
recording poorly. Similarity is especially insensitive to absolute volume.

## Reproduction

Use the environment and local study described in [retail-banks.md](retail-banks.md).
The generator imports the study's bounded RDT parser and adds the five
verified widths in memory. It writes metadata only. The two comparison
commands require fresh output paths and stream PCM without saving audio.

```sh
python3 -B tests/rooms/catalog.py
python3 -B tests/rooms/scenes.py
python3 -B tests/rooms/ram.py
out="$(mktemp -d)"
python3 -B tests/rooms/compare.py "$out/room.csv"
ROOM_SOLO=1 python3 -B tests/rooms/compare.py "$out/solo.csv"
python3 -B tests/rooms/rank.py "$out/room.csv"
swift test -c release
node tests/playback-state.test.cjs
```
