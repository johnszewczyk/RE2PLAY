# Who left the reverb off?

All 26 dry music attacks in bodies 5–10 inherited a channel last used
by a bank 3 sound effect. All 294 attacks requested reverb. The old bit
mattered whenever the SPU started a voice between key-on and the
[send-mask write](kendo-driver.md).

## How far the reconstruction gets

| Inputs for bodies 5–10 | Dry starts found out of 26 | Wet starts incorrectly played dry |
|---|---:|---:|
| 1.0.19 standalone | 1 | 1 |
| 1.0.20 standalone | 6 | 1 |
| Actual effect times and keys, estimated music clock | 12 | 6 |
| Actual effect times and keys, measured music clock | 26 | 0 |

The last two rows are diagnostic experiments. Neither feeds previous
mask bits, voice assignments or the dry-start answers to the allocator.
They require information that comes from running the game. The normal
player needs no capture file. It retains the earlier four-body timing
calibration, and uses aggregate effect frequencies and estimated channel
lifetimes. These results are for the same route used to tune the model.
Another recording of that route checks repeatability, not another playthrough.

## Retail allocation

The 22 entries at 0x800CBCD0 have a 54-byte stride. The routine at
0x80081774 reads the requested priority at 0x800DCC3F. It chooses the
first channel with both the state byte at +29 and ENVX at +6 clear.
Otherwise, among priorities no higher than the incoming one, it chooses
the lowest priority at +26, then the smallest envelope, then the largest
allocation age at +2. Age advances on allocations. With no candidate
it returns the pool size. The [register audit](../tests/rooms/competition.py)
reproduced all 1018 decisions in the assisted run. Only four found a
full pool, at updates 532, 547, 6863 and 6869.

The [silent pool](../Sources/RE2PLAY/KendoCompetition.swift) reserves two
voices for the sustained music. It derives note durations from the PC
render, allowing one flush after the envelope ends. Three one-shots
need extra busy time. Effect durations vary by key. A one-update
difference recurs on a 16-update boundary. These are empirical rules.
The model approximates ENVX at capacity as silent or sounding.

For the workload test, two releasing notes and two effects seed the
pool at the end of the intro. Music requests run before simultaneous
effects. Bank 3 has 441 requests across ten bodies. The separate bank 4
writes on slot 23 sit outside this pool. Given only each effect’s update
and key, the pool recovered all 294 later music slots and their previous
send bits. This includes the two full-pool events in body nine.
The predicted clock placed only 12 of the 26 dry starts inside the latch
window. Correct slot history alone cannot close the remaining gap.

## Standalone playback

While preparing the clip, the player runs 1024 synthetic bodies after
a warm-up, using a fixed random seed. It schedules 45 effects per body
on odd updates using the key histogram of the first four bodies.
It keeps a clear previous bit when at least 80% of trials predict an
effect, or when every layer in a simultaneous chord has an effect
majority. These thresholds are heuristics. The player applies the
sample-boundary test on each repeat. The simulation adds no effects
to the music and does no sampling on the audio thread.

| Full stereo cosine | Previous | New |
|---|---:|---:|
| Body 5 | 0.991599 | 0.991599 |
| Body 6 | 0.991514 | 0.998445 |
| Body 7 | 0.988785 | 0.989345 |
| Body 8 | 0.987047 | 0.987047 |
| Body 9 | 0.988887 | 0.988887 |
| Body 10 | 0.991204 | 0.992001 |
| All six | 0.989836 | 0.991210 |

The test uses one alignment per recording for the whole 71.99 seconds.
Two PCSX-Redux disk recordings gave the same scores after removing SDL
padding. Their offsets were 132274 and 29419 samples.

Follow the [driver capture procedure](kendo-driver.md#reproduce-locally).
A fresh run writes effects.txt with only update and key and slots.txt
with the expected music assignments. The assisted log includes allocator
inputs (A), results (B) and per-update state and envelope masks (L).
The optional Swift test checks the reconstructed assignments and
renders previous.raw alongside dynamic.raw. Include both in the scorer
command to compare versions.

The [zombie and CPU study](kendo-zombies.md) traces these effects back to
animation changes, random calls and competition in the request queue.
