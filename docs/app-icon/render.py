"""Render Loophole's app icons and masked previews from icon.svg.

Run from the repository root on a Mac (cairosvg needs Homebrew's cairo):
    uv venv /tmp/iconvenv && uv pip install --python /tmp/iconvenv/bin/python cairosvg pillow
    DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib /tmp/iconvenv/bin/python docs/app-icon/render.py

Writes:
- iOS: the single-size 1024 icon in three appearances (light, dark, tinted) into the AppIcon set.
- Android: the adaptive foreground and monochrome vectors, and the legacy mipmap PNGs.
- docs/app-icon/previews/: each icon under its platform mask, at 1024 and 60 px. The iOS mask is
  Apple's continuous-corner squircle, 22.37% radius (ios-mask-1024.path); Android's is a circle.

The "S." (design.md 1f.16) is never moved or resized on its own: each platform scales the whole
#art group about the centre until the "S." clears the mask. main() checks that clearance and fails
if it is smaller than the margin below.
"""

import io
import json
import re
from pathlib import Path

import cairosvg
from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ICONSET = ROOT / "app/ios/Runner/Assets.xcassets/AppIcon.appiconset"
RES = ROOT / "app/android/app/src/main/res"
PREVIEWS = HERE / "previews"

MASTER = (HERE / "icon.svg").read_text()
MASK_PATH = (HERE / "ios-mask-1024.path").read_text().strip()

TILE = "#111111"
WHITE = "#FFFFFF"
AMBER = "#FFB000"

# Whole-art scale about the centre. iOS uses the family's 0.88 (as Rummage), so the "S." sits in the
# same place on every app. Android's adaptive safe zone is a circle of radius 33 in 108, so the art
# shrinks further there.
IOS_SCALE = 0.88
ANDROID_K = 0.52  # 108-canvas units per 88-grid unit, about the centre (the full-size tile would be 108/88)
MIN_CLEARANCE = 0.03  # of the icon's width, between the "S." and the mask edge

# design.md 1f.16 variants. Loophole's approved light icon is already a black tile (redesign D1),
# so the dark appearance keeps the approved artwork; tinted is one colour on transparent.
VARIANTS = {
    "light": {"tile": TILE, "ring": WHITE, "dot": AMBER, "sdot": WHITE, "file": "icon.png"},
    "dark": {"tile": TILE, "ring": WHITE, "dot": AMBER, "sdot": WHITE, "file": "icon-dark.png"},
    "tinted": {"tile": None, "ring": WHITE, "dot": WHITE, "sdot": WHITE, "file": "icon-tinted.png"},
}


def attr(element: str, name: str) -> str:
    match = re.search(rf'<\w+ id="{element}"[^>]*?\s{name}="([^"]+)"', MASTER)
    if match is None:
        raise SystemExit(f"icon.svg: no {name} on #{element}")
    return match.group(1)


RING_D = attr("ring", "d")
RING_WIDTH = attr("ring", "stroke-width")
DOT = tuple(float(attr("dot", a)) for a in ("cx", "cy", "r"))
SDOT_D = attr("sdot", "d")


def variant_svg(tile: str | None, ring: str, dot: str, sdot: str, scale: float, only: str | None = None) -> str:
    svg = MASTER
    svg = re.sub(r'(<rect id="tile"[^>]*fill=")[^"]+', rf"\g<1>{tile or 'none'}", svg)
    svg = re.sub(r'(<path id="ring"[^>]*stroke=")[^"]+', rf"\g<1>{ring}", svg)
    svg = re.sub(r'(<circle id="dot"[^>]*fill=")[^"]+', rf"\g<1>{dot}", svg)
    svg = re.sub(r'(<path id="sdot" fill=")[^"]+', rf"\g<1>{sdot}", svg)
    svg = svg.replace('<g id="art">', f'<g id="art" transform="translate(44 44) scale({scale}) translate(-44 -44)">')
    if only == "sdot":  # the "S." alone, for the clearance check
        svg = re.sub(r'<path id="ring"[^>]*/>|<circle id="dot"[^>]*/>', "", svg)
    return svg


def render_svg(svg: str, size: int) -> Image.Image:
    png = cairosvg.svg2png(bytestring=svg.encode(), output_width=size, output_height=size)
    return Image.open(io.BytesIO(png)).convert("RGBA")


def render(v: dict, scale: float, size: int) -> Image.Image:
    if v["tile"] is not None:
        return render_svg(variant_svg(v["tile"], v["ring"], v["dot"], v["sdot"], scale), size)
    # One colour on transparent: white art on black, its brightness becomes the alpha.
    alpha = render_svg(variant_svg("#000000", WHITE, WHITE, WHITE, scale), size).convert("L")
    out = Image.new("RGBA", (size, size), v["ring"])
    out.putalpha(alpha)
    return out


def ios_mask(size: int) -> Image.Image:
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><path fill="#fff" d="{MASK_PATH}"/></svg>'
    return render_svg(svg, size).getchannel("A")


def circle_mask(size: int, radius_fraction: float) -> Image.Image:
    m = Image.new("L", (size, size), 0)
    r = size * radius_fraction
    c = size / 2
    ImageDraw.Draw(m).ellipse((c - r, c - r, c + r, c + r), fill=255)
    return m


def clearance(sdot_alpha: Image.Image, mask: Image.Image) -> int:
    """Largest margin in pixels by which every "S." pixel stays inside the mask."""
    inside = sdot_alpha.point(lambda a: 255 if a > 8 else 0)
    margin = 0
    shrunk = mask.point(lambda a: 255 if a > 127 else 0)
    while True:
        shrunk = shrunk.filter(ImageFilter.MinFilter(3))
        if ImageChops.subtract(inside, shrunk).getbbox() is not None:
            return margin
        margin += 1


def masked(icon: Image.Image, mask: Image.Image, backdrop: str, size: int) -> Image.Image:
    """The icon as the home screen shows it: masked, on a grey backdrop."""
    tile = Image.new("RGBA", (size, size), backdrop)
    tile.alpha_composite(icon)
    out = Image.new("RGBA", (size, size), "#8E8E93")
    out.paste(tile, (0, 0), mask)
    return out


def android_vector(colours: dict[str, str], comment: str) -> str:
    k = ANDROID_K
    t = round(54 - 44 * k, 4)
    cx, cy, r = DOT
    dot_d = f"M{cx - r:g},{cy} a{r:g},{r:g} 0 1,0 {2 * r:g},0 a{r:g},{r:g} 0 1,0 {-2 * r:g},0 z"
    return f"""<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108">
    <!-- Generated by docs/app-icon/render.py from docs/app-icon/icon.svg. Do not edit by hand.
         {comment} -->
    <group android:translateX="{t}" android:translateY="{t}" android:scaleX="{k}" android:scaleY="{k}">
        <path android:fillColor="#00000000" android:strokeColor="{colours['ring']}" android:strokeWidth="{RING_WIDTH}"
            android:strokeLineCap="round" android:pathData="{RING_D}" />
        <path android:fillColor="{colours['dot']}" android:pathData="{dot_d}" />
        <path android:fillColor="{colours['sdot']}" android:pathData="{SDOT_D}" />
    </group>
</vector>
"""


def main() -> None:
    PREVIEWS.mkdir(exist_ok=True)
    problems = []

    # iOS: three 1024 appearances, opaque except tinted.
    for name, v in VARIANTS.items():
        icon = render(v, IOS_SCALE, 1024)
        (icon if name == "tinted" else icon.convert("RGB")).save(ICONSET / v["file"])
        backdrop = "#1C1C1E" if name == "tinted" else "#000000"  # iOS shows tinted on a dark tile
        for size in (1024, 60):
            masked(render(v, IOS_SCALE, size), ios_mask(size), backdrop, size).save(PREVIEWS / f"ios-{name}-{size}.png")
    for old in ICONSET.glob("Icon-App-*.png"):
        old.unlink()
    (ICONSET / "Contents.json").write_text(json.dumps(contents_json(), indent=2) + "\n")

    sdot_ios = render_svg(variant_svg(None, WHITE, WHITE, WHITE, IOS_SCALE, only="sdot"), 1024).getchannel("A")
    ios_gap = clearance(sdot_ios, ios_mask(1024))
    print(f"iOS: the S. clears the squircle by {ios_gap} px of 1024 ({ios_gap / 1024:.1%})")
    if ios_gap < MIN_CLEARANCE * 1024:
        problems.append("iOS clearance below the margin; lower IOS_SCALE")

    # Android: adaptive foreground and monochrome vectors (background stays the #111111 colour).
    (RES / "drawable/ic_launcher_foreground.xml").write_text(android_vector(
        {"ring": WHITE, "dot": AMBER, "sdot": WHITE},
        "Adaptive foreground (design.md 1f.16): the whole artwork, S. included, scaled about the centre\n"
        "         into the 66 dp safe zone. The background layer is the #111111 tile colour."))
    (RES / "drawable/ic_launcher_monochrome.xml").write_text(android_vector(
        {"ring": WHITE, "dot": WHITE, "sdot": WHITE},
        "Themed icon (design.md 1f.16): one colour, glyph and S. only, same scale as the foreground."))

    # Android preview and clearance. The SVG's 88 viewBox stands for the whole 108 canvas, so the art
    # scale that puts a grid point where the vector puts it is ANDROID_K * 88 / 108.
    s_android = ANDROID_K * 88 / 108
    sdot_android = render_svg(variant_svg(None, WHITE, WHITE, WHITE, s_android, only="sdot"), 1024).getchannel("A")
    android_gap = clearance(sdot_android, circle_mask(1024, 33 / 108))
    print(f"Android: the S. clears the 66/108 safe circle by {android_gap} px of 1024 ({android_gap / 1024:.1%})")
    if android_gap < MIN_CLEARANCE * 1024:
        problems.append("Android clearance below the margin; lower ANDROID_K")

    def visible(v: dict, size: int) -> Image.Image:
        """The middle 72 of the 108 canvas (what a launcher can show), scaled up to size."""
        big = render(v, s_android, size * 108 // 72)
        inset = (big.width - size) // 2
        return big.crop((inset, inset, inset + size, inset + size))

    for size in (1024, 60):
        masked(visible(VARIANTS["light"], size), circle_mask(size, 0.5), TILE, size).save(
            PREVIEWS / f"android-adaptive-{size}.png")
        mono = visible(VARIANTS["tinted"], size).getchannel("A")
        themed = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        themed.paste(Image.new("RGBA", (size, size), "#1F3A2E"), (0, 0), mono)  # a sample Material You tint
        masked(themed, circle_mask(size, 0.5), "#C9E8D6", size).save(PREVIEWS / f"android-themed-{size}.png")

    # Legacy launcher PNGs (only used below API 26; minSdk is 31, kept so the mipmap resolves).
    for density, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        visible(VARIANTS["light"], size * 4).resize((size, size), Image.LANCZOS).convert("RGB").save(RES / f"mipmap-{density}/ic_launcher.png")

    if problems:
        raise SystemExit("; ".join(problems))


def contents_json() -> dict:
    def entry(file: str, appearance: str | None) -> dict:
        e: dict = {"filename": file, "idiom": "universal", "platform": "ios", "size": "1024x1024"}
        if appearance:
            e["appearances"] = [{"appearance": "luminosity", "value": appearance}]
        return e

    return {
        "images": [entry("icon.png", None), entry("icon-dark.png", "dark"), entry("icon-tinted.png", "tinted")],
        "info": {"author": "xcode", "version": 1},
    }


if __name__ == "__main__":
    main()
