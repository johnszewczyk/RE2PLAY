# Audio accuracy audit

This is an engineering audit, not a hardware certification. The supplied
Secure Place and Front Hall WAV references were derived from supplied compressed
audio (M4A/AAC); their provenance as original in-game PC captures has not been
established. A historical correlation value must not be presented as a result
for every track or as proof of hardware parity. The synthesizer's +1 semitone
setting is an implementation offset, not a verified hardware calibration. The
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
