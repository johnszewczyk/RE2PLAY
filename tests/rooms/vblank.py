"""Re-execute one private machine state with an untimed instruction counter."""

import os
import shutil
import subprocess
import sys
from pathlib import Path

from actors import predict
from driver import buttons, verify_stop


def clock_state(state):
    sys.path.insert(0, str(Path(os.environ["RE2PLAY_PSX_STUDY"]) / "tools"))
    from analyze_re2_retail_audio_checkpoint import field_map, read_varint

    root = field_map(state.read_bytes())
    regs = field_map(root[4][1])
    counter = field_map(field_map(root[10][1])[1][1])
    cycle, line = regs[7][1], counter[8][1]
    if counter[7][1] != 2146 or not 0 <= cycle - line < 2146:
        raise ValueError("Expected NTSC scanline counter")
    offset = 0
    for _ in range(13):
        status, offset = read_varint(regs[2][1], offset)
    hardware = field_map(root[3][1])[4][1]
    mask = int.from_bytes(hardware[0x1074:0x1078], "little")
    return cycle, line, status, mask


def capture_cpu(k, destination, replay):
    destination.mkdir(mode=0o700)
    replay(k, "room", "v28", 1200, 982, buttons, "kendo", "driver-room")
    state = k / "kendo-room/room.pb"
    clock = clock_state(state)
    subprocess.run(
        [
            "clang++",
            "-std=c++17",
            "-O3",
            "-dynamiclib",
            Path(__file__).with_suffix(".cpp"),
            "-o",
            k / "vblank.dylib",
        ],
        check=True,
    )
    replay(
        k,
        "cpu",
        None,
        None,
        7920,
        {981: 0},
        "kendo",
        "driver-cpu",
        checkpoint=state,
        clock=clock,
    )
    work = k / "kendo-cpu"
    verify_stop(work / "frames", False, 7920)
    predict(work / "shop.ram", destination)
    shutil.copyfile(work / "cpu.txt", destination / "cpu.txt")
    schedule(destination, clock[1])


def schedule(folder, line):
    previous = line
    times = []
    waits = 0
    for i, row in enumerate((folder / "cpu.txt").read_text().splitlines(), 982):
        n, blank, pc, entry, epc, dispatch = row.split()
        blank, entry, dispatch = map(int, (blank, entry, dispatch))
        deadline = line + (i - 981) * 263 * 2146
        if not (
            int(n) == i
            and previous < deadline <= blank <= entry < dispatch
            and (int(pc, 16) == int(epc, 16) or entry > blank)
        ):
            raise ValueError("Invalid VBlank prediction", i)
        previous = dispatch
        waits += entry > blank
        times.append(f"{n} {dispatch}\n")
    if len(times) != 7920 - 982:
        raise ValueError("Incomplete CPU replay")
    (folder / "cpu-clock.txt").write_text("".join(times))
    print(len(times), "updates,", waits, "deferred interrupts")


def check_vectors(folder, log):
    """Use the uninterrupted reference only after closing the prediction run."""
    reference = {}
    for row in log.read_text().splitlines():
        tag, n, *values = row.split()
        if tag in ("V", "P", "I"):
            reference.setdefault((tag, int(n)), values)
    rows = (folder / "cpu.txt").read_text().splitlines()
    if len(rows) != 7920 - 982:
        raise ValueError("Incomplete CPU predictions")
    for i, row in enumerate(rows, 982):
        expected = [str(i)] + [v for tag in "VPI" for v in reference[tag, i]]
        if row.split() != expected:
            raise ValueError("First CPU divergence", row, expected)
    print(len(rows), "matched VBlanks, exception PCs, vector entry and dispatch cycles")
