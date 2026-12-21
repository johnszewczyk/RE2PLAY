"""Compare stereo 44.1 kHz SDL captures and signed SPU mirror buffers."""

from pathlib import Path
import sys
import numpy as np

# Route, checkpoint VBlank, SPU channel, layer, relative VBlank, program, key.
cases = [
    ("kendo", 726, 1, "kendo", 222, 7, 37),
    ("kendo", 738, 1, "kendo", 222, 7, 37),
    ("kendo", 800, 1, "kendo", 312, 7, 37),
    ("kendo", 936, 3, "kendo", 365, 9, 64),
    ("city", 604, 1, "overlay", 3, 1, 36),
    ("city", 604, 3, "overlay", 63, 8, 36),
    ("city", 726, 3, "overlay", 93, 0, 60),
    ("city", 738, 3, "overlay", 93, 0, 60),
    ("city", 800, 3, "overlay", 243, 0, 60),
    ("city", 936, 1, "overlay", 393, 4, 62),
    ("city", 936, 3, "city", 400, 0, 60),
]


def mirror(route, frame, ch, layer, tick, program, key, folder):
    rows = Path(folder, layer + ".txt").read_text().splitlines()
    (index,) = [
        i
        for i, row in enumerate(rows)
        if list(map(int, row.split()[:3])) == [tick, program, key]
    ]
    y = np.fromfile(f"{route}/{frame}-{ch}.s16", "<i2").astype(float)
    x = np.fromfile(f"{folder}/{layer}-{index}.raw", "<f4").astype(float) * 32768
    expected = (frame - (475 if route == "kendo" else 536) - tick) * 735
    start = max(0, expected - 4 * 735)
    end = min(len(x) - 511, expected + 4 * 735)
    windows = np.lib.stride_tricks.sliding_window_view(x, 512)

    def fit(offsets):
        a = windows[offsets]
        corr = np.fft.irfft(np.fft.rfft(a) * np.fft.rfft(y).conj())
        error = (a * a).sum(1)[:, None] + y @ y - 2 * corr
        i, j = np.unravel_index(error.argmin(), error.shape)
        z = np.roll(y, j)
        return (
            offsets[i],
            j,
            (z @ a[i]) / np.sqrt((z @ z) * (a[i] @ a[i])),
            np.sqrt(max(0, error[i, j]) / (y @ y)),
        )

    return fit(np.arange(start, end))


def stereo(route, folder):
    y = (
        np.fromfile("clean/" + route + "/output.raw", "<f4")
        .reshape(-1, 2)
        .astype(float)
    )
    x = np.fromfile(folder + "/" + route + ".raw", "<f4").reshape(-1, 2).astype(float)
    n = 22050
    # Start near the expected resumed frame plus the 30-frame boot delay.
    base = ((475 if route == "kendo" else 536) + 30) * 735

    def peak(a, b):
        size = 1 << (len(a) + len(b) - 1).bit_length()
        dot = np.fft.irfft(
            (np.fft.rfft(b, size, axis=0) * np.fft.rfft(a, size, axis=0).conj()).sum(1)
        )[: len(b) - n + 1]
        energy = np.r_[0, (b * b).sum(1).cumsum()]
        r = dot / np.sqrt(np.maximum(1e-16, (energy[n:] - energy[:-n]) * (a * a).sum()))
        return r.argmax(), r.max()

    def align(i, centre, radius):
        first = centre + i - radius
        segment = y[first : centre + i + n + radius]
        if len(segment) < n:
            raise ValueError("Truncated stereo reference")
        lag, score = peak(x[i : i + n], segment)
        return centre - radius + lag, score

    starts = range(0, len(x) - n + 1, n)
    centre = int(np.median([align(i, base, 22050)[0] for i in starts]))
    return centre, np.array([align(i, centre, 735)[1] for i in starts])


if __name__ == "__main__":
    if not sys.argv[1:]:
        raise SystemExit(
            "Run from the capture directory, passing one or more render directories"
        )
    for d in sys.argv[1:]:
        print(d)
        print("route frame voice offset rotation cosine relative_RMS_error")
        for case in cases:
            print(*case[:3], "%d %d %.8f %.8f" % mirror(*case, d))
        print("route offset windows median mean peak")
        for route in ["kendo", "city"]:
            centre, r = stereo(route, d)
            print(
                route,
                centre,
                len(r),
                "%.5f %.5f %.5f" % (np.median(r), r.mean(), r.max()),
            )
