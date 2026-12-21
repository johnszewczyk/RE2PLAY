# MAIN01 into Kendo’s SUB_00

Choose **Full Studio → Room Mixer → R101-41C0 → Live Scenes → Replay trace**.
The shop opens mid-phrase. Choose **Window attack** for SUB_00 alone.
Both modes synthesize the music locally from the PC files.

## Where the checkpoint lands

The v28 frame 1200 restore already had MAIN01 playing on slots 0, 7, 8
and 11. Replaying the recorded inputs from frame 1 put the previous loop
point at update 1043, 156 updates before the common position at 1199.
The two runs agree on the overlapping MAIN01 attacks.

| MAIN01 tick | Earlier run | Shop replay update | Sample from audible start |
|---:|---:|---:|---:|
| 3 | 1043 | −156 | −114594 |
| 51 | 1096 | −103 | −75646 |
| 99 | 1149 | −50 | −36696 |
| 195 | 1256 | 57 | 41936 |
| 387 | 1469 | 270 | 198474 |
| 435 | 1523 | 324 | 238152 |
| 483 | 1576 | 377 | 277104 |

[ShopPrelude](../Sources/RE2PLAY/ShopPrelude.swift) runs the preceding
2.60 seconds through the scene mixer before playback. It reconstructs
the sounding voices and reverb from the score. Delay memory starts empty
at the preceding loop point. Key 43 there starts dry. The stop request at
475 reaches the voice volume registers at 476, across samples 349853–349863.
The mixer retains the delay line, filter samples and channel position.
SUB_00 enters at 352800, leaving about 67 ms to hear the tail alone.

The left and right sides of the effect alternate every sample, including
the silent attack delay. Starting that clock only at the first nonzero
send left a small persistent error. Running it through the delay reduced
the fourth body’s relative RMS error from 0.61% to 0.047%.

| Side signal interval | Previous cosine | Updated cosine |
|---|---:|---:|
| First 0.5 s against frame 1200 restore | −0.034462 | 0.572681 |
| Remaining MAIN01 through last mute | 0.027496 | 0.999982 |
| Tail before SUB_00 | −0.028512 | 1.000000 |
| First 100 ms of SUB_00 | 0.237354 | 0.99999996 |
| Whole SUB_00 intro | 0.990125 | 0.99999994 |

The first half-second scores 0.999994 against the earlier frame 1 run
using a separate alignment for that interval. The direct restore gives
a different opening transient. The cause remains unverified. The tail
score rounds to unity with 0.003% relative RMS error.

## How the loop changes

These results cover the four-body reconstruction in 1.0.18. See the
[driver study](kendo-driver.md) for the current prediction after body four.

Each complete body has the same 49 attacks in the same order. The
second downbeat lands exactly on the old schedule, yet the reverb sends
already differ. The first body starts key 64 dry two seconds in. The
second sends it to reverb. By the third downbeat, both the clock and the
set of dry voices differ. Slots 7 and 14 sustain across the boundaries.

| Body | Key-on sample | Late vs fixed repeat | Dry attacks | Previous cosine | Updated cosine |
|---:|---:|---:|---:|---:|---:|
| 1 | 529176 | 0 | 3 | 0.9999999 | 0.9999999 |
| 2 | 1058298 | 0 | 3 | 0.9177331 | 0.9999999 |
| 3 | 1587422 | 2 | 4 | 0.9528473 | 0.9999999 |
| 4 | 2116546 | 4 | 2 | 0.8893541 | 0.9999999 |
| 5, first 4.174 s | 2645668 | 4 | 3 observed | 0.8802520 | 0.9661427 |

These are waveform cosines of (left − right) / 2 at 44.1 kHz. This
removes centered CD dialogue and also excludes centered music. The
full stereo cosines on bodies 2–4 were about 0.9999999. The first four
passes use timing and send observations from this route. The fifth is
a check on repeating the fourth pattern. The game muted the music at
update 3853 after 18 more attacks. The [death sequence](kendo-driver.md) issues the stop.
The player keeps looping until the user changes the scene.

Using nonoverlapping 100 ms side windows from each downbeat, the first
score below 0.99 moved from 2.2 seconds into body 2 to 3.3 seconds into
body 5. These measurements describe this route. Other effect allocations
can change the observed sends and timing.

## Reproduction

Follow the [emulator setup](window-trace.md) and use the v28 evidence
with the checkpoint decoder, NumPy and several GB of temporary space.
Run the capture when the machine is idle.

```sh
work="$(mktemp -d)"
RE2PLAY_SHOP_DIR="$work/reference" python3 -B tests/rooms/capture.py
cmp Sources/RE2PLAY/KendoRepeats.swift "$work/reference/KendoRepeats.swift"
RE2PLAY_COMPARE_DIR="$work/render" RE2PLAY_LONG_REPLAY=1 swift test -c release --filter SPUComparisonTests
python3 -B tests/rooms/shop_score.py "$work/reference/prior.raw" "$work/render/shop.raw"
```

The [scorer](../tests/rooms/shop_score.py) removes runs of at least two
exact stereo zeros ending at a 1024-sample SDL period boundary. It
aligns once using seconds 1–2 and keeps that offset for every pass and
any additional comparison files. The scored recording removed 134168
padding frames and used offset 28392. A second capture reproduced the
timing tables byte for byte but lost audio alignment during heavy load.
Check for recording stalls before attributing a mismatch to the player.
