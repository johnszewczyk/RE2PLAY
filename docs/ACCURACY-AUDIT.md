# Audio accuracy audit

The numeric SUB comparisons below describe the regular library. The later [SUB study](sub-study.md) separates sequences, candidate recordings and bank coverage. Use it for cutscene interpretation.

This is an engineering audit, not a hardware certification. The supplied
Secure Place and Front Hall WAV references were derived from supplied compressed
audio (M4A/AAC); their provenance as original in-game PC captures has not been
established. A historical correlation value must not be presented as a result
for every track or as proof of hardware parity. The previous +1 semitone
setting was an implementation offset without hardware calibration. The
SAP files are compressed recordings and should not be described as verified
studio masters. In this collection, SAP headers specify 89 stereo and 29
mono files, all at 22.05 kHz; other sources must be read from their own headers.

An audit of an available 116-file PC BGM collection parsed all 116 files: 57
had multiple sequences and 10 selected a different sequence under the existing
most-events synthesis rule than the first-sequence inspection rule. The player
now uses the same selection rule for inspection, synthesis, and loop metadata.
This fixes internal consistency; it does not establish that selecting the
most-events sequence reconstructs every game's behavior.

No authenticated, adequately long original in-game captures were identified
for Secure Place, Front Hall, or a layered cue. First-note timing, pitch,
stereo balance, and the first two loop returns therefore remain unverified
against that reference. An internal render-to-render comparison or a SAP
comparison cannot substitute for an in-game capture. The observed BGM files
contained no parsed tempo-change meta-events, but parser results alone do not
prove the absence of other timing behavior.

For future validation, record the original game on a documented PC configuration,
retain an unprocessed capture long enough to cover the intro and two loop
returns, and compare dry, flat-EQ synthesis with explicit alignment and
uncertainties. First document the selected cue, source, output path, sample
rate, and playback configuration. Keep source assets private.

## Local comparison on 2026-12-21

The player now uses **zero global semitone offset**. The bank shift and
pitch-bend rules remain approximations. The previous Python renderer included
the SPU flag byte as two extra samples per 16-byte frame. Both implementations
now use 28 samples per complete frame. The Swift comparison below used the
Swift decoder throughout, so the Python repair did not determine its outcome.

FFmpeg 9.0.2 decoded each SAP's RIFF stream after the eight-byte wrapper.
All **118/118** Swift decodes matched its signed 16-bit PCM byte for byte.
This checks decoder agreement for the clean collection only.

For synthesis, the local audit compared dry Swift output against each
same-name SAP and the SUB files paired by removing the underscore. It
averaged channels to mono, resampled recordings to 44.1 kHz and measured
Pearson correlation across 12 pitch classes every 100 ms using 8,192-sample
Hann windows. It averaged nonconstant overlapping frames per cue. The SAP
comparison drops the first 200 ms of each recording following the existing
two-cue test convention. WAV comparisons start at zero. No lag was optimized
per cue. These scores measure pitch-class similarity, not waveform fidelity.

| Comparison | Previous +1 | Neutral | Improved |
| --- | ---: | ---: | ---: |
| MAIN median | 0.1703 | 0.6156 | 51 of 54 |
| SUB median | 0.0220 | 0.0538 | 28 of 47 |
| All measurable pairs, median | 0.1225 | 0.2285 | 79 of 101 |
| Secure Place, SAP | 0.0295 | 0.7306 | Yes |
| Secure Place, WAV | −0.0494 | 0.6233 | Yes |
| The Front Hall, SAP | 0.0642 | 0.7841 | Yes |
| The Front Hall, WAV | 0.1003 | 0.8089 | Yes |

The MAIN result supports removing the global offset. The SUB scores remain
weak. Filename pairing does not establish which sequence, external bank,
layering or timing the game used. Fourteen BGM files had no paired recording
under these rules. Of 116 dry BGM renders, 115 had nonzero PCM. SUB_00 had
no measurable comparison. Its 93 note-ons request programs 5 through 10 while
the embedded bank offers only program 0. The player warns about missing
programs and rejects a completely unresolved render instead of looping or
exporting silence. SAP remains available separately. No external bank was
inferred.

See [per-cue results](pitch-comparison.csv). The two reference WAVs were
included as secondary comparisons. The missing original PC capture still
limits claims about onset, stereo, envelopes, reverb and loop returns.
