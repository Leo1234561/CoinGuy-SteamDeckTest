#!/usr/bin/env python3
"""Create distinct Steam library and optional store artwork from the supplied masters.

Source files are kept in artwork/source and are never overwritten.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps
import sys

ROOT = Path(__file__).resolve().parent
ART = ROOT / "artwork"
SOURCE = ART / "source"
OUT = ART
SCENE_FILE = SOURCE / "drawing_scene_master.png"
LOGO_FILE = SOURCE / "coin_guy_logo_master.png"

RESAMPLE = Image.Resampling.LANCZOS


def fit(source: Image.Image, size: tuple[int, int], centering=(0.5, 0.5)) -> Image.Image:
    return ImageOps.fit(source, size, method=RESAMPLE, centering=centering)


def add_gradient(image: Image.Image, start_ratio: float = 0.68, max_alpha: int = 188) -> Image.Image:
    base = image.convert("RGBA")
    w, h = base.size
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    start = int(h * start_ratio)
    span = max(1, h - start)
    for y in range(start, h):
        alpha = int(max_alpha * ((y - start) / span) ** 1.25)
        draw.line((0, y, w, y), fill=(12, 8, 18, alpha))
    return Image.alpha_composite(base, overlay)


def composite_logo(
    image: Image.Image,
    logo: Image.Image,
    max_width: int,
    anchor: str = "bottom-center",
    margin: int = 28,
    gradient_start: float = 0.68,
    max_alpha: int = 188,
) -> Image.Image:
    base = add_gradient(image, gradient_start, max_alpha)
    w, h = base.size
    scale = min(max_width / logo.width, (h * 0.38) / logo.height)
    logo_size = (max(1, int(logo.width * scale)), max(1, int(logo.height * scale)))
    mark = logo.resize(logo_size, RESAMPLE)
    if anchor == "bottom-left":
        x, y = margin, h - mark.height - margin
    elif anchor == "bottom-right":
        x, y = w - mark.width - margin, h - mark.height - margin
    elif anchor == "upper-left":
        x, y = margin, margin
    else:
        x, y = (w - mark.width) // 2, h - mark.height - margin
    alpha = mark.getchannel("A")
    shadow_alpha = alpha.filter(ImageFilter.GaussianBlur(max(2, int(mark.height * 0.035))))
    shadow = Image.new("RGBA", mark.size, (0, 0, 0, 0))
    shadow.putalpha(shadow_alpha.point(lambda a: min(230, int(a * 0.88))))
    base.alpha_composite(shadow, (x + 2, y + 4))
    base.alpha_composite(mark, (x, y))
    return base


def save(image: Image.Image, filename: str) -> None:
    path = OUT / filename
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, format="PNG", optimize=True, compress_level=9)
    print(f"{filename}: {image.width}x{image.height} ({path.stat().st_size:,} bytes)")


def main() -> None:
    for path in (SCENE_FILE, LOGO_FILE):
        if not path.is_file():
            raise SystemExit(f"Missing artwork master: {path}")
    with Image.open(SCENE_FILE) as im:
        scene = im.convert("RGB")
    with Image.open(LOGO_FILE) as im:
        logo = im.convert("RGBA")
    alpha = logo.getchannel("A")
    bbox = alpha.getbbox()
    if bbox:
        logo = logo.crop(bbox)

    # Steam library: tall capsule, wide capsule, hero, header, icon and logo.
    portrait = fit(scene, (600, 900), centering=(0.50, 0.52))
    save(composite_logo(portrait, logo, 500, "bottom-center", 34, 0.70, 205), "coin_guy_capsule.png")

    wide = fit(scene, (920, 430), centering=(0.50, 0.54))
    save(composite_logo(wide, logo, 440, "bottom-left", 26, 0.66, 185), "coin_guy_wide.png")

    # Steam's library hero is an artwork-only background; the logo is a separate layer.
    hero = fit(scene, (3840, 1240), centering=(0.50, 0.52))
    save(hero, "coin_guy_hero.png")

    header = fit(scene, (920, 430), centering=(0.53, 0.44))
    save(composite_logo(header, logo, 470, "bottom-right", 24, 0.64, 190), "coin_guy_header.png")

    bigpicture = fit(scene, (1920, 1080), centering=(0.50, 0.50))
    save(composite_logo(bigpicture, logo, 660, "bottom-left", 54, 0.72, 175), "coin_guy_bigpicture.png")

    # The desk notebook is the focal point for the square shortcut icon.
    icon = fit(scene, (256, 256), centering=(0.51, 0.52))
    save(icon, "coin_guy_icon.png")

    # Steam expects a transparent logotype layer over the hero.
    logo_canvas = Image.new("RGBA", (1280, 720), (0, 0, 0, 0))
    scale = min(1160 / logo.width, 500 / logo.height)
    rendered_logo = logo.resize((int(logo.width * scale), int(logo.height * scale)), RESAMPLE)
    logo_canvas.alpha_composite(rendered_logo, ((1280 - rendered_logo.width) // 2, (720 - rendered_logo.height) // 2))
    save(logo_canvas, "coin_guy_logo.png")

    # Optional Steam store-ready exports, separate from the Steam library images.
    store_header = fit(scene, (920, 430), centering=(0.49, 0.47))
    save(composite_logo(store_header, logo, 470, "bottom-center", 22, 0.63, 180), "coin_guy_store_header.png")

    store_small = fit(scene, (462, 174), centering=(0.50, 0.52))
    save(composite_logo(store_small, logo, 270, "bottom-right", 10, 0.55, 205), "coin_guy_store_small.png")

    store_main = fit(scene, (1232, 706), centering=(0.50, 0.52))
    save(composite_logo(store_main, logo, 650, "bottom-center", 34, 0.68, 190), "coin_guy_store_main.png")

    store_vertical = fit(scene, (748, 896), centering=(0.50, 0.53))
    save(composite_logo(store_vertical, logo, 610, "bottom-center", 30, 0.69, 195), "coin_guy_store_vertical.png")

    expected = {
        "coin_guy_capsule.png": (600, 900),
        "coin_guy_wide.png": (920, 430),
        "coin_guy_hero.png": (3840, 1240),
        "coin_guy_header.png": (920, 430),
        "coin_guy_bigpicture.png": (1920, 1080),
        "coin_guy_icon.png": (256, 256),
        "coin_guy_logo.png": (1280, 720),
        "coin_guy_store_header.png": (920, 430),
        "coin_guy_store_small.png": (462, 174),
        "coin_guy_store_main.png": (1232, 706),
        "coin_guy_store_vertical.png": (748, 896),
    }
    for filename, dimensions in expected.items():
        with Image.open(OUT / filename) as check:
            if check.size != dimensions:
                raise RuntimeError(f"{filename}: expected {dimensions}, got {check.size}")
    with Image.open(OUT / "coin_guy_logo.png") as check:
        if check.mode != "RGBA" or check.getchannel("A").getextrema()[0] != 0:
            raise RuntimeError("coin_guy_logo.png must preserve transparency")
    print("All Steam artwork dimensions and transparency checks passed.")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Artwork generation failed: {exc}", file=sys.stderr)
        raise
