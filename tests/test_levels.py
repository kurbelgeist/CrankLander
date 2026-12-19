#!/usr/bin/env python3
import importlib.util
import pathlib
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("build_levels", ROOT / "build_levels.py")
build_levels = importlib.util.module_from_spec(SPEC)
assert SPEC.loader
SPEC.loader.exec_module(build_levels)


class LevelTests(unittest.TestCase):
    def setUp(self):
        self.files = sorted((ROOT / "levels").glob("*.txt"))
        self.levels = [build_levels.parse(path) for path in self.files]

    def test_campaign_has_sixteen_unique_ordered_missions(self):
        self.assertEqual(16, len(self.levels))
        self.assertEqual(16, len({level["id"] for level in self.levels}))
        self.assertEqual("first-light", self.levels[0]["id"])
        self.assertEqual("last-descent", self.levels[11]["id"])
        self.assertEqual("peary-shelf", self.levels[-1]["id"])

    def test_difficulty_metrics_escalate(self):
        # two tours: the original twelve, then the v1.1 second tour (13-16);
        # each one climbs in gravity and never gains fuel
        for tour in (self.levels[:12], self.levels[12:]):
            gravities = [level["gravity"] for level in tour]
            fuels = [level["fuel"] for level in tour]
            pad_widths = [level["pad"][1] - level["pad"][0] for level in tour]
            self.assertEqual(sorted(gravities), gravities)
            self.assertEqual(sorted(fuels, reverse=True), fuels)
            self.assertLess(pad_widths[-1], pad_widths[0])
        self.assertEqual(32, self.levels[11]["pad"][1] - self.levels[11]["pad"][0])
        self.assertGreater(self.levels[12]["gravity"], self.levels[0]["gravity"])

    def test_every_pad_is_a_horizontal_terrain_segment(self):
        for level in self.levels:
            pad = level["pad"]
            segments = list(zip(level["terrain"], level["terrain"][1:]))
            self.assertTrue(any(
                a == [pad[0], pad[2]] and b == [pad[1], pad[2]]
                for a, b in segments
            ), level["id"])

    def test_generated_lua_is_current(self):
        expected = build_levels.compile_levels(self.levels)
        actual = (ROOT / "source" / "levels.lua").read_text(encoding="utf-8")
        self.assertEqual(expected, actual)


if __name__ == "__main__":
    unittest.main()

