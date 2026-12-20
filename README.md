# RE2PLAY

A native macOS audio workstation for the **1998 Resident Evil 2 PC release**. It plays music from user-supplied game data, not the game itself. No game files, disc images, soundtracks, or recordings are included.

- **BGM synthesis:** reads pQES sequence events and VAB sample banks from PC `.BGM` files, then renders stereo PCM using software synthesis.
- **Original recordings:** decodes the PC port's `.SAP` audio.
- **Playback:** continuous native loops for tracks with valid loop points, separate Track Inspector and Now Playing views, a spectrum display, a graphic equalizer, and FLAC export. The export path uses un-equalized audio.

**De-click** is off by default. It smooths the first 4 ms of each repeated loop pass during preview only. It does not move the loop boundaries or change exported audio.

This is a research implementation, not a claim of hardware-accurate SPU emulation, perfect loop parity, or full game sound support. The PlayStation and Nintendo 64 releases are not supported by this player.

## Build

Requires macOS 13 or later and the Swift 5.9+ toolchain (Xcode or Xcode Command Line Tools). There are no Swift package dependencies outside the system frameworks.

```sh
swift test
node tests/playback-state.test.cjs # optional UI-state regression test; requires Node.js
./launch.sh install
open "$HOME/Applications/RE2PLAY.app"
```

Use the **Audio Source** control to choose a directory of clean, pre-extracted PC `.BGM` and `.SAP` files. The app can also extract the relevant files from the original PC release's raw Mode 2/2352 disc images, including a matching `.cue` and `.bin` pair. The image reader does not support arbitrary cooked ISO images. Use game data from your own copy.

For FLAC export, RE2PLAY can use the system encoder, the FLAC command-line tool, or FFmpeg. Tests that require original PC data are skipped by default. To run them, set `RE2PLAY_TEST_BGM_DIR` to the directory containing extracted `.BGM` and `.SAP` files. Set `RE2PLAY_TEST_DISC_DIR` to the original PC disc-image directory for optional original-disc verification. The bundled tests do not redistribute any game data.

For implementation entry points and what has not been verified, see [the audio pipeline](docs/audio-pipeline.md).

## Related work and attribution

[OpenBiohazard2](https://github.com/OpenBiohazard2/OpenBiohazard2) is Samuel Yuan's separate Go/OpenGL reimplementation of the game engine. Its [VAB reader](https://github.com/OpenBiohazard2/OpenBiohazard2/blob/master/fileio/vab.go) was a reference for the bank layout; the [PSX-SPX file format documentation](https://psx-spx.consoledev.net/cdromfileformats/) provided further context. RE2PLAY is neither a fork nor an official integration. Its Swift playback path is designed for the PC release's audio data.

See [the OpenBiohazard2 MIT notice](LICENSES/OpenBiohazard2-MIT.txt) for that upstream project. That notice does not license RE2PLAY itself. The RE2PLAY source is publicly visible; this release does not specify a separate reuse license for the original RE2PLAY code.

Resident Evil and Biohazard are Capcom properties. This is an independent fan project and is not affiliated with Capcom.

See the [audio accuracy audit](docs/ACCURACY-AUDIT.md) for the limits of the reference material and how sequence selection is shared across the player.
