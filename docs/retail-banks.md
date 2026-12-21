# Retail bank selection for SUB_00, SUB_1B and SUB_1D

The US Dual Shock PlayStation driver selects MAIN01 for SUB_00 in the
Kendo room. All 93 attacks resolve. Neither SUB_1B nor SUB_1D switches
banks. Both have missing tones when opened on their own. They appear to be
unused variants in this build. Their intended use remains uncertain.

The relevant BGM files are identical between the supplied PC collection
and PlayStation Disc 1. No PC executable or live PC trace was available.
All addresses below refer to SLUS_007.48. The local PSX study's
`docs/psf-runtime-volume-investigation-20261028.md` identified the bank
open calls and its Kendo probes preserved the RAM used here. The new
experiment follows the room commands, bank selection and note resolution
in a copy of that memory.

## What the executable does

1. At 0x8005A414 the game copies 142 pairs into 0x800D46D0. At
   0x8005A444 it computes a pair pointer from the stage offsets at
   0x800A80B0 and the room number. The current pointer lives at 0x800DFD64.
   Each loader masks its ID with 0x3F. A byte of FF is a sentinel.
2. The calls to 0x80085368 at 0x8005ACC8 and 0x8005B0D8 request VAB
   IDs 5 and 6 respectively. MAIN starts at SPU offset 0x42FC0. SUB follows
   the MAIN wave data subject to a combined size check of 0x38800 bytes.
   The two SUB sequence handles are opened separately with the same VAB.
3. Sequence setup at 0x8007C724 stores the initial bank at sequence state
   offset 0x26. The CC0 branch at 0x8007C16C writes its value to that same
   byte at 0x8007C1FC. Bank selection is sequence-wide here. Program changes
   write a per-channel byte starting at 0x37. The note callback reads both
   at 0x8007C578 and passes them to 0x80082754.
4. Header opening assigns packed indices while walking program slots
   (0x800855A0). Empty trailing slots have an index equal to the program
   count. Key-on rejects these at 0x800828E8. For valid indices, 0x80084778
   selects tones by key range. There is no automatic MAIN lookup on failure
   along this path.

## Kendo evidence

The [full emulator replay](window-trace.md) now confirms active SUB_00
voices and bank 5 during the window attack. The investigation below
describes the earlier isolated driver test.

The retained v25 frame 3600 snapshot has the same full table as the first
INIT_TBL.DAT block. Room 101 points at 0x800D46D2 with bytes 41 C0,
giving MAIN01 and SUB_00. Room 215 also carries 41 C0 in the first four
blocks. The last all-zero pair in every block is ambiguous and excluded
from room claims.

Both sequence payloads match, the bank 5 header pointer is 0x801F2F6C
and all 118,416 MAIN01 wave bytes match the SPU dump at 0x42FC0.
SUB handle 1 starts on bank 6 with the cursor at 0x801ECE10. The saved
state precedes SUB event processing. It came from an emulator run with
an unrelated health override. The relevant code ranges match the disc
executable byte-for-byte.

ROOM1010.RDT offsets 0x20EA and 0x20F0 stop MAIN and start the first SUB
handle. The same command block occurs once in RAM. Replaying the two
commands via 0x80057E20 and dispatching sequence events via 0x8007E474
changes the bank to 5. Programs 5 through 10 receive 2, 18, 63, 6, 2 and
2 attacks respectively. Every attack resolves one tone at program volume
127. Stopping the MAIN sequence leaves its instruments available.

This is isolated instruction replay. It verifies which tones the driver
requests. The test steps events without real-time scheduling, stops voice
allocation after lookup and ends at the last expected attack. It does not
establish the audible mix or prove that this snapshot reached the trigger
through normal gameplay.

## Two apparent leftovers

The six INIT_TBL.DAT blocks begin at 0x22C with stride 0x798. Both discs
have identical tables. None selects SUB_1B or SUB_1D. The table-write
handler at 0x80057E98 ORs the two operand words and 0x8005B9F4 writes
the result. A conservative byte scan of the init and main script ranges
of all 500 RDTs found no candidate 0x57 command targeting a normal stage
and room with either SUB ID, even allowing unaligned matches. Other code,
overlays and alternate releases could still select them.

For the following controlled trials the harness opens each original VAB
header and initializes sequence 1 on a fresh copy of the checkpoint.
It simulates transfer completion. No actual room load is asserted.

| Trial | Bank | Attacks | Tone found | Tone with positive program volume |
| --- | ---: | ---: | ---: | ---: |
| SUB_1B | 6 | 238 | 138 | 0 |
| MAIN0F with room 400 controls | 5 | 238 | 138 | 138 |
| SUB_1D | 6 | 110 | 56 | 56 |
| SUB_36 sequence 1 | 6 | 110 | 110 | 110 |

**SUB_1B** shares MAIN0F's sequence and four tones. Program 2 has no
instrument for 100 attacks in either file. Programs 0 and 1 start at
volume zero. Room 400 selects MAIN0F in the first two table blocks.
ROOM4000.RDT at 0x1728 and 0x172E contains adjacent controls that set
these volumes to 90 and 100 when replayed. Code at 0x8005B974 interprets
nonzero parameters as one-based volume and pan values. The commands do
not create program 2. They demonstrate a mechanism for MAIN0F only.
RE2PLAY's preview currently ignores program gain, so it can sound even
when source program volumes are zero.

**SUB_1D** requests programs 3–9 against slots 0–6. Programs 7–9 lose
26, 14 and 14 attacks. SUB_36 sequence 1 has identical bytes and its
25 matching tone slots sit three programs higher with volume 80. The
third table block assigns room 410 the pair 14 F6, selecting MAIN14
and SUB_36. The usable variant has its own complete bank. Assigning
SUB_36 as a shared bank to SUB_1D would obscure that distinction.

## Exploratory PC recording comparison

The two short MAIN0F SAPs may isolate different layers. Choose a 100 ms
offset within the dry standard SUB_1B preview by maximizing mean spectral
cosine against the full SAP with both programs present. Hold that offset
fixed and mute each program's tones separately in temporary copies.

| SAP | Synth offset | Both | Only 0 | Only 1 |
| --- | ---: | ---: | ---: | ---: |
| MAIN0F | 10.4 s | 0.8232 | 0.8726 | 0.6934 |
| MAIN0F_1 | 25.9 s | 0.8207 | 0.7095 | 0.9289 |

The repeating source material makes offsets ambiguous. This comparison
does not identify a unique scene, authentic PC mix or missing instrument.

## Repeat locally

Run from the RE2PLAY root with Python, Unicorn 2.1.4, NumPy and Swift.
Set RE2PLAY_PSX_STUDY to the local US Dual Shock study root containing
assets, evidence and tools. Set RE2PLAY_TEST_BGM_DIR to the clean PC BGM
folder. The replay checks SHA-256 fingerprints before using the matching
executable, room table and checkpoint. The layer test uses temporary
files. No original game files or checkpoints are changed.

```sh
python3 -B tests/sub-study/structure.py
python3 -B tests/sub-study/retail.py
python3 -B tests/sub-study/layers.py
```

For script naming and channel conventions see the
[OpenBiohazard2 script definitions](https://pkg.go.dev/github.com/OpenBiohazard2/Bio2ScriptViewer/fileio#ScriptInstrSceBgmControl).
The executable, source bytes and controlled replays above establish the
specific bank and volume results.
