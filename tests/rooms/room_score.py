"""Project untimed CPU execution onto the retail driver's voice service grid."""

import os
import shutil
import sys
from collections import defaultdict
from pathlib import Path


def decode_age(position, fraction, step, blocks, wrapped=0):
    # The decoder points one block ahead. Gaussian interpolation starts
    # with three samples of debt. Keep the full 16.16 remainder.
    consumed = (blocks - 1 + wrapped) * 28 + position
    samples, remainder = divmod((consumed - 3) * 65536 + fraction, step)
    if samples < 0 or remainder:
        raise ValueError("Not a constant-pitch voice")
    return samples


def lead_in(state, origin):
    sys.path.insert(0, str(Path(os.environ["RE2PLAY_PSX_STUDY"]) / "tools"))
    from analyze_re2_retail_audio_checkpoint import decode_spu, field_map, fields

    data = state.read_bytes()
    root = field_map(data)
    now = field_map(root[4][1])[7][1] // 768
    _, ram, _ = decode_spu(data)
    channels = [v for n, _, v in fields(root[6][1]) if n == 6]
    # The two low notes share a start. Resolve their wrap count jointly.
    def candidates(slot):
        c = {n: value for n, _, value in fields(field_map(channels[slot])[1][1])}
        start, cursor, loop = c[7], c[8], c[9]
        end = next(p for p in range(loop, len(ram), 16) if ram[p + 1] & 1)
        for laps in range(8):
            try:
                age = decode_age(c[2], c[3], c[4], (cursor - start) // 16,
                                 laps * ((end + 16 - loop) // 16))
            except ValueError:
                continue
            # The first decoded output follows the service boundary and
            # four silent samples. 'now' is inclusive in the save.
            yield now - origin - age - 6, c.get(25, 0)

    (first,) = {t for t, _ in candidates(7)} & {t for t, _ in candidates(8)}
    (middle,) = [t for t, _ in candidates(11) if first < t < 0]
    (last,) = [t for t, _ in candidates(0) if middle < t < 0]
    return first, middle, last, next(w for t, w in candidates(7) if t == first)


def updates(work):
    # Driver identities are sampled from RAM with no cycle or SPU reads.
    parts = defaultdict(dict)
    for row in (work / "frames").read_text().splitlines():
        if row.startswith("N "):
            n, slot, handle, bank, program, key = map(int, row.split()[1:])
            parts[n][slot] = handle, bank, program, key
    writes = defaultdict(dict)
    for row in (work / "stores.txt").read_text().splitlines():
        n, cycle, pc, address, word = row.split()
        regs = writes[int(n)]
        a = int(address, 16)
        if a > 0x19a:  # Transfer and global control registers may repeat.
            continue
        if a in regs:
            raise ValueError("Multiple stores per update", n, a)
        regs[a] = int(cycle), int(word, 16)
    owners = {}
    previous = 0
    for n in range(len(writes)):
        regs = writes[n]
        def bits(address):
            return regs[address][1] | (regs[address + 2][1] << 16)
        starts, mask = bits(0x188), bits(0x198)
        if starts != sum(1 << v for v in parts[n]):
            raise ValueError("Inconsistent driver allocation", n)
        owners.update(parts[n])
        kon = regs[0x188][0]
        send = regs[0x198][0]
        latched = previous if (kon + 3) // 768 < (send + 3) // 768 else mask
        yield n, regs, parts[n], owners.copy(), latched
        previous = mask


def driver_reference(work, street):
    """Project an independent CPU run into the same units as the Swift test."""

    rows = list(updates(work))
    first, command, offset = (3, 0, 2204) if street else (480, 475, 3675)
    origin = rows[first][1][0x188][0] // 1536 * 2 - offset
    result = []
    for n, regs, starts, owners, mask in rows[first:]:
        frame = n - command
        release = (regs[0x18C][0] + 3) // 768 - 1 - origin
        result.append(f"off {frame} {release}\n")
        chord = False
        for slot, (handle, _, program, key) in owners.items():
            if handle > 1:
                continue
            if slot in starts:
                chord = True
                identity = ((frame * 2 + handle) * 128 + program) * 128 + key
                result.append(f"send {identity} {(mask >> slot) & 1} {slot}\n")
            elif slot * 16 + 4 in regs:
                pitch = (regs[slot * 16 + 4][0] + 3) // 768 - 1 - origin
                result.append(f"bend {frame * 100 + key} {pitch - frame * 735}\n")
        if chord:
            result.append(f"on {frame} {regs[0x188][0] // 1536 * 2 - origin}\n")
    return "".join(result)


def project(work, state, stop=7920):
    rows = list(updates(work))
    if len(rows) != stop:
        raise ValueError("Incomplete replay", len(rows))
    first = next(n for n, _, starts, _, _ in rows
                 if any(p[:2] == (1, 5) for p in starts.values()))
    command = first - 5
    origin = rows[first][1][0x188][0] // 1536 * 2 - first * 735
    a, b, c, wet = lead_in(state, origin)
    out = [f"room {a} {b} {c} {wet}"]
    ticks = iter([195, 387, 435, 483])
    active = {}
    for n, regs, starts, owners, latched in rows:
        attack = regs[0x188][0] // 1536 * 2 - origin
        def sample(reg):
            return (regs[reg][0] + 3) // 768 - 1 - origin

        main = [v for v, part in starts.items() if part[:2] == (0, 5)]
        if main:
            tick = next(ticks)
            out.append(f"main {tick} {attack} {sample(0x18c)}")
            for v in main:
                active[v] = tick
        if n < first:
            for v, tick in active.items():
                if v * 16 in regs and regs[v * 16][1] == regs[v * 16 + 2][1] == 0 and v not in starts:
                    out.append(f"mute {tick} {owners[v][3]} {sample(v * 16)}")
            if active and any(v * 16 in regs and v not in starts for v in active):
                last = max(a for a in regs if a < 384 and a % 16 == 0)
                out.append(f"stop 0 0 {sample(last)}")
            continue
        frame = n - command
        base = command * 735
        out.append(f"off {frame} 0 {sample(0x18c) - base}")
        for v, (handle, bank, program, key) in owners.items():
            if (handle, bank) != (1, 5):
                continue
            if v in starts:
                kind = "wet" if latched & (1 << v) else "dry"
                out.append(f"{kind} {frame} {program * 128 + key} {attack - base}")
            elif v * 16 + 4 in regs:
                out.append(f"bend {frame} {key} {sample(v * 16 + 4) - base}")
    return "\n".join(out) + "\n"


def capture(k, destination, replay):
    from shop_route import buttons, verify_stop
    from vblank import clock_state, compile_clock, schedule

    destination.mkdir(mode=0o700)
    evidence = Path(os.environ["RE2PLAY_PSX_STUDY"]) / "evidence"
    state = next(evidence.glob("*-v28/*01200-state.pb"))
    clock = clock_state(state)
    compile_clock(k)
    replay(k, "score", None, None, 7920, buttons, "kendo", "driver-score",
           checkpoint=state, clock=clock)
    work = k / "kendo-score"
    verify_stop(work / "frames", False, 7920)
    shutil.copyfile(work / "cpu.txt", destination / "cpu.txt")
    schedule(destination, clock[1], first=1)
    (destination / "room.txt").write_text(project(work, state))
    (destination / "reference.plan").write_text(driver_reference(work, street=False))


def layers(work, handles, cycle):
    """Export starts and service boundaries for scores without continuing bends."""
    rows = list(updates(work))
    first = next(n for n, _, chord, _, _ in rows if any(
        p[:2] in handles for p in chord.values()))
    # An even origin preserves the alternating reverb channels.
    origin = rows[first][1][0x188][0] // 1536 * 2 - (first * 735 & ~1)
    # Restore resumes at sampleAfter(cycle). Our five-sample attack
    # starts two samples after the even boundary of the key-on pair.
    elapsed = origin + 2 - (cycle // 768 + 1)
    out = [str(elapsed)]
    for row in (work / "frames").read_text().splitlines():
        if row.startswith("G "):
            out.append(row[2:])
    for n, regs, starts, owners, latched in rows:
        on = regs[0x188][0] // 1536 * 2 - origin
        off = (regs[0x18c][0] + 3) // 768 - 1 - origin
        out.append(f"{n} {on} {off}")
        for v, (h, bank, program, key) in owners.items():
            if (h, bank) not in handles:
                continue
            a = 16 * v
            if v not in starts:
                if any(a + i in regs for i in (0, 2, 4)):
                    raise ValueError("Continuing control needs automation", n, v)
                continue
            pitch, left, right = (regs[a + i][1] for i in (4, 0, 2))
            wet = (latched >> v) & 1
            out.append(f"{n} {h} {program} {key} {pitch} {left} {right} {wet}")
    return "\n".join(out) + "\n"


def street(k, destination, replay):
    """Start just before the street layers, then independently check all flushes."""
    from vblank import clock_state, compile_clock
    from spu_exact import muted_state

    destination.mkdir(mode=0o700)
    replay(k, "street", "v4", 1, 536, {59: 8, 71: 0, 179: 32784}, "kendo", "street-room")
    state = k / "kendo-street/room.pb"
    clock = clock_state(state)
    compile_clock(k)
    replay(k, "layers", None, None, 865, {0: 32784}, "kendo", "driver-score",
           checkpoint=state, clock=clock)
    work = k / "kendo-layers"
    score = layers(work, {(0, 5), (1, 6)}, clock[0])
    (destination / "street.txt").write_text(score)
    (destination / "reference.plan").write_text(driver_reference(work, street=True))
    from analyze_re2_retail_audio_checkpoint import decode_spu

    _, ram, _ = decode_spu(state.read_bytes())
    (destination / "delay.s16").write_bytes(ram[0xf6f8 * 8:])
    # Use separate processes for validation. The prediction above is closed.
    replay(k, "reference", None, None, 865, {0: 32784}, "kendo", "clock", checkpoint=state)
    reference = [(int(n), int(t)) for tag, n, t, *_ in
                 map(str.split, (k / "kendo-reference/frames").read_text().splitlines()) if tag == "T"]
    predicted = [(n, regs[0x188][0]) for n, regs, *_ in updates(work)]
    if len(predicted) != 865 or predicted != reference:
        raise ValueError("Street driver divergence")
    print(len(predicted), "street flushes agree")
    muted = k / "muted.pb"
    muted.write_bytes(muted_state(state.read_bytes()))
    replay(k, "street-music", None, None, 885, {0: 32784}, "kendo", "audio", checkpoint=muted)
    shutil.copyfile(k / "kendo-street-music/output.raw", destination / "music.raw")
