"""Synthetic Kendo tests. No game, captures or recording paths required."""

import unittest

from zombies import advance, animate, flush, load, switches, synthetic, vocal


class ZombieTests(unittest.TestCase):
    def test_queue_order_and_ties(self):
        requests = [
            (800, 3),
            (800, 0),
            (800, 1),
            (800, 9),
            (800, 10),
            (800, 12),
            (802, 0),
            (802, 4),
            (804, 4),
            (804, 0),
        ]
        self.assertEqual(
            flush(requests), [(803, 70), (803, 63), (803, 69), (805, 64), (807, 64)]
        )

    def test_attack_and_hold(self):
        frames = [(3600 + 2 * j, 112, j % 38, 38) for j in range(75)]
        frames += [(3750, 102, 58, 60), (3752, 102, 59, 60), (3754, 102, 59, 60)]
        runs = switches({1: frames})
        self.assertEqual(len(runs), 2)
        self.assertEqual(
            animate(runs, {(102, 58): 4}), [(3630, 1, 3), (3706, 1, 3), (3750, 1, 4)]
        )

    def test_seed_and_branch(self):
        self.assertEqual(advance(0xFFFF), 0xFFFE)
        self.assertEqual(advance(0x80), 0x181)
        self.assertEqual(vocal(0x8010F2CC, 1), 11)
        self.assertEqual(vocal(0x8010F7A4, 1), 10)
        self.assertIsNone(vocal(0x801105F8, 1))

    def test_staggered_cost(self):
        cost = load([(801, 60), (803, 61)])
        self.assertEqual(cost[801], 1026)
        self.assertEqual(cost[803], 985)
        self.assertEqual(cost[844], -41)
        self.assertEqual(cost[845], -20)
        self.assertEqual(cost[860], 0)

    def test_forecast_without_capture(self):
        effects, cycles = synthetic(2)
        self.assertEqual((effects, cycles), synthetic(2))
        self.assertEqual(len(cycles), 98)
        self.assertTrue(all(n % 2 and 720 <= n < 5040 for n, _ in effects))
        self.assertEqual(len(set(cycles[:4])), 1)


if __name__ == "__main__":
    unittest.main()
