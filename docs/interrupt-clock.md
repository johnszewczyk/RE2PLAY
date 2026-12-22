# What replaced the 64 CPU corrections

RE2PLAY 1.0.24 computes sound-driver entry times during Live Scenes
preparation. The street and shop replay tests match the same three
[isolated music hashes](native-driver.md) with the 12 street and 52 shop
corrections removed. No typical entry phase, motor timing adjustment or
per-update timing override is applied.

**The clock is independent at runtime. The route is still derived from
Redux.** The player starts with a saved CPU and scanline phase and a
compressed description of the work the game performed. Rebuilding that
description requires executing the route in the pinned interpreter.
The PC scores alone cannot tell us what game code ran before an interrupt.

## What happened on the 64 updates

| Execution at VBlank | Street | Shop |
|---|---:|---:|
| Repeated branch pattern | 5 | 34 |
| Other work, immediate delivery | 7 | 11 |
| Interrupt disabled at first poll | 0 | 7 |

This classifies the old corrections by where they occurred. The delay
can also originate after the interrupt. The total is the time to the
first poll, the wait until delivery, the firmware path, then the game
callback before the sound driver.

| Room and update | Poll lateness | Delivery wait | Firmware | Callback |
|---|---:|---:|---:|---:|
| Street 40 and 280 | 1 | 0 | 17,106 | 1,319 |
| Street 587 | 186 | 0 | 17,159 | 502 |
| Shop 675 | 12 | 0 | 17,106 | 1,319 |
| Shop 5085 | 2 | 0 | 17,135 | 502 |
| Shop 5407 | 6 | 409 | 17,159 | 502 |
| Shop 6547 | 169 | 206 | 17,128 | 502 |
| Shop 6715 | 198 | 455 | 17,159 | 502 |

All figures are CPU cycles. On street updates 40 and 280 and shop update
675 the callback executed 572 instructions with 175 data accesses. The
usual path takes 223 instructions and 56 accesses. That explains 817 extra
cycles before accounting for the polling phase. In contrast, update 5407
had a normal callback after [OpenBIOS returned from an exception](kendo-vblank.md).
The seven delayed shop cases were 4625, 5185, 5407, 6547, 6715, 7395 and 7417.

## How the clock works

The [offline compiler](../tests/rooms/interrupt.cpp) consumes untimed
instructions and operands. It groups work between successive calls at
0x8007D720. The exception vector at 0x80000080 and dispatch at 0x800862F8
separate firmware and callback work. It counts instructions, ROM fetches,
data accesses and multiply/divide or geometry stalls. Stalls use the
[interpreter cost model](../tests/rooms/vblank.cpp). The compiler never
reads the clock to select a poll or to set its delay.

The [Swift clock](../Sources/RE2PLAY/InterruptClock.swift) charges two
cycles per instruction, 20 more per ROM fetch, one per data access and
the interlock stalls. It advances VBlank by 263 × 2,146 cycles from the
initial line state. It checks taken branches after the delay slot.
The first poll at or past the deadline marks VBlank. Interrupt masks,
exception state and a pending geometry command can postpone delivery.

* On **7,916** updates the compiler finds at least three identical trips
  through a short sequence of interruptible branches. It strips the
  repeated suffix down to one trip. The player computes the number of
  trips and the poll that reaches VBlank. The common two-branch loop
  alternates 13 and 19 cycles. It can finish on either branch.
* On **867** other updates the player walks a finite sequence of up to
  32 polls. This is a stronger dependency on the observed execution.
  The sequence ends at the original vector. It cannot predict an
  unobserved continuation of the game.
* Two initial restore rows establish the first callbacks. The counter
  runs continuously from there. There is no realignment at later updates.

The [generated work](../Sources/RE2PLAY/RouteWork.swift) costs about
125 KB of Swift source. Each compressed text row holds a signed poll
count (negative for a loop), four counts each for bulk work, firmware
and callback, then eligibility flags and four counts per poll. Bit 0
means enabled and bit 1 means a geometry command blocks delivery.
The data preserve game control flow, including earlier driver work and
device-dependent choices. They contain no opcodes, sound events, audio
or measured interrupt times. This trades more route data for removal
of the fitted phase model. Changing controllers, enemy behavior, the
firmware or the starting state requires new work data. The existing
MAIN01 lead, effect requests and street delay seed remain route-specific.

## Verification

[Clock tests](../tests/RE2PLAYTests/InterruptClockTests.swift) compare
all 864 street and 7,919 shop VBlank, vector and dispatch cycles with
the separately executed instruction counter. Seven street and 41 shop
interrupts waited for delivery. Six street waits were geometry deferrals.
The two counters share instruction cost assumptions. The separate
driver-entry hook checks all 8,302 updates from the start of music.
The [normal replay test](../tests/RE2PLAYTests/NativeDriverTests.swift)
then checks the actual PCM, including the dry control.

Run the clock tests without game files. Set RE2PLAY_TEST_BGM_DIR to
the extracted PC scores for the audio test.

```sh
swift test -c release --filter 'InterruptClockTests|NativeDriverTests/testNormalPlayback'
```

To regenerate the workloads use the [private replay prerequisites](kendo-vblank.md#reproduce-locally).
Keep all study data outside Git. The second capture is validation only.

```sh
work="$(mktemp -d)"
RE2PLAY_WORK_DIR="$work/work" python3 -B tests/rooms/capture.py
cmp "$work/work/RouteWork.swift" Sources/RE2PLAY/RouteWork.swift
RE2PLAY_PHASE_DIR="$work/check" python3 -B tests/rooms/capture.py
RE2PLAY_PHASE_DIR="$work/check" swift test -c release --filter NativeDriverTests
```
