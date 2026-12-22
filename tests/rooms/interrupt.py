"""Optional Redux cross-check. Only machine.py generates player data."""

import os
import shutil
import subprocess
from pathlib import Path

from shop_route import buttons, verify_stop
from vblank import clock_state


def capture(k, destination, replay):
    destination.mkdir(mode=0o700)
    subprocess.run(["clang++", "-O3", "-std=c++17", "-dynamiclib",
                    Path(__file__).with_suffix(".cpp"), "-o", k / "vblank.dylib"], check=True)
    replay(k, "street", "v4", 1, 536, {59: 8, 71: 0, 179: 32784}, "kendo", "street-room")
    state = k / "kendo-street/room.pb"
    city = clock_state(state)
    replay(k, "city", None, None, 865, {0: 32784}, "kendo", "driver-work",
           checkpoint=state, clock=city)
    evidence = Path(os.environ["RE2PLAY_PSX_STUDY"]) / "evidence"
    state = next(evidence.glob("*-v28/*01200-state.pb"))
    shop = clock_state(state)
    replay(k, "shop", None, None, 7920, buttons, "kendo", "driver-work",
           checkpoint=state, clock=shop)
    verify_stop(k / "kendo-shop/frames", False, 7920)
    shutil.copyfile(k / "kendo-city/work.txt", destination / "street.work")
    shutil.copyfile(k / "kendo-shop/work.txt", destination / "shop.work")
