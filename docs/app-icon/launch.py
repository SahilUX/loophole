"""Draw the iOS launch image: the ring glyph of the app's own pages, for light and dark.

Needs Pillow. Run from the repository root:
    python3 docs/app-icon/launch.py

The geometry is _GlyphPainter's in app/lib/ui/components.dart; change both together.
"""

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent.parent
OUT = ROOT / "app/ios/Runner/Assets.xcassets/LaunchImage.imageset"

POINTS = 96  # the size LaunchScreen.storyboard names
OVERSAMPLE = 8
AMBER = "#FFB000"
RING = {"light": "#111111", "dark": "#FFFFFF"}


def glyph(size: int, ring: str) -> Image.Image:
    big = size * OVERSAMPLE
    k = big / 56  # the glyph is the middle 56 of the icon's 88-unit grid

    def disc(x: float, y: float, r: float, colour: str) -> None:
        draw.ellipse([(v - 16) * k for v in (x - r, y - r, x + r, y + r)], fill=colour)

    # Transparent pixels in the ring's own colour, so the edges don't darken when scaled down.
    img = Image.new("RGBA", (big, big), ring + "00")
    draw = ImageDraw.Draw(img)
    start, sweep = -math.pi / 4 + 0.03, math.pi * 2 - 0.85
    outer = 22 + 6.5 / 2
    box = [(v - 16) * k for v in (44 - outer, 44 - outer, 44 + outer, 44 + outer)]
    draw.arc(box, math.degrees(start), math.degrees(start + sweep), fill=ring, width=round(6.5 * k))
    for a in (start, start + sweep):  # round caps
        disc(44 + 22 * math.cos(a), 44 + 22 * math.sin(a), 6.5 / 2, ring)
    disc(51.52, 23.33, 5.5, AMBER)
    return img.resize((size, size), Image.LANCZOS)


def main() -> None:
    images = []
    for mode, ring in RING.items():
        for scale in (1, 2, 3):
            name = "LaunchImage" + ("Dark" if mode == "dark" else "") + (f"@{scale}x" if scale > 1 else "") + ".png"
            glyph(POINTS * scale, ring).save(OUT / name, optimize=True)
            entry: dict = {"filename": name, "idiom": "universal", "scale": f"{scale}x"}
            if mode == "dark":
                entry["appearances"] = [{"appearance": "luminosity", "value": "dark"}]
            images.append(entry)
    contents = {"images": images, "info": {"author": "xcode", "version": 1}}
    (OUT / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")


if __name__ == "__main__":
    main()
