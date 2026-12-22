"""Separate Kendo motion, RNG, queue and CPU errors on the assisted SLUS_007.48 run."""

import sys
from collections import Counter, defaultdict
from pathlib import Path
from random import Random
from statistics import median

from kendo import rows

# Request table reached through 0x800DBB84. Channel, priority, protect on ties.
RULES = {
    0: (4, 1, True),
    1: (2, 1, False),
    3: (4, 3, False),
    4: (4, 1, False),
    9: (2, 3, False),
    10: (5, 3, True),
    11: (5, 1, True),
    12: (5, 3, True),
    13: (5, 2, True),
}
LIFE = {60: 58, 61: 40, 63: 44, 64: 52, 69: 31, 70: 100, 71: 198, 72: 87, 73: 99}
PERIOD = 720 * 263 * 2146
START, END = 3600, 7920


def flush(requests, limit=END):
    queues = defaultdict(dict)
    for n, key in requests:
        channel, priority, protect = RULES[key]
        q = queues[n]
        old = q.get(channel)
        if old is None or priority > old[0] or (priority == old[0] and not protect):
            q[channel] = priority, key
    return [
        (n + 3, 60 + q[ch][1])
        for n, q in sorted(queues.items())
        for ch in sorted(q, reverse=True)
        if 720 <= n + 3 < limit
    ]


def advance(seed):
    high = (seed >> 7) & 255
    return high << 8 | ((seed + high) & 255)


def vocal(pc, value):
    # Return addresses at the random draws, not the later sound calls.
    if pc == 0x8010F2CC:
        return 10 + (value & 1)
    if pc == 0x8010F7A4:
        return 11 - (value & 1)
    if pc in (0x8010FDCC, 0x801110F4):
        return 13 - (value & 1)
    if pc == 0x801105F8 and not value & 3:
        return 11
    if pc == 0x80110F9C and value & 1:
        return 12
    if pc == 0x8010EC5C and not value & 31:
        return 10
    if pc == 0x8010EC70 and not value & 31:
        return 11
    return None


def switches(motion):
    # Retain only clip entries and exits. A fall/get-up animation holds
    # its final frame. The two bite cycles wrap like a walking animation.
    runs = []
    for actor, frames in motion.items():
        last = None
        for n, clip, pos, size in frames:
            if last is None or clip != last or n != runs[-1][1]:
                runs.append([n, n, actor, clip, pos, size])
            runs[-1][1] = n + 2
            last = clip
    return sorted(runs)


def animate(runs, markers):
    events = []
    for begin, end, actor, clip, pos, size in runs:
        for n in range(begin, end, 2):
            key = markers.get((clip, pos))
            if key is not None:
                events.append((n, actor, key))
            if (clip, pos) == (112, 15):
                events.append((n, actor, 3))
            pos = (
                pos + 1
                if pos + 1 < size
                else (0 if clip <= 6 or clip == 112 else size - 1)
            )
    return sorted(events)


def load(effects):
    # Approximate the change in flush cost relative to music alone.
    delta = Counter()
    for n, key in effects:
        delta[n] += 1046
        end = n + LIFE[key]
        for q in range(n, end + 1):
            delta[q] -= 20
            if n < q <= end - (15 if key == 60 else 0):
                delta[q] -= 21
    return delta


def clock(on, delta, *, check_base=False):
    origin = on[480] // 1536 * 1536
    base = {}
    for n in set(SCORE):
        base[n] = int(
            median(
                on[n + 720 * i] - origin - i * PERIOD - delta[n + 720 * i]
                for i in range(4)
            )
        )
    if check_base and [base[n] for n in sorted(base)] != BASE:
        raise ValueError("Calibration changed", [base[n] for n in sorted(base)])
    return [
        base[n] + i * PERIOD + delta[n + 720 * i] for i in range(4, 10) for n in SCORE
    ]


# Median KON clock from bodies 1-4 with estimated effect work removed.
# One value per distinct attack update, including simultaneous layers.
BASE = [
    135457375,
    147871250,
    160853984,
    173269200,
    203182807,
    237045954,
    266395363,
    266958168,
    270913063,
    273731901,
    300259126,
    301386331,
    311545530,
    312109908,
    313242837,
    338640228,
    342588907,
    347105684,
    351059531,
    355571517,
    403542622,
    406368323,
    478045024,
    482559085,
    486509829,
    491027083,
    494976752,
    499492952,
]
SCORE = [r[9] for r in rows if 720 <= r[9] < 1440]


def synthetic(trials):
    """Four independent walkers with occasional pursuit, attack and recovery."""
    rng = Random(0x524532)
    events = []
    limit = (trials + 5) * 720

    def walk(n, length, period, left, right):
        phase = rng.randrange(period)
        for pos, key in ((left, 1), (right, 0)):
            for t in range((pos - phase) % period, length, period):
                events.append((n + 2 * t, key))
        return n + 2 * length

    # One walker uses the alternate gait. Start at independent phases.
    for alternate in (True, False, False, False):
        n = 720 - 2 * rng.randrange(600)
        while n < limit:
            n = walk(
                n,
                rng.randrange(120, 600),
                *((54, 28, 49) if alternate else (65, 20, 62)),
            )
            events.append((n, rng.choice((10, 11))))
            n = walk(
                n,
                rng.randrange(20, 120),
                *((55, 20, 46) if alternate else (60, 26, 52)),
            )
            if rng.randrange(2):
                continue
            # Five wind-up frames, two bites, withdrawal, fall and rise.
            events.extend(
                [
                    (n + 40, 3),
                    (n + 116, 3),
                    (n + 174, 4),
                    (n + 192, 0),
                    (n + 202, rng.choice((12, 13))),
                    (n + 228, 4),
                    (n + 264, 4),
                ]
            )
            n += 204 + 2 * rng.randrange(40, 220)
            events.append((n + 96, 0))
            n += 162
    fx = flush(events, limit)
    delta = load(fx)
    base = dict(zip(sorted(set(SCORE)), BASE))
    cycles = [base[n] + delta[n + 720 * i] for i in range(4, 4 + trials) for n in SCORE]
    return fx, cycles


def forecast(out):
    out.mkdir(parents=True, exist_ok=True)
    fx, cycles = synthetic(1024)
    print("Simulated starts per body", sum(n >= START for n, k in fx) / 1024)
    write(out, "forecast", fx, cycles)


def write(out, name, fx, cycles):
    for suffix, data in [("fx", fx), ("clock", enumerate(cycles))]:
        (out / f"{name}-{suffix}.txt").write_text(
            "".join(f"{a} {b}\n" for a, b in data)
        )


def audit(path, out):
    markers = {}
    motion = defaultdict(list)
    requests = []
    calls = []
    ticks = []
    on = {}
    entry = {}
    scan = {}
    for line in path.read_text().splitlines():
        a = line.split()
        if not a:
            continue
        tag = a[0]
        if tag == "D":
            clip, pos, key = map(int, a[1:])
            markers[clip, pos] = key
        elif tag == "M":
            n, b, clip, pos, size = map(int, a[1:])
            if START - 3 <= n < END - 3:
                motion[b].append((n, clip, pos, size))
        elif tag == "Z":
            requests.append((int(a[1]), int(a[2]), int(a[3]), int(a[4], 16)))
        elif tag == "Q":
            ticks.append(int(a[1]))
        elif tag == "G" and START - 3 <= int(a[1]) < END - 3:
            calls.append((int(a[1]), int(a[2], 16), int(a[3])))
        elif tag == "T":
            on[int(a[1])] = int(a[2])
        elif tag == "J":
            entry[int(a[1])] = int(a[2])
        elif tag == "L":
            n, busy, live = map(int, a[1:])
            # System Python 3.9 predates int.bit_count.
            scan[n] = 20 * f"{busy:b}".count("1") + 21 * f"{live:b}".count("1")

    def later(n):
        return START <= n + 3 < END

    expected = [
        tuple(map(int, line.split()))
        for line in (out / "effects.txt").read_text().splitlines()
    ]
    actual = flush((n, k) for n, b, k, pc in requests)
    if actual != expected or len(actual) != 441:
        raise ValueError("Effect queue mismatch")
    if [n for n in ticks if later(n)] != list(range(3598, 7917, 2)) or len(motion) != 4:
        raise ValueError("Unexpected actor cadence")
    runs = switches(motion)
    movement = animate(runs, markers)
    observed = [
        (n, b, k)
        for n, b, k, pc in requests
        if later(n) and pc in (0x80016058, 0x8010F8F4)
    ]
    if Counter(movement) != Counter(observed):
        raise ValueError(
            "Animation mismatch",
            Counter(movement) - Counter(observed),
            Counter(observed) - Counter(movement),
        )
    # A second enemy enters a reaction on the same actor pass, or the next
    # pass if it was already serviced. This is retrospective, not an AI test.
    reactions = {
        n
        for n, _, _, clip, pos, _ in runs
        if clip == 104 or (clip == 113 and pos >= 22)
    }
    contacts = [
        (n + 14, 4)
        for n, end, _, clip, pos, _ in runs
        if clip == 113
        and pos == 0
        and n + 14 < end
        and reactions.intersection((n + 14, n + 16))
    ]
    if len(calls) != 801 or len(runs) != 117:
        raise ValueError("Unexpected gameplay schedule")
    seed = calls[0][2]
    special = []
    first = None
    voices = []
    for n, pc, check in calls:
        if seed != check:
            raise ValueError("Unexpected RNG reset")
        seed = advance(seed)
        if pc == 0x8010F9DC:
            first = (n, seed & 255)
        elif pc == 0x8010F9E4:
            if not first or first[0] != n:
                raise ValueError("Missing first withdrawal draw")
            if ((first[1] >> (seed & 3)) & 15) == 0:
                special.append((n, 9))
            first = None
        key = vocal(pc, seed)
        if key is not None:
            voices.append((n, key))
    spoken = [(n, k) for n, b, k, pc in requests if later(n) and k >= 10]
    if voices != spoken:
        raise ValueError("Vocal mismatch", voices, spoken)
    print(
        len(runs),
        "runs",
        len(movement),
        "movement and bite requests",
        len(calls),
        "draws",
        len(voices),
        "vocals",
    )
    reconstructed = [(n, k) for n, b, k in movement] + contacts + voices + special
    if Counter(reconstructed) != Counter(
        (n, k) for n, b, k, pc in requests if later(n)
    ):
        raise ValueError("Request mismatch")
    print(len(contacts), "contact sounds", len(special), "special sounds")
    counts = Counter(n for n, k in actual)

    def cost(n):
        return on[n] - entry[n] + scan[n]

    pairs = [
        (cost(n) - cost(n - 720)) / (counts[n] - counts[n - 720])
        for j in set(SCORE)
        for n in range(j + 720, START, 720)
        if counts[n] != counts[n - 720]
    ]
    if len(pairs) != 10 or set(pairs) != {1046}:
        raise ValueError("Unexpected effect cost", pairs)
    print(len(pairs), "paired CPU comparisons", len(actual), "queued starts")
    # Two diagnostic controls. Never use later KON times to form predictions.
    for name in ("scan", "entry"):
        adjustment = {
            n: 1046 * counts[n]
            - scan[n]
            + (entry[n] - n * (PERIOD // 720) if name == "entry" else 0)
            for n in on
            if 720 <= n < END
        }
        write(out, name, actual, clock(on, adjustment))
    intro = [(n, k) for n, k in actual if n < START]
    moves = [(n, k) for n, b, k in movement]
    combined = intro + flush(reconstructed)
    if combined != actual:
        raise ValueError("Reconstructed order mismatch")
    for name, fx in [
        ("motion", intro + flush(moves)),
        ("draws", intro + flush(moves + voices)),
        ("queue", combined),
    ]:
        cycles = clock(on, load(fx), check_base=True)
        print(
            name,
            len(fx) - len(intro),
            "later effects",
            sum((Counter(fx) & Counter(actual)).values()) - len(intro),
            "matched",
        )
        write(out, name, fx, cycles)


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    if sys.argv[2:] != ["--forecast"]:
        audit(folder / "assist.log", folder)
    forecast(folder)
