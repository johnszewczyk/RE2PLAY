"""US Dual Shock retail bank investigation. See docs/retail-banks.md."""

import os
import re
import struct
import sys
from collections import Counter
from hashlib import sha256
from pathlib import Path

from unicorn import UC_ARCH_MIPS, UC_HOOK_CODE, UC_MODE_MIPS32, Uc
from unicorn.mips_const import (
    UC_MIPS_REG_A0,
    UC_MIPS_REG_A1,
    UC_MIPS_REG_A2,
    UC_MIPS_REG_A3,
    UC_MIPS_REG_PC,
    UC_MIPS_REG_RA,
    UC_MIPS_REG_SP,
    UC_MIPS_REG_V0,
)

sys.path.insert(0, ".")
from re2_bgm import parse_bgm_footer, parse_sequence

if not __debug__:
    raise RuntimeError("Run with assertions enabled")
study = Path(os.environ["RE2PLAY_PSX_STUDY"])
pc = Path(os.environ["RE2PLAY_TEST_BGM_DIR"])
disc = study / "assets/Disc 1"
capture = (
    study / "evidence/retail-rpd-kendo-clean-cutscene-back-exit-probe-20261101-v25"
)
base = 0x80000000


def checked(path, digest):
    d = path.read_bytes()
    assert sha256(d).hexdigest() == digest, path
    return d


def bgm(name):
    path = name + ".BGM"
    d = (disc / "COMMON/SOUND" / path).read_bytes()
    assert d == (pc / path).read_bytes(), name
    return d


def word(d, offset):
    return struct.unpack_from("<I", d, offset)[0]


def verify(ram):
    exe = checked(
        disc / "SLUS_007.48",
        "e576348f64d015ecff6e1ce875a8924ee252ba7f3f9478b0917cbbdeb97db441",
    )
    assert word(exe, 0x18) == base + 0x10000
    for i, j in [
        (0x57E20, 0x57EF0),
        (0x5A414, 0x5BA28),
        (0x7A4FC, 0x7F100),
        (0x82754, 0x85800),
    ]:
        assert exe[i - 0xF800 : j - 0xF800] == ram[i:j]
    tbl = checked(
        disc / "COMMON/DATA/INIT_TBL.DAT",
        "1fbfb17e3c7df746d36173f80a7a9f0d936cbfa965e81c88bd97e329b12b2bf8",
    )
    assert tbl == (study / "assets/Disc 2/COMMON/DATA/INIT_TBL.DAT").read_bytes()
    assert ram[0xD46D0:0xD47EC] == tbl[0x22C:0x348]
    assert word(ram, 0xDFD64) == base + 0xD46D2 and ram[
        0xD7856:0xD7858
    ] == bytes.fromhex("41c0")
    starts = list(ram[0xA80B0:0xA80B7]) + [142]
    assert starts == [0, 31, 61, 77, 96, 108, 134, 142]
    for slot in range(6):
        start = 0x22C + slot * 0x798
        entries = tbl[start : start + 284]
        assert len(entries) == 284
        pairs = {
            f"{s}{i - starts[s-1]:02X}": entries[2 * i : 2 * i + 2].hex()
            for s in range(1, len(starts))
            for i in range(starts[s-1], starts[s])
            if entries[2 * i + 1] & 63 in (0, 27, 29, 54)
        }
        print("table", slot, pairs)
        assert not any(x & 63 in (27, 29) for x in entries[1::2])
        if slot < 4:
            assert pairs["101"] == pairs["215"] == "41c0"
        if slot == 2:
            assert pairs["410"] == "14f6"
    # Include unaligned byte candidates as a conservative check across parser gaps.
    files = list(study.glob("assets/Disc */PL*/RDT/*.RDT"))
    assert len(files) == 500
    for path in files:
        d = path.read_bytes()
        offsets = struct.unpack_from("<23I", d, 8)
        for start in offsets[16:18]:
            if not start:
                continue
            end = min([i for i in offsets if i > start] + [len(d)])
            for m in re.finditer(
                rb"(?=(\x57.[\x00-\x1e][\x01-\x07]....))", d[start:end], re.DOTALL
            ):
                assert (m[1][5] | m[1][7]) & 63 not in (27, 29), (path, m[1])
    assert ram[0xD4C4D:0xD4C4F] == bytes([5, 6])
    assert word(ram, 0xD5270 + 5 * 4) == word(ram, 0xD75B4) == base + 0x1F2F6C
    assert word(ram, 0xD5270 + 6 * 4) == word(ram, 0xD75B8) == base + 0x1ED3D4
    state = checked(
        capture / "resume-frame-03600-state.pb",
        "f24eed8b633a97fe887ddc55ee1e55751280048aad99e22f4a0906a3ab1ba8e8",
    )
    # Reuse the study's PCSX-Redux protobuf reader.
    sys.path.insert(0, str(study / "tools"))
    from analyze_re2_retail_audio_checkpoint import decode_spu

    _, spu, _ = decode_spu(state)
    main = bgm("MAIN01")
    f = parse_bgm_footer(main)
    assert ram[0x1F2E00:0x1F2F6C] == main[: f["vh_off"]]
    wave = main[f["vb_off"] : f["footer"]]
    assert spu[0x42FC0 : 0x42FC0 + len(wave)] == wave
    for i in range(11):
        off = 32 + 16 * i
        assert (
            ram[0x1F2F6C + off : 0x1F2F6C + off + 8]
            == main[f["vh_off"] + off : f["vh_off"] + off + 8]
        )
    assert word(ram, 0xEA254) == base + 0xE8820
    assert word(ram, 0xE8820) == base + 0x1ECE10 and ram[0xE8846] == 6
    print("Matched Kendo table, sequence pointers and MAIN01 SPU bytes", len(wave))


def replay(ram, name):
    src = bgm(name)
    f = parse_bgm_footer(src)
    seq = src[: f["vh_off"] if name == "MAIN0F" else f["seq_offsets"][1]]
    notes = [e[3] for e in parse_sequence(seq, 0, len(seq))["events"] if e[1] == "on"]
    u = Uc(UC_ARCH_MIPS, UC_MODE_MIPS32)
    u.mem_map(0, 0x200000)
    u.mem_write(0, ram)
    rd = u.reg_read
    wr = u.reg_write

    def run(pc, *args):
        for i, x in enumerate(args):
            wr(UC_MIPS_REG_A0 + i, x)
        wr(UC_MIPS_REG_SP, base + 0x1FF000)
        wr(UC_MIPS_REG_RA, base + 0x1000)
        u.emu_start(base + pc, base + 0x1000, count=50000)
        assert rd(UC_MIPS_REG_PC) == base + 0x1000
        return rd(UC_MIPS_REG_V0)

    def command(addr):
        u.mem_write(0x401C, struct.pack("<I", base + addr))
        assert run(0x57E20, base + 0x4000) == 1
        assert word(u.mem_read(0x401C, 4), 0) == base + addr + 6

    handle = 0 if name == "MAIN0F" else 1
    bank = 5 + handle
    if name == "SUB_00":
        bank = 5  # Expected after CC0, checked at every note.
        assert ram[0x1ECE00 : 0x1ECE00 + len(seq)] == seq
        room = (disc / "PL0/RDT/ROOM1010.RDT").read_bytes()
        block = room[0x20EA:0x20FE]
        assert (
            ram.count(block) == 1
            and block.hex() == "510002005a00510101005a4157000101ff000000"
        )
        addr = ram.index(block)
        command(addr)
        command(addr + 6)
        # The MAIN stop command also writes master volume 90 - 1.
        assert u.mem_read(0x1f2f84, 2) == bytes([89, 64])
        assert word(u.mem_read(0xE88B8, 4), 0) & 1
    else:
        # Controlled header-only trials. No disc I/O, DMA or SPU synthesis.
        main = bgm("MAIN14" if name == "SUB_36" else "MAIN0F")
        mf = parse_bgm_footer(main)
        main_size = mf["footer"] - mf["vb_off"]
        address = 0x42FC0 + (main_size if handle else 0)
        assert address + f["footer"] - f["vb_off"] - 4 <= 0x42FC0 + 0x38800
        u.mem_write(0x1ECE00, seq)
        u.mem_write(0x140000, src[f["vh_off"] : f["vb_off"]])
        run(0x84EC0, bank)
        assert run(0x85368, base + 0x140000, bank, address) == bank
        # Simulate transfer completion and publish the header to game controls.
        u.mem_write(0xDCC68 + bank, b"\1")
        u.mem_write(0xD75B4 + handle * 4, struct.pack("<I", base + 0x140000))
        run(0x7C6E8, handle, bank, base + 0x1ECE00)
        if name == "MAIN0F":
            block = (disc / "PL0/RDT/ROOM4000.RDT").read_bytes()[0x1728:0x1734]
            assert block.hex() == "510000015b4151000002651f"
            u.mem_write(0x5000, block)
            command(0x5000)
            command(0x5006)
            assert u.mem_read(0x140021, 1) == bytes([90]) and u.mem_read(
                0x140031, 1
            ) == bytes([100])
    hits = []

    def key(u, pc, size, user):
        hits.append(
            [rd(UC_MIPS_REG_A1), rd(UC_MIPS_REG_A2), rd(UC_MIPS_REG_A3), None, None]
        )

    def bounds(u, pc, size, user):
        # Empty trailing programs get the first out-of-range packed index.
        if rd(UC_MIPS_REG_V0) == 0:
            assert u.mem_read(0xDCC30, 1)[0] == 0
            hits[-1][3:] = [0, u.mem_read(0xDCC3A, 1)[0]]

    def tones(u, pc, size, user):
        hits[-1][3:] = [rd(UC_MIPS_REG_V0), u.mem_read(0xDCC3A, 1)[0]]
        # Return after tone lookup, before hardware voice allocation.
        wr(UC_MIPS_REG_PC, base + 0x82CA0)

    for pc, cb in [(0x80082754, key), (0x800828E8, bounds), (0x80082920, tones)]:
        u.hook_add(UC_HOOK_CODE, cb, begin=pc, end=pc)
    for _ in range(2000):
        run(0x7E474, handle, 0)
        if len(hits) == len(notes):
            break
    assert [x[2] for x in hits] == notes
    assert all(b == bank and n in (0, 1) for b, _, _, n, _ in hits)
    counts = Counter((prog, n, vol) for _, prog, _, n, vol in hits)
    print(
        name,
        "bank",
        bank,
        "(program, tones, volume): attacks",
        dict(sorted(counts.items())),
    )
    return (len(hits), sum(x[3] for x in hits), sum(x[3] and x[4] > 0 for x in hits))


if __name__ == "__main__":
    ram = checked(
        capture / "resume-frame-03600-ram.bin",
        "7f2aaf72e8079b43e2ba708d831fc4941657d3ed0739d777821701302061ad6e",
    )
    verify(ram)
    for name, expected in {
        "SUB_00": (93, 93, 93),
        "SUB_1B": (238, 138, 0),
        "MAIN0F": (238, 138, 138),
        "SUB_1D": (110, 56, 56),
        "SUB_36": (110, 110, 110),
    }.items():
        assert replay(ram, name) == expected
