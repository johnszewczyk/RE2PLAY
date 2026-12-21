# Audio pipeline

The Mac app and renderer are separate concerns. To evaluate possible reuse in another engine, start with the Swift code below rather than the desktop interface.

| Input | Path through RE2PLAY |
| --- | --- |
| PC raw Mode 2/2352 image | `RE2DiscReader` reads the ISO9660 directory and copies sector user data from relevant extents. |
| Pre-extracted PC BGM | `BGMParser` reads indexed footer offsets for pQES sequences and VAB data. |
| Sequence plus sample bank | `RE2BGMSynthesizer` selects key-range tones, decodes ADPCM samples and renders stereo PCM. |
| PC SAP | `RE2SAPDecoder` decodes the recordings independently of sequence synthesis. |
| Export | `FLACExporter` encodes PCM without the listening EQ. |

Use intact logical files. A contiguous slice of a raw disc can leave sector headers in the body of an apparent BGM file and is not a substitute for sector-by-sector extraction.

## Useful limits

- This is audio tooling, not a Go implementation, an upstream patch, or a full port of the PC game.
- The synth approximates original hardware behavior. Exact timing, effects, and waveform parity across every track are not claimed.
- Existing tests cover synthetic signals and format handling without any bundled game samples. Optional tests can exercise files from a copy of the PC game that you supply locally.
- The [OpenBiohazard2 VAB reader](https://github.com/OpenBiohazard2/OpenBiohazard2/blob/master/fileio/vab.go) is a useful comparison point for the audio-bank structures.

## Listening and export

The library uses marked loops when available. De-click smooths the first 4 ms of each repeated pass in preview only. FLAC export bypasses the listening EQ and de-click. The app can use the system encoder, the FLAC command-line tool or FFmpeg.

[SUB Study](sub-study.md) lets you try individual sequences and shared instrument banks. The [Room Mixer](room-mixer.md) prepares static arrangements. [Live Scenes](live-scenes.md) schedules notes and transitions independently. Its [SPU comparison](spu.md) applies only to that path. For the regular player see the [accuracy audit](ACCURACY-AUDIT.md).

## Testing

```sh
swift test -c release
node tests/playback-state.test.cjs
node tests/scenes.test.cjs
```

For optional data tests set `RE2PLAY_TEST_BGM_DIR` to the extracted BGM directory and `RE2PLAY_TEST_DISC_DIR` to the original PC disc image directory. The Node checks exercise UI state. Replaying the research captures requires separate local study material described in the guides. The app runs without those tools.
