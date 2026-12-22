"""Check the CPU prediction and independent vector log formats without game data."""

import tempfile
import unittest
from pathlib import Path

from driver import verify_stop
from vblank import check_vectors, schedule


class VBlankTests(unittest.TestCase):
    def test_hex_addresses_do_not_affect_health(self):
        with tempfile.TemporaryDirectory() as tmp:
            log = Path(tmp) / "frames"
            log.write_text("V 3350 123 8008605c\nH 3350 200 2 1\nH 3351 200 2 2\n")
            verify_stop(log, False, 3350)
            with self.assertRaisesRegex(ValueError, "stopped"):
                verify_stop(log, False, 3351)

    def test_uninterrupted_reference(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            log = folder / "frames"
            cpu = folder / "cpu.txt"
            predictions, reference = [], []
            for n in range(982, 7920):
                t = (n - 981) * 263 * 2146
                predictions.append(f"{n} {t} 2630 {t + 10} bfc00010 {t + 100}\n")
                reference.append(
                    f"V {n} {t} 2630\nP {n} {t + 10} bfc00010\n"
                    f"I {n} {t + 100}\nP {n} {t + 150} 80000000\n"
                )
            cpu.write_text("".join(predictions))
            log.write_text("".join(reference))
            schedule(folder, 0)
            check_vectors(folder, log)
            log.write_text(log.read_text().replace("bfc00010", "bfc00014", 1))
            with self.assertRaisesRegex(ValueError, "divergence"):
                check_vectors(folder, log)
            cpu.write_text("".join(predictions[:-1]))
            with self.assertRaisesRegex(ValueError, "Incomplete"):
                schedule(folder, 0)


if __name__ == "__main__":
    unittest.main()
