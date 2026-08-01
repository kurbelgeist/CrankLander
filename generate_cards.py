#!/usr/bin/env python3
"""Compose CrankLander masters and generate Playdate/itch.io artwork.

The text-free illustrations live in art/source. This script adds the exact
wordmark, writes the canonical masters and marketing exports to art, and then
derives every required Playdate launcher image under source/images.
"""

from __future__ import annotations

import pathlib

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps


ROOT = pathlib.Path(__file__).resolve().parent
ART = ROOT / "art"
ART_SOURCE = ART / "source"
IMAGES = ROOT / "source" / "images"
HIGHLIGHT = IMAGES / "card-highlighted"

BANNER_ILLUSTRATION = ART_SOURCE / "CrankLander-banner-illustration.png"
COVER_ILLUSTRATION = ART_SOURCE / "CrankLander-cover-illustration.png"
BANNER = ART / "CrankLander-banner.png"
COVER = ART / "CrankLander-cover.png"

TITLE = "CrankLander"
BANNER_MASTER_SIZE = (3104, 1376)
COVER_MASTER_SIZE = (2306, 1824)
CARD_SIZE = (350, 155)
LAUNCH_SIZE = (400, 240)
BANNER_WEB_SIZE = (1920, 850)
# itch.io renders the cover at exactly 630x500; uploading the full master
# just costs upload weight, so the web export is that size directly.
COVER_WEB_SIZE = (630, 500)
ICON_SIZE = (32, 32)
HIGHLIGHT_FRAMES = 10

FONT_CANDIDATES = (
    pathlib.Path("/System/Library/Fonts/Supplemental/Impact.ttf"),
    pathlib.Path("/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf"),
    pathlib.Path("/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf"),
)


def crop_to_ratio(image: Image.Image, ratio: float) -> Image.Image:
    """Return the largest centered crop with the requested aspect ratio."""
    width, height = image.size
    if width / height > ratio:
        target_width = round(height * ratio)
        left = (width - target_width) // 2
        return image.crop((left, 0, left + target_width, height))
    target_height = round(width / ratio)
    top = (height - target_height) // 2
    return image.crop((0, top, width, top + target_height))


def prepare(image: Image.Image) -> Image.Image:
    """Full-range grayscale preserves ink detail for Playdate dithering."""
    return ImageOps.autocontrast(image.convert("L"), cutoff=1)


def resized(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    return crop_to_ratio(prepare(image), size[0] / size[1]).resize(
        size, Image.Resampling.LANCZOS
    )


def display_font() -> pathlib.Path:
    for candidate in FONT_CANDIDATES:
        if candidate.exists():
            return candidate
    raise FileNotFoundError(
        "No condensed display font found; checked: "
        + ", ".join(str(path) for path in FONT_CANDIDATES)
    )


def wordmark(max_width: int, max_height: int) -> Image.Image:
    """Render the exact title as a slightly ink-heavy monochrome mask."""
    font_path = display_font()
    low, high = 12, max_height * 2
    best_font = ImageFont.truetype(str(font_path), low)
    while low <= high:
        size = (low + high) // 2
        font = ImageFont.truetype(str(font_path), size)
        left, top, right, bottom = font.getbbox(TITLE)
        if right - left <= max_width and bottom - top <= max_height:
            best_font = font
            low = size + 1
        else:
            high = size - 1

    left, top, right, bottom = best_font.getbbox(TITLE)
    padding = 10
    mask = Image.new("L", (right - left + padding * 2, bottom - top + padding * 2))
    draw = ImageDraw.Draw(mask)
    draw.text((padding - left, padding - top), TITLE, font=best_font, fill=255)
    return mask.filter(ImageFilter.MaxFilter(3))


def add_wordmark(image: Image.Image, top: int, max_width: int,
                 max_height: int) -> None:
    """Center the title with a quiet white keyline protecting readability."""
    mask = wordmark(max_width, max_height)
    x = (image.width - mask.width) // 2
    halo = mask.filter(ImageFilter.MaxFilter(19))
    image.paste(255, (x, top), halo)
    image.paste(0, (x, top), mask)


def compose_masters() -> None:
    with Image.open(BANNER_ILLUSTRATION) as source:
        banner = resized(source, BANNER_MASTER_SIZE)
    add_wordmark(
        banner,
        top=35,
        max_width=int(BANNER_MASTER_SIZE[0] * 0.49),
        max_height=int(BANNER_MASTER_SIZE[1] * 0.19),
    )
    banner.save(BANNER)

    with Image.open(COVER_ILLUSTRATION) as source:
        cover = resized(source, COVER_MASTER_SIZE)
    add_wordmark(
        cover,
        top=42,
        max_width=int(COVER_MASTER_SIZE[0] * 0.70),
        max_height=int(COVER_MASTER_SIZE[1] * 0.15),
    )
    cover.save(COVER)


def make_launcher_assets(banner: Image.Image, cover: Image.Image) -> None:
    card_source = crop_to_ratio(prepare(banner), CARD_SIZE[0] / CARD_SIZE[1])
    card = card_source.resize(CARD_SIZE, Image.Resampling.LANCZOS)
    card.save(IMAGES / "card.png")
    ImageOps.invert(card).save(IMAGES / "card-pressed.png")

    for frame in range(HIGHLIGHT_FRAMES):
        position = frame / (HIGHLIGHT_FRAMES - 1)
        pulse = 1 - abs(position * 2 - 1)
        trim = 0.04 * pulse
        width, height = card_source.size
        box = (
            int(width * trim / 2), int(height * trim / 2),
            int(width * (1 - trim / 2)), int(height * (1 - trim / 2)),
        )
        card_source.crop(box).resize(CARD_SIZE, Image.Resampling.LANCZOS).save(
            HIGHLIGHT / f"{frame + 1}.png"
        )
    (HIGHLIGHT / "animation.txt").write_text(
        "loopCount = 0\nframes = "
        + ", ".join(str(index + 1) for index in range(HIGHLIGHT_FRAMES))
        + "\n",
        encoding="utf-8",
    )

    launch = resized(banner, LAUNCH_SIZE)
    launch.save(IMAGES / "launchImage.png")

    # The lander on the cover's console screen remains legible at 32 pixels.
    width, height = cover.size
    lander_crop = cover.crop((
        int(width * 0.39), int(height * 0.27),
        int(width * 0.56), int(height * 0.49),
    ))
    resized(lander_crop, ICON_SIZE).save(IMAGES / "icon.png")


def make_marketing_assets(banner: Image.Image, cover: Image.Image) -> None:
    resized(banner, (CARD_SIZE[0] * 3, CARD_SIZE[1] * 3)).save(
        ART / "card_3x.png"
    )
    resized(banner, (LAUNCH_SIZE[0] * 3, LAUNCH_SIZE[1] * 3)).save(
        ART / "launchImage_3x.png"
    )

    banner_web = resized(banner, BANNER_WEB_SIZE)
    banner_web.convert("RGB").save(ART / "CrankLander-banner.jpg", quality=95)
    banner_web.convert("RGB").save(ART / "banner.jpg", quality=95)
    resized(cover, COVER_WEB_SIZE).convert("RGB").save(
        ART / "CrankLander-cover.jpg", quality=88, optimize=True, progressive=True
    )


def main() -> None:
    ART.mkdir(parents=True, exist_ok=True)
    IMAGES.mkdir(parents=True, exist_ok=True)
    HIGHLIGHT.mkdir(parents=True, exist_ok=True)
    compose_masters()
    with Image.open(BANNER) as banner, Image.open(COVER) as cover:
        make_launcher_assets(banner, cover)
        make_marketing_assets(banner, cover)
    print(f"wrote canonical artwork to {ART}")
    print(f"wrote launcher assets to {IMAGES}")


if __name__ == "__main__":
    main()
