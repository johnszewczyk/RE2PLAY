"""Validate driver-entry normalization independently of any replay."""

import tempfile
import unittest
from pathlib import Path

from native_driver import profile


class DriverPhaseTests(unittest.TestCase):
    def test_phase_wrap_and_drift(self):
        with tempfile.TemporaryDirectory() as tmp:
            log = Path(tmp) / "frames"
            # First modeled flush crosses the even-sample service boundary.
            origin = 1536 * 10
            log.write_text(
                f"J 2 0\nJ 3 {origin-90}\nH 4 200 2 1\n"
                f"J 4 {origin+564398-78}\nJ 5 0\n"
            )
            self.assertEqual(profile(log, 3, 5, 100), "-90\n-78\n")

    def test_ambiguous_or_incomplete_capture(self):
        with tempfile.TemporaryDirectory() as tmp:
            log = Path(tmp) / "frames"
            log.write_text("J 3 100\nJ 3 101\n")
            with self.assertRaisesRegex(ValueError, "Duplicate"):
                profile(log, 3, 5, 100)
            log.write_text("J 3 100\n")
            with self.assertRaises(KeyError):
                profile(log, 3, 5, 100)
