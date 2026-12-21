"""Compare the first SUB_00 pass to a PCSX-Redux command and SPU trace."""

import csv
import os
import sys
import struct
from pathlib import Path
from collections import Counter

sys.path.insert(0, ".")
from re2_bgm import parse_sequence, parse_bgm_footer, parse_standard_vab

study = Path(os.environ["RE2PLAY_PSX_STUDY"])
sys.path.insert(0, str(study / "tools"))
from analyze_re2_retail_audio_checkpoint import decode_spu

root = Path(sys.argv[1])
sound = study / "assets/Disc 1/COMMON/SOUND"
main = (sound / "MAIN01.BGM").read_bytes()
sub = (sound / "SUB_00.BGM").read_bytes()
f = parse_bgm_footer(main)
bank = parse_standard_vab(main, f["vh_off"], f["vb_off"], f["footer"])
seq = parse_sequence(sub, 0, parse_bgm_footer(sub)["seq_offsets"][1])
wave = main[f["vb_off"] : f["footer"]]
ram = (root / "kendo/604.ram").read_bytes()
_, spu, voices = decode_spu((root / "kendo/604.pb").read_bytes())
assert spu[0x42FC0 : 0x42FC0 + len(wave)] == wave
assert ram[0x1ECE00 : 0x1ECE00 + seq["end_off"]] == sub[: seq["end_off"]]
assert struct.unpack_from("<I", ram, 0xD5284)[0] == 0x801F2F6C
assert ram[0x1F2F84] == 89 and ram[0xE8846] == 5
assert ram[0xD75C8] == 1 and ram[0xD75C0] == 2
assert struct.unpack_from("<HH", ram, 0xE8878) == (110, 110)
assert {7, 14} <= {
    v["voice"]
    for v in voices
    if v["on"] and v["leftVolume"] == 1437 and v["start"] == 0x4B5E0
}
events = [l.split() for l in (root / "kendo/frames").read_text().splitlines()]
cmd = [int(x[1]) for x in events if x[0] == "@" and x[2] == "80057e20"]
assert cmd == [475, 475]
notes = [
    (int(x[1]), int(x[5], 16), int(x[6], 16))
    for x in events
    if x[0] == "@" and x[2:5] == ["80082754", "1", "5"]
]
writes = {}
for x in events:
    if x[0] != "W":
        continue
    n, off, val = int(x[1]), int(x[2], 16), int(x[3])
    writes[n, off] = val
vol, prog, pan = {}, {}, {}
rows = []
for tick, kind, ch, a, b in seq["events"]:
    if kind == "pc":
        prog[ch] = a
    if kind == "cc" and a == 7:
        vol[ch] = b
    if kind == "cc" and a == 10:
        pan[ch] = b
    if kind != "on":
        continue
    frame, p, key = notes[len(rows)]
    assert (p, key) == (prog[ch], a)
    (tone,) = [
        t for t in bank["tones"] if t["prog"] == p and t["kmin"] <= key <= t["kmax"]
    ]
    address = 0x42FC0 + 8 * sum(bank["sizes"][: tone["vag"]])
    n = frame + 1
    candidates = [
        int(x[2], 16) // 16
        for x in events
        if x[0] == "W"
        and int(x[1]) == n
        and int(x[2], 16) % 16 == 6
        and x[5:9] == ["1", str(p), str(key), "5"]
    ]
    (v,) = candidates
    assert writes[n, 0x188 + 2 * (v // 16)] & (1 << (v % 16))
    start = writes[n, v * 16 + 6] * 8
    assert address == start, (address, start)
    l, r, pitch = [writes[n, v * 16 + i] for i in (0, 2, 4)]
    rows.append(
        [
            tick,
            p,
            key,
            b,
            vol[ch],
            pan[ch],
            tone["vol"],
            tone["pan"],
            frame,
            n,
            v,
            start,
            pitch,
            l,
            r,
        ]
    )
assert len(rows) == 93
assert notes[93][0] == 1439
print(
    "Timing error (frames)", Counter(r[9] - 475 - 1 - (r[0] * 5 + 7) // 8 for r in rows)
)
with Path("docs/kendo-voices.csv").open("w") as out:
    w = csv.writer(out, lineterminator="\n")
    w.writerow(
        "tick program note velocity cc7 cc10 tone_volume tone_pan request key_on voice spu_byte pitch left right".split()
    )
    w.writerows(rows)


# Reject a truncated route, input drift or an accidental change of branch.
def frames(name):
    return [line.split() for line in (root / name / "frames").read_text().splitlines()]


def states(log):
    return {int(x[0]): list(map(int, x)) for x in log if x[0].isdigit()}


table = []
windows = states(events)
assert [windows[i][2] for i in (1, 175, 356, 420, 604, 936)] == [2, 4, 2, 12, 9, 2]
assert windows[476][7:9] == [2, 1] and windows[476][16] == 6 and windows[477][16] == 5
assert windows[1680][8] == 1
assert writes[476, 0x18C] != 0 and writes[480, 0x188] == 0x7080
for name, keys in {
    "city": [1, 164, 165, 193, 236, 237],
    "init8": [1, 164, 165],
    "initial4": [536, 599, 758, 759, 787, 831, 930],
    "cityWalk": [165, 235, 263, 694, 722, 991, 1021],
    "reset2": [1, 106, 107, 600],
    "reset4": [1, 137, 139, 600],
    "kendo": [1, 175, 356, 420, 475, 476, 477, 480, 604, 936, 1440, 1680],
    "fade2": [84, 85, 87, 177],
}.items():
    log = frames(name)
    a = states(log)
    for i in keys:
        x = a[i]
        table.append([name, i, *x[1:5], x[6], *x[7:9], *x[10:14], x[16]])
    if name in ["city", "init8", "initial4"]:
        first = 759 if name == "initial4" else 165
        assert a[first - 1][11:14] == [0, 64, 0] and a[first][11:14] == [119, 50, 70]
        assert a[first - 1][7:9] == [1, 1]
    if name.startswith("reset"):
        final = 107 if name == "reset2" else 139
        assert a[1][6] == -32768 and a[1][7:9] == [2, 2]
        assert a[final - 1][7:9] == [0, 0] and a[final - 1][3:5] != [0, 0]
        assert a[final][2:5] == [0, 0, 0] and a[1][10:14] == a[600][10:14]
    if name == "city":
        reg = {(int(x[1]), int(x[2], 16)): int(x[3]) for x in log if x[0] == "W"}
        assert (
            a[193][2] == 1 and a[236][11:13] == [119, 50] and a[237][11:13] == [105, 85]
        )
        assert [reg[210, i] for i in (32, 34)] == [4747, 2990]
        assert all(
            (j, 32) not in reg and (j, 34) not in reg and not (reg.get((j, 396), 0) & 4)
            for j in range(211, 255)
        )
        assert reg[255, 396] & 4 and [reg[255, i] for i in (64, 66)] == [1434, 3227]
    if name == "fade2":
        fade = [
            (int(x[1]), int(x[3]))
            for x in log
            if x[0] == "W"
            and x[2] == "70"
            and x[5:9] == ["1", "5", "77", "5"]
            and 88 <= int(x[1]) <= 177
        ]
        assert [n for n, v in fade] == list(range(88, 178))
        assert all(
            v == (16383 * 89 * 62 // 16129 * (197 - n) // 127) ** 2 // 16383
            for n, v in fade
        )
        assert a[176][8] != 0 and a[177][8] == 0
        with Path("docs/kendo-fade.csv").open("w") as out:
            w = csv.writer(out, lineterminator="\n")
            w.writerow(["vsync", "voice7_left"])
            w.writerows(fade)
with Path("docs/scene-transitions.csv").open("w") as out:
    w = csv.writer(out, lineterminator="\n")
    w.writerow(
        "route vsync room_index cut x z hp_word_signed main_state sub_state main_master p0_vol p0_pan p1_vol sub_bank".split()
    )
    w.writerows(table)
