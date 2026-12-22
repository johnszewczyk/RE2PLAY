"""Small wire/packing tests plus optional checks on a private machine.py run."""

import hashlib
import os
import tempfile
import unittest
from pathlib import Path

from machine import effects, encode, fields


class CheckpointTests(unittest.TestCase):
    def test_repeated_and_fixed(self):
        payload = bytes.fromhex("08 96 01 12 02 00 ff 08 00 1d 02 00 00 00 21 03 00 00 00 00 00 00 00")
        self.assertEqual(list(fields(payload)), [(1, 150), (2, b"\0\xff"), (1, 0), (3, 2), (4, 3)])

    def test_reject_bad_fields(self):
        for payload in (b"\0\0", b"\x0b", b"\x08\x80", b"\x12\x02a",
                        b"\x08" + b"\xff" * 9 + b"\x02", b"\x09\x00"):
            with self.subTest(payload=payload), self.assertRaises(ValueError):
                list(fields(payload))

    def test_effect_order_and_incomplete_work(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            path = folder / "frames"
            path.write_text("N 1 3 33 1 1 60\nN 2 0 1 6 0 60\n"
                            "N 2 1 33 3 1 61\nN 2 2 33 2 0 62\n")
            self.assertEqual(effects(folder, 2), [2, 3161, 2, 2062])
            with self.assertRaises(ValueError):
                encode("street", (0, 0), path, 865)


@unittest.skipUnless(os.getenv("RE2PLAY_MACHINE_DIR"), "Requires private CPU and Swift runs")
class MachineTests(unittest.TestCase):
    def test_route_data(self):
        root = Path(os.environ["RE2PLAY_MACHINE_DIR"])
        source = Path(__file__).resolve().parents[2] / "Sources/RE2PLAY"
        for file in ("RouteWork.swift", "DriverRoute.swift"):
            self.assertEqual((root / file).read_bytes(), (source / file).read_bytes(), file)

    def test_stores_and_driver(self):
        root = Path(os.environ["RE2PLAY_MACHINE_DIR"])
        # Independent reference from the instrumented instruction counter.
        for name, digest in (
            ("street", "7fd1a1bb8cd241dc2c98134afb6c138a6eceba19f5207e38153cc12cdde631eb"),
            ("shop", "f698fe06c6edb20a0f1bf2251fe916197b0c9922237da3d12b9e750b1e8e8620"),
        ):
            with self.subTest(name=name):
                stores = (root / name / "stores.txt").read_bytes()
                self.assertEqual(hashlib.sha256(stores).hexdigest(), digest)
                cpu = (root / name / "cpu.plan").read_text().splitlines()
                swift = (root / (name + ".plan")).read_text().splitlines()
                self.assertCountEqual(cpu, swift)
