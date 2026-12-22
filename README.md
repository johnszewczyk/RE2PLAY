# RE2PLAY

RE2PLAY is a Mac music player for the 1998 PC release of **Resident Evil 2**. Listen to the original recordings, hear the music rebuilt from the game's sequences and instruments, or explore how the soundtrack changes as you move through a room.

Bring your own PC game files. No game data or recordings are included.

## Try it

1. Open **Audio Source** and choose a folder containing extracted `.BGM` and `.SAP` files. You can also use the original PC discs in raw Mode 2/2352 BIN/CUE format.
2. Pick a track. Switch between synthesized music and the SAP recording when available. Inspect the instruments, loop a track, adjust the EQ or export a FLAC.
3. Open **Full Studio → Room Mixer**. Choose **R100-0B01** for the street or **R101-41C0** for Kendo's gun shop. Open **Live Scenes → Replay trace** to hear the music change on the game's timing.

Curious about a cutscene? In **SUB Study**, try **SUB_00** with the **MAIN01** bank. The gun shop cue borrows its instruments from that bank.

## Build and open

On macOS 13 or later with Swift 5.9 or newer, run these commands in the project folder.

```sh
./launch.sh install
open "$HOME/Applications/RE2PLAY.app"
```

The player uses PC data. PlayStation emulator captures help [check the sound](docs/native-driver.md). Playback needs no emulator. Live Scenes covers the three opening rooms and leaves out dialogue and sound effects.

[Room Mixer](docs/room-mixer.md) · [Live Scenes](docs/live-scenes.md) · [Room CPU](docs/room-cpu.md) · [Audio comparisons](docs/spu.md) · [Build and test notes](docs/audio-pipeline.md)

Independent fan project. Resident Evil and Biohazard belong to Capcom. The [OpenBiohazard2 VAB reader](https://github.com/OpenBiohazard2/OpenBiohazard2/blob/master/fileio/vab.go) informed the bank layout. Its [MIT notice](LICENSES/OpenBiohazard2-MIT.txt) applies to that project. RE2PLAY has no separate reuse license.
