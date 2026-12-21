"""Compare the two MAIN0F recordings with isolated SUB_1B programs."""

import os
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from audit import features, re2_bgm, render


def compare(tmp):
    root = Path(os.environ["RE2PLAY_TEST_BGM_DIR"])
    exe = tmp / "render"
    modules = ["BGMParser", "RE2BGMSynthesizer", "RE2VABDecoder", "RE2SAPDecoder"]
    subprocess.run(
        [
            "swiftc",
            "-O",
            *[f"Sources/RE2PLAY/{m}.swift" for m in modules],
            "tests/sub-study/main.swift",
            "-o",
            exe,
        ],
        check=True,
    )
    os.environ["RE2PLAY_STUDY_PITCH"] = "0"
    source = (root / "SUB_1B.BGM").read_bytes()
    vh = re2_bgm.parse_bgm_footer(source)["vh_off"]
    assert [i for i in range(128) if source[vh + 32 + 16 * i]] == [0, 1]
    renders = {}
    for label, mute in [("both", None), ("0 only", 1), ("1 only", 0)]:
        # Silence the other packed program's tones in a disposable copy.
        data = bytearray(source)
        if mute is not None:
            for slot in range(16):
                data[vh + 0x820 + mute * 512 + slot * 32 + 2] = 0
        path = tmp / "trial.BGM"
        path.write_bytes(data)
        renders[label] = features(*render(exe, path, "0"))
    for name in ["MAIN0F", "MAIN0F_1"]:
        ref = features(*render(exe, root / (name + ".SAP")))
        # Choose one offset on the mixture, then hold it fixed for both layers.
        mix = renders["both"]
        n = len(ref)
        start = int(
            np.argmax(
                [(mix[i : i + n] * ref).sum(1).mean() for i in range(len(mix) - n + 1)]
            )
        )
        print(
            name,
            start / 10,
            {
                k: round(float((x[start : start + n] * ref).sum(1).mean()), 4)
                for k, x in renders.items()
            },
        )


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as folder:
        compare(Path(folder))
