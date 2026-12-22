# Kendo’s shop from zombie movement to reverb

The [single-state actor study](kendo-actors.md) now predicts 23 of 26 dry
starts without a gameplay log. This earlier study isolates the inputs.

The statistical four-zombie simulation ties RE2PLAY 1.0.20 at **6 of 26 dry
starts with one false positive** using the player's decision rule.
Giving it the observed animation changes and random-call schedule
raises that to **20 of 26 with four false positives** using the new
CPU model. Playback stays unchanged.

## What the experiments measure

These are the same 294 music attacks in bodies 5–10 of the assisted
SLUS_007.48 route. The game normally stops SUB_00 on death. The
[driver experiment](kendo-driver.md) keeps the player alive. Fresh
PCSX-Redux captures repeated the original assignments, effect times,
keys, attack cycles and SPU snapshot results. This is one route.

| Inputs | Correct slot | Correct previous send | Exact attack sample | Dry hits | False dry |
|---|---:|---:|---:|---:|---:|
| Existing player | — | — | 256 | 6 | 1 |
| Simulated actors, existing clock and decision rule | — | — | 256 | 6 | 1 |
| Simulated actors, median sample and majority dry vote | — | — | 264 | 2 | 1 |
| Observed clip changes, movement and bites only | 128 | 232 | 274 | 12 | 10 |
| Add observed random calls for vocals | 261 | 275 | 278 | 19 | 5 |
| Include contact and special requests | 294 | 294 | 277 | 20 | 4 |
| Use measured busy and envelope counts | 294 | 294 | 278 | 22 | 3 |
| Also use measured CPU entry time | 294 | 294 | 281 | 25 | 0 |
| Full requests and measured key-on clock | 294 | 294 | 294 | 26 | 0 |

Only the first three rows run without a gameplay log. The forecast
simulates 1,024 bodies after four warm-up bodies. Three enemies use
the standard gait and one uses the alternate gait. Starting phase,
pursuit duration, attack choices and recovery time are synthetic.
The simulation uses the game's step markers and bite spacing, then
passes silent effects through the [voice allocator](kendo-competition.md).
It produces 45.79 starts per body against 43.5 observed. Similar totals
leave the specific channel history uncertain.

## Following the requests

The diagnostic replay starts with the first four bodies of competition.
For the later six it reads 117 animation runs from four actors and
advances each clip every two video updates. Clip numbers here add 100
for the second animation table. The marker test at 0x80016028 checks
bit 27 and uses the high nibble as the request. This recovers 208
movement requests. The separate call at 0x8010F8EC accounts for 20
bites at position 15 of clip 112. Paired bites are 76 updates apart.

Starting from one seed, the recurrence at 0x80015FE8 reproduces all
801 draws. The high byte becomes bits 7–14 of the old word. The low
byte adds that new high byte modulo 256. The replay still needs the
update and caller for each draw. Branches at those callers explain
31 vocal requests. During withdrawal, 0x8010F9D4 shifts one random
byte by the low two bits of the next and tests the low nibble for
zero. That accounts for the single ID 9 request.

The ID 4 call at 0x8010FEA4 checks another actor's state. We infer
seven contacts retrospectively from the other actor entering a reaction
on the same or following actor pass. Predicting those contacts in
advance requires the target selection, collision and movement logic.

The queue at 0x8005BD6C uses the table referenced by 0x800DBB84.
Higher priority wins. On a tie, the incoming request's protection bit
determines whether it can replace the pending sound. The game drains
channels in descending order. On this route a request at update n
reaches key-on at n + 3. The 267 later requests yield 261 ordered
starts. Across all ten bodies the queue matches 441 starts.

## Why a few cycles matter

The CPU hook at 0x80081F28 precedes the envelope scan. Comparing the
same music update across the first four bodies gives ten pairs with
different effect counts. After adjusting for voice state, each added
effect costs 1,046 cycles in all ten comparisons. The empirical scan
adjustment subtracts 20 cycles per busy slot and 21 per nonzero
envelope. The estimated version uses bank 3 lifetimes, including the
silent tail of key 60. It cannot see early steals or exact envelope
transitions. The constants describe this emulator configuration.

The clock removes estimated work before taking the first four bodies'
median for each score position, then adds the projected work back.
With measured scan counts and entry time the remaining dry miss occurs
at update 6135. The corrected key-on phase is 765 of 768 cycles.
A 20-cycle overestimate wraps past the service boundary and the model
uses the new send bit too soon. Measured key-on times resolve this
last miss. They are used only for comparison.

## Reproduce

Run the synthetic checks and generate a forecast without starting PCSX.

```sh
python3 -B tests/rooms/test_zombies.py
python3 -B tests/rooms/zombies.py "$(mktemp -d)" --forecast
```

For the comparison table follow the [capture and Swift test
instructions](kendo-driver.md#reproduce-locally). The assisted pass
runs the audit automatically. To rerun just the analysis on a new
capture, use `python3 -B tests/rooms/zombies.py "$work/reference"`.
Older captures lack the animation, queue, RNG and CPU hooks.
