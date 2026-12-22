"""Score the long replay with one alignment for all versions and passes."""

import sys

import numpy as np
from isolation import load, side, stats


def aligned(capture, render, *, min_padding=2):
    y = load(capture)
    # SDL disk fills the unused suffix of an underrun period with zeros.
    # Keep interior silence and the startup prefix. The exact capture can
    # underrun by a single frame at the end of a 1024-frame period.
    edges = np.flatnonzero(np.diff(np.r_[False, np.all(y == 0, axis=1), False]))
    keep = np.ones(len(y), bool)
    for a, b in edges.reshape(-1, 2):
        if a and b % 1024 == 0 and b - a >= min_padding:
            keep[a:b] = False
    y = y[keep]
    x = load(render)
    # Use a single alignment inside the scored region. Earlier SDL stalls can
    # shift the long run before body five.
    a = 44100
    start = 2645668 if len(x) >= 7930 * 735 else a
    b = start + a
    segment = y[start : b + 140000]
    size = 1 << (len(segment) + a - 1).bit_length()
    cross = (
        np.fft.rfft(segment, size, axis=0)
        * np.fft.rfft(x[start:b], size, axis=0).conj()
    )
    dot = np.fft.irfft(cross.sum(1))[: len(segment) - a + 1]
    power = np.r_[0, (segment**2).sum(1).cumsum()]
    score = dot / np.sqrt(
        np.maximum(1e-16, (power[a:] - power[:-a]) * (x[start:b] ** 2).sum())
    )
    if not score.max() >= 0.9:
        raise ValueError("Weak alignment")
    offset = int(score.argmax())
    print("removed", int((~keep).sum()), "offset", offset)
    return x, y[offset:]


def compare(capture, *renders):
    x, y = aligned(capture, renders[0])
    a = 44100
    start = 2645668 if len(x) >= 7930 * 735 else a
    beats = [529176, 1058298, 1587422, 2116546, 2645668]
    if min(len(x), len(y)) < 3850 * 735:
        raise ValueError("Short capture")
    # Some overloaded runs also insert nonzero CD audio during stalls.
    # Check a clean interior passage on every pass without moving the offset.
    for beat in beats[:4] if start == a else []:
        section = slice(beat + 8 * a, beat + 9 * a)
        u, v = x[section], y[section]
        similarity = np.sum(u * v) / (np.linalg.norm(u) * np.linalg.norm(v))
        if not similarity > 0.9:
            raise ValueError(
                f"Unreliable comparison at {beat}. Check SDL stalls and timing before scoring."
            )
    if len(x) >= 7930 * 735:
        # These downbeats come from the longer health-assisted register trace.
        later = [2645668, 3174792, 3703914, 4233038, 4762160, 5291284, 5820406]
        if len(y) < later[-1]:
            raise ValueError("Short assisted capture")
        for start in later[:-1]:
            section = slice(start + 8 * a, start + 9 * a)
            u, v = x[section], y[section]
            if not np.sum(u * v) > 0.9 * np.linalg.norm(u) * np.linalg.norm(v):
                raise ValueError(f"Lost alignment at sample {start}")
        for render in renders:
            x = load(render)
            if len(x) < later[-1]:
                raise ValueError("Short render")
            print(render)
            for i in range(6):
                s = slice(later[i], later[i + 1])
                stats(f"body {5 + i} stereo", x[s], y[s])
            stats("all six", x[later[0] : later[-1]], y[later[0] : later[-1]])
        return
    for render in renders:
        x = load(render)
        if min(len(x), len(y)) < 3850 * 735:
            raise ValueError("Short capture")
        print(render)
        for label, start, stop in [
            ("startup", 0, 22050),
            ("MAIN01", 22050, 349864),
            ("tail", 349864, 352800),
            ("first 100ms", 352800, 357210),
            ("intro", 352800, beats[0]),
            *((f"body {i + 1}", beats[i], beats[i + 1]) for i in range(len(beats) - 1)),
            ("partial 5", beats[-1], 3850 * 735),
        ]:
            stats(label + " side", side(x[start:stop]), side(y[start:stop]))
            if start >= beats[0]:
                for i in range(start, stop - 4409, 4410):
                    u, v = side(x[i : i + 4410]), side(y[i : i + 4410])
                    if np.dot(u, v) < 0.99 * np.linalg.norm(u) * np.linalg.norm(v):
                        print("first window below 0.99 at", (i - start) / 44100)
                        break
            if start >= beats[1]:
                stats(label + " stereo", x[start:stop], y[start:stop])


if __name__ == "__main__":
    compare(*sys.argv[1:])
