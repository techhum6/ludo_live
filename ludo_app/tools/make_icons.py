"""Sizes the 1024 px icon layers from test/make_icon_test.dart into Android resources.

    python tools/make_icons.py <folder with background.png, foreground.png, monochrome.png, full.png>
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

src = Path(sys.argv[1])
res = Path(__file__).resolve().parent.parent / "android" / "app" / "src" / "main" / "res"
store = Path(__file__).resolve().parent.parent / "store"

DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}

bg = Image.open(src / "background.png").convert("RGBA")
fg = Image.open(src / "foreground.png").convert("RGBA")
mono = Image.open(src / "monochrome.png").convert("RGBA")
full = Image.open(src / "full.png").convert("RGBA")


def rounded(img: Image.Image, radius_frac: float) -> Image.Image:
    """Rounded-square mask, drawn 4x larger for smooth edges."""
    n = img.size[0]
    big = Image.new("L", (n * 4, n * 4), 0)
    ImageDraw.Draw(big).rounded_rectangle([0, 0, n * 4 - 1, n * 4 - 1], radius=int(n * 4 * radius_frac), fill=255)
    out = img.copy()
    out.putalpha(big.resize((n, n), Image.LANCZOS))
    return out


# Legacy icon (Android 7): the part an adaptive mask would show (middle 72 of 108 dp), rounded.
crop = full.crop((1024 // 6, 1024 // 6, 1024 * 5 // 6, 1024 * 5 // 6))

for name, d in DENSITIES.items():
    folder = res / f"mipmap-{name}"
    folder.mkdir(parents=True, exist_ok=True)
    layer = round(108 * d)
    for img, fname in ((bg, "ic_launcher_background.png"), (fg, "ic_launcher_foreground.png"), (mono, "ic_launcher_monochrome.png")):
        img.resize((layer, layer), Image.LANCZOS).save(folder / fname, optimize=True)
    legacy = round(48 * d)
    rounded(crop.resize((legacy, legacy), Image.LANCZOS), 0.22).save(folder / "ic_launcher.png", optimize=True)

anydpi = res / "mipmap-anydpi-v26"
anydpi.mkdir(exist_ok=True)
(anydpi / "ic_launcher.xml").write_text(
    """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
""",
    encoding="utf-8",
)

# Play Store listing icon: 512x512, full square (Play rounds the corners itself).
store.mkdir(exist_ok=True)
full.resize((512, 512), Image.LANCZOS).convert("RGB").save(store / "play_icon_512.png", optimize=True)
print("icons written to", res, "and", store / "play_icon_512.png")
