"""Run the opening-room experiments in isolated PCSX-Redux processes on macOS."""

import ctypes
import hashlib
import mmap
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import time
from pathlib import Path

tools = Path(__file__).resolve().parent
study = Path(os.environ["RE2PLAY_PSX_STUDY"])
exe = Path(os.environ["RE2PLAY_PCSX"]).resolve()
bios = Path(os.environ["RE2PLAY_OPENBIOS"]).resolve()


def verify(path, digest):
    h = hashlib.sha256()
    with path.open("rb") as f:
        for data in iter(lambda: f.read(1024**2), b""):
            h.update(data)
    if h.hexdigest() != digest:
        raise ValueError(str(path))
    return path


def replay(
    k,
    name,
    branch,
    frame,
    limit,
    buttons,
    mode="trace",
    shop=None,
    *,
    checkpoint=None,
    clock=None,
):
    work = k / (mode + "-" + name if mode != "trace" else name)
    work.mkdir()
    diagnostic = name == "fade2"
    state = checkpoint or (
        k / "kendo/936.pb"
        if diagnostic
        else next((study / "evidence").glob(f"*-{branch}/*{frame:05d}-state.pb"))
    )
    print(name, state.name, flush=True)
    (work / "events.lua").write_text(
        "return {" + ",".join(f"[{n}]={v}" for n, v in buttons.items()) + "}"
    )
    args = [
        exe,
        "-no-ui",
        "-interpreter",
        "-memcard1",
        work / "1.mcd",
        "-memcard2",
        work / "2.mcd",
        "-run",
        "-shmdisplay",
        "-bios",
        bios,
        "-iso",
        next(k.glob("*.cue")),
        "-dofile",
        tools / "capture.lua",
        "-debugger",
    ]
    env = dict(
        os.environ,
        SDL_AUDIO_DRIVER="dummy",
        STATE=str(state),
        LIMIT=str(limit),
        DEBUG="1",
        CHECKPOINTS=str(int(name == "kendo")),
    )
    env.pop("FLAGS", None)
    env.pop("SHOP_LOG", None)
    env.pop("KENDO_PASS", None)
    env.pop("KENDO_SNAPSHOTS", None)
    if mode == "kendo":
        env.update(
            KENDO_PASS=name,
            KENDO_SCRIPT=str(tools / "kendo.lua"),
            SDL_AUDIO_DRIVER="disk",
            SDL_AUDIO_DISK_OUTPUT_FILE=str(work / "output.raw"),
        )
        if clock:
            env["CPU_CLOCK"] = " ".join(map(str, clock))
        if shop:
            env["SHOP_LOG"] = shop
            if shop == "driver-assist":
                from driver import snapshots

                env["KENDO_SNAPSHOTS"] = ",".join(map(str, snapshots()))
            if shop in ("audio", "driver-audio", "driver-wet", "driver-dry"):
                env["SDL_AUDIO_DEVICE_SAMPLE_FRAMES"] = "1024"
        if name == "mask":
            from kendo import rows

        if name == "mask" and shop:
            frames = {1, 58, 271, 325, 378, 475, 477}
            frames.update(
                r[9] + 1 + 720 * j for r in rows if 720 <= r[9] < 1440 for j in range(4)
            )
            env["KENDO_SNAPSHOTS"] = ",".join(map(str, sorted(frames)))
        elif name == "mask":
            env["KENDO_SNAPSHOTS"] = ",".join(
                str(n) for n in sorted({r[9] + 1 for r in rows})
            )
    elif mode == "mirror":
        env["CHECKPOINTS"] = "mirror"
    elif mode == "clean":
        env.pop("DEBUG")
        args.remove("-debugger")
        env.update(
            CHECKPOINTS="0",
            SDL_AUDIO_DRIVER="disk",
            SDL_AUDIO_DISK_OUTPUT_FILE=str(work / "output.raw"),
        )
    if diagnostic:
        env["FLAGS"] = "85"
    with (work / "log").open("w") as out:
        proc = subprocess.Popen(args, cwd=work, stdout=out, stderr=out, env=env)
        try:
            start = time.monotonic()
            for i, b in buttons.items():
                while not (work / f"event{i}").exists():
                    if proc.poll() is not None or time.monotonic() - start > 180:
                        raise RuntimeError("Controller handshake failed at " + str(i))
                    time.sleep(0.003)
                fd = ctypes.CDLL(None).shm_open(
                    f"pcsx-redux-display-{proc.pid}".encode(), 2, 0
                )
                if fd < 0:
                    raise RuntimeError("Missing PCSX display")
                try:
                    with mmap.mmap(fd, 64) as m:
                        if m[:4] != b"PXSD":
                            raise ValueError("Unexpected display layout")
                        struct.pack_into("<II", m, 48, 1, 65535 - b)
                finally:
                    os.close(fd)
                (work / f"ack{i}").touch()
            if proc.wait(timeout=max(180, limit // 10)):
                raise RuntimeError("PCSX failed for " + name)
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait()


def capture_shop(k, destination):
    import json

    from shop import generate, verify_phase

    destination.mkdir(mode=0o700)
    keys = {}
    for event in json.loads(
        next((study / "evidence").glob("*-v28/input-events.json")).read_text()
    ):
        if event["downFrame"] >= 1200:
            break
        keys[event["downFrame"] - 1] = sum(1 << bit for bit in event["buttonMaskBits"])
        keys[event["upFrame"] - 1] = 0
    buttons = {5: 128, 62: 0, 95: 32784, 210: 0, 245: 128, 290: 0, 335: 32784, 525: 0}
    replay(k, "prior", "v28", 1, 1700, keys, "kendo", "early")
    (k / "kendo-prior").rename(k / "early")
    replay(k, "mask", "v28", 1200, 3890, buttons, "kendo", "clock")
    verify_phase(k / "early", k / "kendo-mask")
    (destination / "KendoRepeats.swift").write_text(generate(k / "kendo-mask"))
    shutil.copyfile(k / "early/output.raw", destination / "early.raw")
    for name in ("early", "kendo-mask"):
        shutil.copyfile(k / name / "frames", destination / (name + ".log"))
    replay(k, "prior", "v28", 1200, 3930, buttons, "kendo", "audio")
    shutil.copyfile(k / "kendo-prior/output.raw", destination / "prior.raw")


def capture_kendo(k, destination):
    from isolation import interrupted, load
    from kendo import extract

    destination.mkdir(mode=0o700)
    buttons = {5: 128, 62: 0, 95: 32784, 210: 0, 245: 128, 290: 0, 335: 32784, 525: 0}
    for name in ("wet", "null", "dry", "prior", "mask"):
        work = k / ("kendo-" + name)
        for attempt in range(3):
            replay(
                k, name, "v28", 1200, 700 if name == "prior" else 1530, buttons, "kendo"
            )
            if name == "mask" or not interrupted(load(work / "output.raw")):
                break
            work.rename(k / f"interrupted-{name}-{attempt}")
        else:
            raise RuntimeError(f"Repeated SDL underruns in {name}")
        if name == "mask":
            (destination / "KendoClock.swift").write_text(extract(work))
        else:
            shutil.copyfile(work / "output.raw", destination / (name + ".raw"))
        shutil.copyfile(work / "frames", destination / (name + ".log"))


def capture_audio(k, destination):
    # The study helper reads field 6 (SPU), field 1 (512 KiB RAM)
    # in this specific PCSX-Redux save format.
    sys.path.insert(0, str(study / "tools"))
    from analyze_re2_retail_audio_checkpoint import decode_spu
    from spu import cases

    destination.mkdir(mode=0o700)
    for mode in ["mirror", "clean"]:
        replay(
            k,
            "kendo",
            "v28",
            1200,
            1540,
            {5: 128, 62: 0, 95: 32784, 210: 0, 245: 128, 290: 0, 335: 32784, 525: 0},
            mode,
        )
        replay(k, "city", "v4", 1, 1400, {59: 8, 71: 0, 179: 32784}, mode)
    for name in ["city", "kendo"]:
        (destination / name).mkdir()
        out = destination / "clean" / name
        out.mkdir(parents=True)

        shutil.copyfile(k / ("clean-" + name) / "output.raw", out / "output.raw")
    for name, frame, voice, *_ in cases:
        state = k / ("mirror-" + name) / f"{frame}.pb"
        _, ram, _ = decode_spu(state.read_bytes())
        offset = 2048 + (voice // 2) * 1024
        (destination / name / f"{frame}-{voice}.s16").write_bytes(
            ram[offset : offset + 1024]
        )


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("Run with assertions enabled")
    verify(exe, "0c70bbf29398db4aff4c2c3f7522b98c7b227b1f3a5d8364e7278e860584e6b4")
    verify(bios, "1fe4ea5e881042db5909ff8e765b0324571eec0d16bff03edfb8f025763c5977")
    with tempfile.TemporaryDirectory(prefix="re2-scenes-") as tmp:
        k = Path(tmp)
        archive = verify(
            next((study / "source/archives").glob("*Disc 1*.zip")),
            "ed385ca1d7f4e5e07fc33b0ab6c20ee0cd9aadf4b8e6b3348dbd023975d21ac2",
        )
        subprocess.run(
            ["7zz", "x", archive], cwd=k, check=True, stdout=subprocess.DEVNULL
        )
        verify(
            next(k.glob("*Track 1).bin")),
            "3eee42c8f920ed3d4cb5ab1a4271e3ae8c32efcbe511115bc7752eb3d00aaf87",
        )
        if os.environ.get("RE2PLAY_EXACT_DIR"):
            from spu_exact import capture

            capture(k, Path(os.environ["RE2PLAY_EXACT_DIR"]), replay)
            sys.exit(0)
        if os.environ.get("RE2PLAY_STREET_STATE"):
            replay(k, "street", "v4", 1, 536, {59: 8, 71: 0, 179: 32784},
                   "kendo", "street-room")
            with open(os.environ["RE2PLAY_STREET_STATE"], "xb") as out:
                os.fchmod(out.fileno(), 0o600)
                out.write((k / "kendo-street/room.pb").read_bytes())
            sys.exit(0)
        if os.environ.get("RE2PLAY_WORK_DIR"):
            from interrupt import capture

            capture(k, Path(os.environ["RE2PLAY_WORK_DIR"]), replay)
            sys.exit(0)
        if os.environ.get("RE2PLAY_PHASE_DIR"):
            from native_driver import capture

            capture(k, Path(os.environ["RE2PLAY_PHASE_DIR"]), replay)
            sys.exit(0)
        if os.environ.get("RE2PLAY_STREET_DIR"):
            from room_score import street

            street(k, Path(os.environ["RE2PLAY_STREET_DIR"]), replay)
            sys.exit(0)
        if os.environ.get("RE2PLAY_ROOM_DIR"):
            from room_score import capture

            capture(k, Path(os.environ["RE2PLAY_ROOM_DIR"]), replay)
            sys.exit(0)
        if os.environ.get("RE2PLAY_CPU_DIR"):
            from vblank import capture_cpu

            capture_cpu(k, Path(os.environ["RE2PLAY_CPU_DIR"]), replay)
            sys.exit(0)
        if os.environ.get("RE2PLAY_VERIFY_CPU_DIR"):
            from driver import buttons, verify_stop
            from vblank import check_vectors

            replay(k, "vector", "v28", 1200, 7920, buttons, "kendo", "driver-vector")
            log = k / "kendo-vector/frames"
            verify_stop(log, False, 7920)
            check_vectors(Path(os.environ["RE2PLAY_VERIFY_CPU_DIR"]), log)
            sys.exit(0)
        if os.environ.get("RE2PLAY_DRIVER_DIR"):
            from driver import capture

            capture(k, Path(os.environ["RE2PLAY_DRIVER_DIR"]), replay)
            sys.exit(0)
        if os.environ.get("RE2PLAY_ACTOR_DIR"):
            from driver import actor_capture

            actor_capture(
                k,
                Path(os.environ["RE2PLAY_ACTOR_DIR"]),
                replay,
                irq=os.environ.get("RE2PLAY_IRQ") == "1",
            )
            sys.exit(0)
        if os.environ.get("RE2PLAY_SHOP_DIR"):
            capture_shop(k, Path(os.environ["RE2PLAY_SHOP_DIR"]))
            sys.exit(0)
        if os.environ.get("RE2PLAY_KENDO_DIR"):
            capture_kendo(k, Path(os.environ["RE2PLAY_KENDO_DIR"]))
            sys.exit(0)
        if os.environ.get("RE2PLAY_SPU_DIR"):
            capture_audio(k, Path(os.environ["RE2PLAY_SPU_DIR"]))
            sys.exit(0)
        replay(
            k,
            "kendo",
            "v28",
            1200,
            1680,
            {5: 128, 62: 0, 95: 32784, 210: 0, 245: 128, 290: 0, 335: 32784, 525: 0},
        )
        replay(k, "fade2", None, None, 235, {})
        replay(k, "city", "v1", 600, 615, {1: 32784})
        replay(k, "cityWalk", "v1", 600, 1130, {170: 16})
        replay(k, "init8", "r8", 600, 340, {})
        replay(k, "initial4", "v4", 1, 930, {59: 8, 71: 0, 179: 32784})
        replay(k, "reset2", "r2", 1800, 625, {1: 16})
        replay(k, "reset4", "r4", 2400, 625, {})
        subprocess.run([sys.executable, "-B", tools / "trace.py", k], check=True)
