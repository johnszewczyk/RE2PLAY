"""Dry room renders vs SAPs. Run at project root with RE2PLAY_TEST_BGM_DIR."""

import csv
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

sys.path.insert(0, "tests/sub-study")
from audit import features, measure, render

root = Path(os.environ["RE2PLAY_TEST_BGM_DIR"])
os.environ["RE2PLAY_STUDY_PITCH"] = "1"


def build(folder, name, modules):
    exe = folder / name
    core = ["BGMParser", "RE2VABDecoder", "RE2BGMSynthesizer"]
    subprocess.run(
        [
            "swiftc",
            "-O",
            "-whole-module-optimization",
            *[f"Sources/RE2PLAY/{m}.swift" for m in core + modules],
            f"tests/{name}/main.swift",
            "-o",
            exe,
        ],
        check=True,
    )
    return exe


def compare(rooms, tool, out):
    refs = {}
    baseline = {}

    def synth(name):
        if name not in baseline:
            stem, index = name.split(".")
            donor = [root / "MAIN01.BGM"] if stem == "SUB_00" else []
            baseline[name] = features(
                *render(tool, root / (stem + ".BGM"), str(int(index) - 1), *donor)
            )
        return baseline[name]

    def score(x, y):
        _, cos, lag, _ = measure(x, y)
        n = min(len(x), len(y))
        return [
            round(float((x[:n] * y[:n]).sum(1).mean()), 5),
            round(float(cos), 5),
            lag * 100,
        ]

    writer = csv.writer(out, lineterminator="\n")
    writer.writerow(
        [
            "example",
            "preset",
            "levels",
            "sap",
            "standard_zero",
            "standard_fit",
            "standard_lag_ms",
            "room_zero",
            "room_fit",
            "room_lag_ms",
        ]
    )
    with subprocess.Popen([rooms, root], stdout=subprocess.PIPE) as child:
        while line := child.stdout.readline():
            room, label, key, names, size, _ = line.decode().rstrip().split("\t")
            raw = child.stdout.read(int(size))
            assert len(raw) == int(size)
            x = features(np.frombuffer(raw, "<i2").reshape(-1, 2).mean(1), 44100)
            if not names:
                writer.writerow([room, label, key, "", "", "", "", "", "", ""])
            for name in filter(None, names.split(",")):
                if name not in refs:
                    refs[name] = features(*render(tool, root / (name + ".SAP")))
                y = refs[name]
                old = (
                    score(synth(key.split("@")[0]), y)
                    if "+" not in key
                    else ["", "", ""]
                )
                writer.writerow([room, label, key, name, *old, *score(x, y)])
            out.flush()
        assert child.wait() == 0


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        rooms = build(
            Path(tmp),
            "rooms",
            ["RoomMixer", "RoomEvidence", "SUBEvidence", "RE2LoopPlan"],
        )
        tool = build(Path(tmp), "sub-study", ["RE2SAPDecoder"])
        with Path(sys.argv[1]).open("x") as out:
            compare(rooms, tool, out)
