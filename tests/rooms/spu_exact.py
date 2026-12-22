"""Isolate the shop score in two fresh private renders of SLUS_007.48."""

import os
import shutil
import sys
from pathlib import Path


def varint(value):
    if value < 128:
        return bytes([value])
    return bytes([value % 128 + 128]) + varint(value >> 7)


def muted_state(state):
    # Redux v5 CDRom.muted. Change only the temporary copy of the state.
    sys.path.insert(0, str(Path(os.environ["RE2PLAY_PSX_STUDY"]) / "tools"))
    from analyze_re2_retail_audio_checkpoint import field_map

    def message(cd):
        return varint(15 * 8 + 2) + varint(len(cd)) + cd

    cd = field_map(state)[15][1]
    if 18 in field_map(cd) or state.count(message(cd)) != 1:
        raise ValueError("Unexpected CD state")
    muted = state.replace(message(cd), message(cd + varint(18 * 8) + varint(1)))
    if field_map(field_map(muted)[15][1])[18][1] != 1:
        raise ValueError("CD mute failed")
    return muted


def capture(k, destination, replay):
    from driver import buttons, verify_stop

    destination.mkdir(mode=0o700)
    evidence = Path(os.environ["RE2PLAY_PSX_STUDY"]) / "evidence"
    original = next(evidence.glob("*-v28/*01200-state.pb"))
    state = k / "muted.pb"
    state.write_bytes(muted_state(original.read_bytes()))
    work = k / "kendo-prior"
    for mode in ["wet", "dry"]:
        replay(
            k,
            "prior",
            "v28",
            1200,
            7950,
            buttons,
            "kendo",
            "driver-" + mode,
            checkpoint=state,
        )
        verify_stop(work / "frames", False)
        shutil.copyfile(work / "output.raw", destination / (mode + ".raw"))
        work.rename(k / mode)


def pcm(audio, scale):
    import numpy as np

    # Only undo the host's documented integer-to-float conversion. Require
    # exact float32 round-trip before accepting a sample as 16-bit PCM.
    values = np.rint(audio * scale)
    if not (
        np.all(np.isfinite(values))
        and values.min() >= -32768
        and values.max() <= 32767
        and np.array_equal(values.astype("<f4") / np.float32(scale), audio)
    ):
        raise ValueError("Not a single normalized 16-bit stream")
    return values.astype("<i2")


def compare(capture, render, start=352800, stop=5820406):
    import hashlib

    import numpy as np
    from shop_score import aligned

    x, y = aligned(capture, render, min_padding=1)
    if min(len(x), len(y)) < stop:
        raise ValueError("Short capture")
    x = pcm(x[start:stop], 32768)
    y = pcm(y[start:stop], 32767)
    delta = np.abs(x.astype(np.int32) - y)
    different = np.flatnonzero(delta.any(axis=1))
    print(
        capture.name,
        len(x),
        "stereo frames,",
        len(different),
        "different, peak",
        delta.max(),
    )
    if different.size:
        raise ValueError("First differing frame in comparison", int(different[0]))
    print("PCM SHA-256", hashlib.sha256(y.tobytes()).hexdigest())


if __name__ == "__main__":
    if sys.argv[1] == "--street":
        directory = Path(sys.argv[2])
        compare(directory / "music.raw", directory / "street.raw", 0, 864 * 735)
        sys.exit(0)
    directory, render = map(Path, sys.argv[1:])
    compare(directory / "wet.raw", render / "timed.raw")
    compare(directory / "dry.raw", render / "timed-dry.raw")
