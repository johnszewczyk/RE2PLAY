"""Synthetic, no game data and no saved timing fixtures."""

import tempfile
import unittest
from pathlib import Path

from room_score import decode_age, updates


class RoomScoreTests(unittest.TestCase):
    def test_fraction_and_loop(self):
        self.assertEqual(decode_age(4, 32768, 32768, 1), 3)
        self.assertEqual(decode_age(4, 32768, 32768, 1, 2), 115)
        with self.assertRaises(ValueError):
            decode_age(4, 32769, 32768, 1)

    def test_upper_slot_and_boundary(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            notes = folder / "frames"
            notes.write_text("N 1 16 1 5 10 76\n")
            rows = []
            for n, c in enumerate((10, 765 - 130)):
                for a, value in [(0x188, 0), (0x18a, n), (0x198, 0), (0x19a, n)]:
                    cycle = c + (130 if a >= 0x198 else 0)
                    rows.append(f"{n} {cycle} 0 {a:x} {value}\n")
            (folder / "stores.txt").write_text("".join(rows))
            _, _, starts, owners, mask = list(updates(folder))[1]
            self.assertEqual(starts, {16: (1, 5, 10, 76)})
            self.assertEqual(owners, starts)
            self.assertEqual(mask, 0)
            notes.write_text("")
            with self.assertRaisesRegex(ValueError, "allocation"):
                list(updates(folder))


if __name__ == "__main__":
    unittest.main()
