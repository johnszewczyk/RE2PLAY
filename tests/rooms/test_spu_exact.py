"""Check the two host formats and reject fractional or saturated input."""

import unittest

import numpy as np
from spu_exact import pcm


class PCMTests(unittest.TestCase):
    def test_normalization_is_reversible(self):
        values = np.arange(-32767, 32768, dtype="<i2")
        for scale in (32767, 32768):
            stream = values.astype("<f4") / np.float32(scale)
            self.assertEqual(
                pcm(stream.astype(float), scale).tobytes(), values.tobytes()
            )

    def test_no_rounding_away_a_difference(self):
        for value in (0.5 / 32768, np.nan, 1.0):
            with self.assertRaises(ValueError):
                pcm(np.array([value]), 32768)
        self.assertNotEqual(pcm(np.array([1 / 32768]), 32768)[0], 0)


if __name__ == "__main__":
    unittest.main()
