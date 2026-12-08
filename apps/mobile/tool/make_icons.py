"""Draws the two apps' marks and launcher icons.

Each bank gets its own glyph and its own colour, so the two builds are
distinguishable on the home screen and on the sign-in screens:

    BRAC Bank   warm grey tile, ink letter
    City Bank   coral tile, white letter

Run from apps/mobile:  python3 tool/make_icons.py
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT = ROOT / "assets" / "fonts" / "InterVariable.ttf"

BANKS = {
    "brac": {
        "letter": "B",
        "ink": (15, 23, 42, 255),
        "top": (250, 249, 247),
        "bottom": (214, 212, 207),
        "flat": (234, 234, 232),
        "glyph": (15, 23, 42, 255),
        "mark_glyph": (15, 23, 42, 255),
    },
    "city": {
        "letter": "C",
        "ink": (255, 255, 255, 255),
        "top": (232, 116, 70),
        "bottom": (165, 44, 22),
        "flat": (199, 76, 43),
        "glyph": (255, 255, 255, 255),
        "mark_glyph": (211, 101, 64, 255),
    },
}

DENSITIES = {
    "mdpi": 48,
    "hdpi": 72,
    "xhdpi": 96,
    "xxhdpi": 144,
    "xxxhdpi": 192,
}

FOREGROUND_DENSITIES = {
    "mdpi": 108,
    "hdpi": 162,
    "xhdpi": 216,
    "xxhdpi": 324,
    "xxxhdpi": 432,
}


def font(size):
    face = ImageFont.truetype(str(FONT), size)
    try:
        face.set_variation_by_name("Bold")
    except Exception:
        try:
            face.set_variation_by_axes([32, 700])
        except Exception:
            pass
    return face


def gradient(size, top, bottom):
    image = Image.new("RGBA", (size, size))
    pixels = image.load()
    for y in range(size):
        t = y / max(size - 1, 1)
        row = tuple(round(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(size):
            pixels[x, y] = row + (255,)
    return image


def rounded_mask(size, radius_ratio=0.235):
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size - 1, size - 1), radius=int(size * radius_ratio), fill=255
    )
    return mask


def glyph(size, letter, color):
    """The letter, drawn on its own canvas, optically centred."""
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    face = font(int(size * 0.62))
    left, top, right, bottom = draw.textbbox((0, 0), letter, font=face)
    draw.text(
        (
            (size - (right - left)) / 2 - left,
            (size - (bottom - top)) / 2 - top - size * 0.02,
        ),
        letter,
        font=face,
        fill=color,
        stroke_width=max(1, int(size * 0.012)),
        stroke_fill=color,
    )
    return layer


def tile(size, bank):
    image = gradient(size, bank["top"], bank["bottom"]).convert("RGBA")
    # A soft light from above, so the tile reads as a surface and not a swatch.
    sheen = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    sheen_draw = ImageDraw.Draw(sheen)
    for y in range(int(size * 0.5)):
        alpha = round(26 * (1 - y / (size * 0.5)))
        sheen_draw.line([(0, y), (size, y)], fill=(255, 255, 255, alpha))
    image = Image.alpha_composite(image, sheen)
    image = Image.alpha_composite(image, glyph(size, bank["letter"], bank["glyph"]))
    image.putalpha(rounded_mask(size))
    return image


def write(path, image):
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path)


def main():
    images = ROOT / "assets" / "images"
    for name, bank in BANKS.items():
        # The mark on the sign-in screens: the letter alone, in the bank's ink.
        mark = glyph(512, bank["letter"], bank["mark_glyph"])
        write(images / f"mark_{name}.png", mark)

        res = ROOT / "android" / "app" / "src" / name / "res"
        for density, size in DENSITIES.items():
            write(res / f"mipmap-{density}" / "launcher_icon.png", tile(size, bank))

        for density, size in FOREGROUND_DENSITIES.items():
            layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
            inner = glyph(int(size * 0.52), bank["letter"], bank["glyph"])
            offset = (size - inner.width) // 2
            layer.alpha_composite(inner, (offset, offset))
            write(res / f"drawable-{density}" / "ic_launcher_foreground.png", layer)

        adaptive = res / "mipmap-anydpi-v26" / "launcher_icon.xml"
        adaptive.parent.mkdir(parents=True, exist_ok=True)
        adaptive.write_text(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '  <background android:drawable="@color/ic_launcher_background"/>\n'
            '  <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
            "</adaptive-icon>\n"
        )

        color_xml = res / "values" / "ic_launcher_background.xml"
        color_xml.parent.mkdir(parents=True, exist_ok=True)
        flat = bank["flat"]
        color_xml.write_text(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            "<resources>\n"
            f'    <color name="ic_launcher_background">#{flat[0]:02X}{flat[1]:02X}{flat[2]:02X}</color>\n'
            "</resources>\n"
        )

    print("icons written")


if __name__ == "__main__":
    main()
