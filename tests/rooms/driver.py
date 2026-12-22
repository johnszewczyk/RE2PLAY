"""Verify Kendo driver predictions against held-out SPU snapshots."""

import os
import shutil
import sys
from pathlib import Path
from statistics import median

from actors import predict, verify
from competition import extract
from kendo import rows
from zombies import audit, forecast

period = 720 * 263 * 2146


def snapshots():
    return sorted(
        {r[9] + 720 * i + 1 for r in rows if 720 <= r[9] < 1440 for i in range(4, 10)}
    )


def events(path):
    for line in path.read_text().splitlines():
        a = line.split()
        if a and a[0] in ("T", "R", "V", "H"):
            yield a[0], tuple(map(int, a[1:]))


def analyze(folder, out):
    sys.path.insert(0, str(Path(os.environ["RE2PLAY_PSX_STUDY"]) / "tools"))
    from analyze_re2_retail_audio_checkpoint import field_map, fields

    on, send, mask = {}, {}, {}
    volume = []
    for kind, a in events(folder / "frames"):
        if kind == "T":
            on[a[0]] = a[1]
        if kind == "R":
            send[a[0]], mask[a[0]] = a[1:]
        if kind == "V":
            volume.append(a)
    origin = on[480] // 1536 * 1536
    attacks = [
        (n, v, p, k)
        for n, v, h, b, p, k, g in volume[::2]
        if h == 1 and b == 5 and g and 720 <= n < 7920
    ]
    pattern = [(r[9] - 720, r[1], r[2]) for r in rows if 720 <= r[9] < 1440]
    if len(attacks) != 490 or len(pattern) != 49:
        raise ValueError("Incomplete run")
    for j, (n, v, p, k) in enumerate(attacks):
        if (n - 720 * (1 + j // 49), p, k) != pattern[j % 49]:
            raise ValueError(f"Unexpected attack {j}")
    template = []
    for j in range(49):
        group = attacks[j:196:49]
        cycle = int(
            median(on[n] - origin - i * period for i, (n, v, _, _) in enumerate(group))
        )
        votes = sum(mask[n - 1] >> v & 1 for n, v, _, _ in group)
        template.append((cycle, votes))
    (out / "template.txt").write_text("".join(f"({c}, {p})," for c, p in template))
    previous = None
    with (out / "attacks.txt").open("w") as f:
        for n, v, p, k in attacks[196:]:
            if previous != n:
                state = field_map((folder / f"{n + 1}.pb").read_bytes())[6][1]
                channels = [
                    field_map(field_map(c)[1][1])
                    for num, _, c in fields(state)
                    if num == 6
                ]
                previous = n
            wet = channels[v].get(25, (0, 0))[1]
            print(
                on[n] - origin,
                send[n] - origin,
                mask[n - 1] >> v & 1,
                mask[n] >> v & 1,
                wet,
                p,
                k,
                file=f,
            )


def verify_stop(path, control, end=7950):
    health = {}
    for line in path.read_text().splitlines():
        if line.startswith("H "):
            n, hp, _, sequence = map(int, line.split()[1:])
            health[n] = hp, sequence
    if control:
        commands = [
            int(line.split()[3], 16)
            for line in path.read_text().splitlines()
            if line.startswith("C 3852 ")
        ]
        if commands != [0x02000000, 0x12000000, 0x22000000]:
            raise ValueError("Expected the death sequence stop commands")
        if [health[n] for n in (3637, 3829, 3853)] != [(0, 1), (-30, 1), (-30, 2)]:
            raise ValueError("Unexpected health or sequence state")
    elif any(health[n][1] != 1 for n in range(3350, end + 1)):
        raise ValueError("SUB_00 stopped in the assisted run")


buttons = {5: 128, 62: 0, 95: 32784, 210: 0, 245: 128, 290: 0, 335: 32784, 525: 0}


def actor_capture(k, destination, replay, *, irq):
    destination.mkdir(mode=0o700)
    replay(
        k,
        "prior",
        "v28",
        1200,
        7920 if irq else 984,
        buttons,
        "kendo",
        "driver-irq" if irq else "shop-seed",
    )
    work = k / "kendo-prior"
    predict(work / "shop.ram", destination, legacy=False)
    if irq:
        verify_stop(work / "frames", False, 7920)
        dispatch(work / "frames", destination)


def dispatch(log, destination):
    times = []
    for line in log.read_text().splitlines():
        tag, *data = line.split()
        if tag == "I":
            n, cycle = map(int, data)
            times.append((n, cycle))
        elif tag != "H":
            raise ValueError("Unexpected data in interrupt-only capture")
    if [n for n, _ in times] != list(range(480, 7920)):
        raise ValueError("Incomplete IRQ stream")
    (destination / "irq.txt").write_text("".join(f"{n} {c}\n" for n, c in times))


def capture(k, destination, replay):
    destination.mkdir(mode=0o700)
    for mode, limit in [("control", 4070), ("assist", 7950), ("audio", 7950)]:
        work = k / "kendo-prior"
        replay(k, "prior", "v28", 1200, limit, buttons, "kendo", "driver-" + mode)
        verify_stop(work / "frames", mode == "control")
        if mode == "assist":
            prediction = predict(
                work / "shop.ram", destination, check=True, legacy=True
            )
            analyze(work, destination)
            extract(work / "frames", destination)
            verify(prediction, work / "frames", destination / "effects.txt")
            audit(work / "frames", destination)
            forecast(destination)
        if mode == "audio":
            shutil.copyfile(work / "output.raw", destination / "driver.raw")
        shutil.copyfile(work / "frames", destination / (mode + ".log"))
        work.rename(k / mode)
