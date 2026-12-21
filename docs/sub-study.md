# Cutscene sequences and shared banks

The later [retail driver replay](retail-banks.md) confirms MAIN01 for SUB_00 in the PS1 Kendo room and explains the missing programs in SUB_1B and SUB_1D. The comparison below covers PC assets.

## Listening guide

With the complete PC audio folder selected, open **Full Studio → SUB Study**.
Switching libraries stops playback. Select **SUB_00** sequence 1, check that the
bank reads **MAIN01.BGM**, then compare **BGM synth** with **SAP candidate**.
For the closest comparison with the tables use flat EQ, no reverb and no
global pitch offset. Listen through the four-second introduction and the
following twelve seconds. Try both rows of **SUB_09** and **SUB_2A** next.
Exit SUB Study to return to the normal player.

This mode only associates reviewed recordings and external banks when the
source and companion fingerprints match at indexing and the files share a
directory. Other variants can still expose their note-bearing sequences.
The regular library retains its default sequence, embedded bank, pitch model
and filename associations. In particular, SUB_00 still needs Study for sound.

## What went wrong

The 57 SUB files each contain two sequence blocks. All first blocks and 21
second blocks contain notes. Choosing the largest event count hides 21
playable sequences, including 14 with reviewed recording candidates.
Only three files request programs absent from their own banks. That test
does not detect a wrong instrument with the right number, bad key ranges,
mix differences or deliberately unused layers.

The [sequence table](sub-sequences.csv) ranks all 118 SAPs for each of 78
sequences. **study_sap** holds the 52 manually selected candidates across
41 files and 45 distinct recordings, including 17 second sequences.
**best_sap** is just the highest scoring search result. The remaining 26 rows
are unassigned. The same recording may fit more than one sequence.

| BGM | Sequence 1 candidate | Sequence 2 candidate |
| --- | --- | --- |
| SUB_09 | SUB0A | SUB0B |
| SUB_0A | SUB0A | SUB0C |
| SUB_0F | SUB11 | SUB12 |
| SUB_11 | SUB14 | SUB15 |
| SUB_12 | SUB16 | SUB17 |
| SUB_2A | SUB36 | SUB35 |
| SUB_33 | SUB41 | SUB42 |

SUB_09 sequence 2 runs 109.6 seconds. SUB09 lasts only 2.6 seconds and
SUB0B lasts about 110. A constant offset would fail on the reversed SUB_2A
pair and the MAIN crossovers. SUB_30 shares its first sequence bytes with
MAIN12. SUB_26 sequence 1 matches MAIN0A acoustically and appears verbatim
in the supplied Sherry's Theme PSF.

Holding the synth and sequence fixed, 41 of 43 changed links with both
recordings available improved fixed-alignment pitch-class correlation.
The median rose from 0.0701 to 0.5703. SUB_0A sequence 2 rose from −0.1665
to 0.8853 and SUB_2A sequence 1 from −0.1997 to 0.9084. SUB_0B and SUB_1B
declined. These are post-selection comparisons on the same material used
to choose links. They cannot establish the game's cue map.

## Bank evidence

- **SUB_00** has 93 notes. Sequence 2 has none. All six channels issue CC0
  value 5 at tick zero and select programs 5–10 at tick one. The embedded
  bank has only program 0. MAIN01 uses 0–3 and contains exactly those four
  plus 5–10. Of [21 banks covering the requested program numbers](sub00-banks.csv),
  MAIN01 scored highest against SUB00 with spectral cosine 0.6964 at zero
  lag, followed by SUB_28 at 0.5217. MAIN01 also leads on the intro and
  first loop separately. At 48 ticks per quarter and 500,000 μs per quarter,
  ticks 389–1541 span 4.052–16.052 seconds. SUB00 repeats every 12 seconds.
  Comparing the synthesized loop with recorded cycles 1, 2, 5 and 9 gives
  pitch-class correlations 0.481, 0.455, 0.470 and 0.465. No identical
  sequence block was found in the supplied PSFs. Only this cue gets a donor.
  The evidence does not establish a general CC0-to-bank mapping.
- **SUB_1D** lacks programs for 54 of 110 notes. SUB_36 sequence 1 has
  identical sequence bytes and covers all 110. All 25 SUB_1D tone slots
  have identical sample bytes in SUB_36 with programs shifted by three.
  Only tone bytes 20 and 22 differ. Both sequences also occur in the same
  PSFs. Study links the two rows for comparison. No solid SAP match yet.
- **SUB_1B** lacks program 2 for 100 of 238 notes. MAIN0F shares the first
  sequence and four tone/sample pairs. SUB_16 has the same four waves
  plus program 2. Trying that bank weakened spectral agreement with MAIN0F
  in an exploratory render. The SAP covers only about 20 of 80 seconds
  and fixed-alignment chroma is −0.0612. Treat this as a weak partial link.
- **SUB_3E** has all 27 attacks in common with SUB_0E after normalizing
  tick resolution, including pitch, velocity and multiplicity. The short
  cue alone cannot explain the full SUB10 recording. Study links the BGMs.

## Pitch experiment

SUB_00 has 133 pitch bends on channel 5 alone. Study holds each bend until
the next event and uses 1/128 semitone per fine-tuning unit. Standard uses
note endpoint interpolation and 1/100. Both have neutral global tuning.
The [paired pitch comparison](sub-pitch.csv) tests the two changes together
over the common duration at zero lag, counting silent frames as zero.
SUB_00 rose from 0.69636 to 0.80385 spectral cosine and from 0.45851 to
0.56823 chroma. Median spectral cosine rose from 0.790 to 0.847, with
40 gains, 10 ties and two declines (SUB_14 and SUB_1E) at five decimals.
Chroma was mixed with 25 gains, 11 ties and 16 declines. Neither the
recordings nor these measures establish hardware accuracy. A runtime bank
load trace and isolated in-game captures would resolve more than further
tuning to these same recordings.

## Reproduction

From the project root with Swift, Python and NumPy, set RE2PLAY_TEST_BGM_DIR
to the clean COMMON/SOUND/BGM folder (116 BGM and 118 SAP). The optional
psx_ost tree enables exact PSF payload searches. No audio is exported.

```sh
out="$(mktemp -d)/results"
python3 -B tests/sub-study/structure.py
python3 -B tests/sub-study/audit.py "$out"
python3 -B tests/sub-study/pitch.py "$out"
```

The Python reader checks program coverage independently. The Swift renderer
provides dry stereo PCM, using MAIN01 for SUB_00. Search uses standard pitch,
mono averaged to 11,025 Hz, a 2,048-sample Hann FFT every 100 ms, bins
5–804 pooled into 120 narrow and 40 wide bands, square root compression,
centering and frame normalization. It compares up to 60 common seconds at
lags from −500 to +1,500 ms in 100 ms steps with zero padding. Positive lag
moves forward in the SAP. Score is twice mean cosine minus the dot product
of the mean vectors, scaled by min(1, √(frames/40)). It can exceed one.
Tail cosine uses the same lag after 60 seconds where four more seconds
overlap. The numeric and study chroma columns both use standard pitch,
trim 200 ms from the SAP and exclude constant frames. The bank table
uses zero-lag chroma windows split at 4.0 seconds and every 12 seconds
thereafter. These scores are similarities, not percentages.
