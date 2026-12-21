"""Audit allocator calls, then separate game stimuli from expected slot assignments."""

import sys
from pathlib import Path


def choose(priority, slots):
    # 80081774 requires BOTH driver state and current ENVX to be clear.
    eligible = []
    for i, (state, level, p, age) in enumerate(slots):
        if not state and not level:
            return i, False
        if p <= priority:
            eligible.append((p, level, -age, i))
    return min(eligible)[3] if eligible else len(slots), True


def extract(path, out):
    calls = steals = 0
    effects = []
    music = []
    writes = set()
    owners = {}
    masks = {}
    for line in path.read_text().splitlines():
        a = line.split()
        if not a:
            continue
        if a[0] == "A":
            n, _, _, priority = map(int, a[1:5])
            slots = [tuple(map(int, s.split(","))) for s in a[5:]]
            if len(slots) != 22:
                raise ValueError("Unexpected voice pool")
            expected, full = choose(priority, slots)
        elif a[0] == "B":
            if n != int(a[1]) or expected != int(a[3]):
                raise ValueError(f"Allocator mismatch at {n}")
            calls += 1
            steals += int(full)
        elif a[0] == "R":
            masks[int(a[1])] = int(a[3])
        elif a[0] == "V":
            n, slot, seq, bank, _, key, level = map(int, a[1:])
            if not level or not 480 <= n < 7920 or slot >= 22 or (n, slot) in writes:
                continue
            writes.add((n, slot))
            if n < 720:
                owners[slot] = int(seq == 1)
                continue
            if seq == 33 and bank == 3:
                effects.append((n, key))
            elif seq == 1 and bank == 5:
                if n >= 3600:
                    previous = masks[n - 1] >> slot & 1
                    if owners.get(slot) != previous:
                        raise ValueError(f"Wrong owner at {n}")
                    music.append((slot, previous))
            else:
                raise ValueError(f"Unknown source at {n}")
            owners[slot] = int(seq == 1)
    if (len(music), len(effects), calls, steals) != (294, 441, 1018, 4):
        raise ValueError((len(music), len(effects), calls, steals))
    for name, data in [("effects", effects), ("slots", music)]:
        (out / (name + ".txt")).write_text("".join(f"{a} {b}\n" for a, b in data))


if __name__ == "__main__":
    extract(Path(sys.argv[1]), Path(sys.argv[2]))
