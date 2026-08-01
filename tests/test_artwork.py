#!/usr/bin/env python3
"""Asset-contract tests for canonical and Playdate artwork."""

from __future__ import annotations

import pathlib
import unittest

from PIL import Image, ImageStat


ROOT = pathlib.Path(__file__).resolve().parents[1]
ART = ROOT / "art"


class ArtworkTests(unittest.TestCase):
    def test_canonical_artwork_has_expected_dimensions(self):
        expected = {
            ART / "CrankLander-banner.png": (3104, 1376),
            ART / "CrankLander-cover.png": (2306, 1824),
            ART / "CrankLander-banner.jpg": (1920, 850),
            ART / "CrankLander-cover.jpg": (630, 500),
            ART / "banner.jpg": (1920, 850),
            ART / "card_3x.png": (1050, 465),
            ART / "launchImage_3x.png": (1200, 720),
            ROOT / "source/images/card.png": (350, 155),
            ROOT / "source/images/card-pressed.png": (350, 155),
            ROOT / "source/images/launchImage.png": (400, 240),
            ROOT / "source/images/icon.png": (32, 32),
        }
        for path, size in expected.items():
            with self.subTest(path=path.relative_to(ROOT)):
                self.assertTrue(path.exists())
                with Image.open(path) as image:
                    self.assertEqual(size, image.size)

    def test_marketing_art_is_monochrome_and_has_full_contrast(self):
        for name in ("CrankLander-banner.png", "CrankLander-cover.png"):
            path = ART / name
            with self.subTest(path=name), Image.open(path) as image:
                grayscale = image.convert("L")
                low, high = grayscale.getextrema()
                self.assertLessEqual(low, 4)
                self.assertGreaterEqual(high, 251)
                if image.mode == "RGB":
                    channels = ImageStat.Stat(image).mean
                    self.assertAlmostEqual(channels[0], channels[1], places=3)
                    self.assertAlmostEqual(channels[1], channels[2], places=3)

    def test_no_marketing_art_is_loose_at_project_root(self):
        loose_names = {
            "CrankLander-banner.png", "CrankLander-cover.png",
            "CrankLander-banner.jpg", "CrankLander-cover.jpg",
            "banner.jpg", "card_3x.png", "launchImage_3x.png",
        }
        self.assertEqual([], sorted(
            path.name for path in ROOT.iterdir() if path.name in loose_names
        ))

    def test_legacy_artwork_is_recoverable(self):
        archive = ART / "archive/legacy-dark"
        self.assertTrue((archive / "root/CrankLander-banner.png").exists())
        self.assertTrue((archive / "root/CrankLander-cover.png").exists())
        self.assertTrue((archive / "runtime/card.png").exists())


if __name__ == "__main__":
    unittest.main()
