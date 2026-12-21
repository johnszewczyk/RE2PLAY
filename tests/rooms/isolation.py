"""Score paired PCSX-Redux passes. No per-window alignment or resampling."""

import sys
from pathlib import Path

import numpy as np

rate = 44100
half = rate // 2
first = 32 * half
repeat = 709173
end = 1050 * 735


def load(path):
    return np.fromfile(path, "<f4").reshape(-1, 2).astype(float)


def interrupted(audio):
    # A run of exact stereo zeros in the active region indicates an SDL
    # underrun. The CD-only pass has a one-LSB mixer floor.
    middle = audio[360000:-1536]
    edges = np.flatnonzero(np.diff(np.r_[False, np.all(middle == 0, axis=1), False]))
    return len(middle) == 0 or np.any(edges[1::2] - edges[::2] >= 16)


def reference(folder, name):
    audio = load(folder / (name + ".raw"))
    if interrupted(audio):
        raise ValueError("Interrupted SDL capture: " + name)
    return audio


def align(needle, audio, begin, stop):
    # The emulator opens SDL before loading the state. Estimate one offset
    # for the entire recording using a fixed region of the first second.
    x = needle[begin:stop]
    lo = 320000 + begin
    y = audio[lo : 480000 + stop]
    size = 1 << (len(y) + len(x) - 1).bit_length()
    cross = np.fft.rfft(y, size, axis=0) * np.fft.rfft(x, size, axis=0).conj()
    dot = np.fft.irfft(cross.sum(1))[: len(y) - len(x) + 1]
    energy = np.r_[0, (y * y).sum(1).cumsum()]
    score = dot / np.sqrt(
        np.maximum(1e-15, (energy[len(x) :] - energy[: -len(x)]) * (x * x).sum())
    )
    offset = lo + int(score.argmax()) - begin
    if score.max() < 0.45:
        raise ValueError("Weak alignment, check the capture and SDL format")
    return audio[offset : offset + end]


def side(x):
    return (x[:, 0] - x[:, 1]) / 2


def stats(name, a, b):
    print(
        name,
        f"{len(a) / rate:.3f}s cosine {np.sum(a * b) / np.linalg.norm(a) / np.linalg.norm(b):.9f} relative RMS {np.linalg.norm(a - b) / np.linalg.norm(b):.7f}",
    )


def compare(folder, render, previous=None):
    x = load(render / "kendo.raw")
    wet = align(x, reference(folder, "wet"), 44100, 66150)
    prior = align(x, reference(folder, "prior"), 44100, 66150)
    # Align the CD-only control to a dialogue interval, independent of synth output.
    control = align(wet, reference(folder, "null"), 180000, 240000)
    if min(len(x), len(wet), len(control)) < end or len(prior) < rate:
        raise ValueError("Truncated replay")
    if np.max(abs(side(control))) > 1 / 32768:
        raise ValueError("CD control is not centered")
    quiet = abs(control[:first]).reshape(32, -1).max(1) < 1e-4
    if not quiet.any() or abs(control[repeat:end]).max() >= 1e-4:
        raise ValueError(
            "Control has no quiet windows or contains CD audio in the repeat"
        )
    take = np.repeat(quiet, half)
    print("Quiet half-seconds", np.flatnonzero(quiet))
    for name, signal in [
        ("current", x),
        ("baseline", load(previous / "kendo.raw") if previous else None),
    ]:
        if signal is None:
            continue
        stats(name + " stereo", signal[:first][take], wet[:first][take])
        stats(name + " side", side(signal[:first]), side(wet[:first]))
        stats(name + " loop", signal[repeat:end], wet[repeat:end])
    dry = load(render / "dry.raw")
    dry_ref = align(dry, reference(folder, "dry"), 44100, 66150)
    stats("dry stereo", dry[:first][take], dry_ref[:first][take])
    delta = side(prior[:rate]) - side(wet[:rate])
    print(
        "MAIN01 side difference RMS per 100 ms",
        np.sqrt(np.mean(delta.reshape(10, -1) ** 2, axis=1)),
    )


if __name__ == "__main__":
    compare(*map(Path, sys.argv[1:]))
