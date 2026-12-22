"""Predict shop effects and music timing from one initial gameplay state."""

import hashlib
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path
from statistics import median

from zombies import LIFE, PERIOD, SCORE, flush, write

SEED = "72c7d44c4fb1e0b50e1e7df4a4d5b7969a5f94a27db26e7a95503f93b119faca"
# One calibrated cost per distinct score update in the first four bodies.
# No per-pass slots, effect schedules, KON cycles or latch outcomes.
BASE = [
    135457371,
    147871235,
    160853958,
    173269166,
    203182791,
    237045933,
    266395367,
    266958167,
    270913053,
    273731846,
    300259124,
    301386321,
    311545516,
    312109905,
    313242822,
    338640199,
    342588894,
    347105636,
    351059498,
    355571502,
    403542606,
    406368306,
    478044988,
    482559064,
    486509808,
    491027044,
    494976744,
    499492933,
]


def cost(effects):
    """Separate nonzero ENVX from the silent tail held by the driver."""
    delta = Counter()
    for n, key in effects:
        delta[n] += 1046
        end = n + LIFE[key]
        silent = end - (14 if key == 69 else 15)
        # Sweep at residue 5 can reclaim the slot a tick earlier.
        for tick in range(n, end - int(end % 16 == 5)):
            delta[tick] -= 20
            if n < tick < silent:
                delta[tick] -= 21
    return delta


def interventions(runner, seed):
    for mode, first, count in [
        ("no-enemy-contact", 2298, 32),
        ("no-zombie-pairs", 2328, 8),
        ("no-steering", 3458, 2),
        ("no-target-update", None, 0),
    ]:
        rows = subprocess.check_output(
            [runner, seed, mode], text=True, timeout=60
        ).splitlines()
        bites = [
            int(a[1])
            for a in map(str.split, rows)
            if a[0] == "Z" and a[4] == "8010f8f4"
        ]
        print(mode, len(bites), "bites", bites[:1])
        if len(bites) != count or (bites and bites[0] != first):
            raise ValueError("Unexpected counterfactual", mode)
    control = subprocess.check_output([runner, seed, "control"], text=True, timeout=60)
    health = {
        int(a[1]): int(a[2])
        for a in map(str.split, control.splitlines())
        if a[0] == "H"
    }
    if (health[3637], health[3829]) != (0, -30):
        raise ValueError("Unexpected unassisted health")


def predict(seed, folder, *, check=False, legacy=False):
    if (
        seed.stat().st_size != 0x200000
        or hashlib.sha256(seed.read_bytes()).hexdigest() != SEED
    ):
        raise ValueError("Expected SLUS_007.48 shop state at update 982")
    with tempfile.TemporaryDirectory() as tmp:
        runner = Path(tmp) / "actors"
        subprocess.run(
            [
                "clang++",
                "-std=c++20",
                "-O2",
                Path(__file__).with_suffix(".cpp"),
                "-o",
                runner,
            ],
            check=True,
        )
        result = subprocess.run(
            [runner, seed], capture_output=True, text=True, timeout=60, check=True
        )
        if check:
            interventions(runner, seed)
    lines = result.stdout.splitlines()
    motors = [
        tuple(map(int, line.split()[1:])) for line in lines if line.startswith("W ")
    ]
    if [n for n, _, _ in motors] != list(range(982, 7918, 2)):
        raise ValueError("Incomplete motor stream")
    lines = [line for line in lines if not line.startswith("W ")]
    requests = [(int(a[1]), int(a[3])) for a in map(str.split, lines) if a[0] == "Z"]
    effects = flush(requests)
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    (folder / "motors.txt").write_text(
        "".join(f"{n} {int(bool(low or high))}\n" for n, low, high in motors)
    )
    (folder / "actors-fx.txt").write_text("".join(f"{n} {key}\n" for n, key in effects))
    if legacy:
        # Reproduce the older clock only in the comparison suite.
        delta = cost(effects)
        baseline = dict(zip(sorted(set(SCORE)), BASE))
        cycles = [
            baseline[n] + i * PERIOD + delta[n + 720 * i]
            for i in range(4, 10)
            for n in SCORE
        ]
        write(folder, "actors", effects, cycles)
    print("Predicted", len(requests), "requests,", len(effects), "effect starts")
    return lines, effects


def verify(prediction, log, effects_file):
    """The reference is opened only after both prediction files are written."""
    lines, effects = prediction
    expected = []
    on = {}
    entry = {}
    for line in log.read_text().splitlines():
        a = line.split()
        if not a:
            continue
        if a[0] in ("E", "G", "Z") and 982 <= int(a[1]) < 7918:
            expected.append(line)
        if a[0] == "T":
            on[int(a[1])] = int(a[2])
        if a[0] == "J":
            entry[int(a[1])] = int(a[2])
    if lines != expected:
        for x, y in zip(lines, expected):
            if x != y:
                raise ValueError("First actor divergence", x, y)
        raise ValueError("Actor stream length mismatch")
    full = [tuple(map(int, s.split())) for s in effects_file.read_text().splitlines()]
    if effects != [(n, k) for n, k in full if n >= 985]:
        raise ValueError("Wrong effect order")
    print("Matched", Counter(line[0] for line in lines))
    # Rebuild calibration from short runs only. Entry jitter varies by parity.
    delta = cost([(n, k) for n, k in full if n < 3600])
    jitter = {n: entry[n] - n * (PERIOD // 720) for n in range(720, 3600)}
    typical = [
        int(median(jitter[n] for n in range(720 + i, 3600, 2))) for i in range(2)
    ]
    origin = on[480] // 1536 * 1536

    def normalized(n):
        return on[n] - origin - delta[n] - jitter[n] + typical[n % 2]

    base = [
        int(median(normalized(n + i * 720) - i * PERIOD for i in range(4)))
        for n in sorted(set(SCORE))
    ]
    if base != BASE:
        raise ValueError("First four bodies no longer reproduce calibration")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("Usage: actors.py shop.ram output-directory")
    predict(Path(sys.argv[1]), Path(sys.argv[2]))
