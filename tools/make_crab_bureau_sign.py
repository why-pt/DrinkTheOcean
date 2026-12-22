#!/usr/bin/env python3
"""Regenerate the small opaque crab-bureau enamel artwork (requires Pillow).
The output is static RGB. Use a copy of the OFL Oswald Bold and Jost Bold fonts.
Usage: python tools/make_crab_bureau_sign.py Oswald-Bold.ttf Jost-Bold.ttf
"""
from pathlib import Path
import math
import sys
from PIL import Image, ImageDraw, ImageFont

SCALE = 2
WIDTH, HEIGHT = 768, 384
img = Image.new("RGB", (WIDTH * SCALE, HEIGHT * SCALE), "#24434d")
d = ImageDraw.Draw(img)


def measure(value, family, sz):
    font = ImageFont.truetype(family, round(sz * SCALE))
    return font, d.textbbox((0, 0), value, font=font)


def paint_text(value, cx, cy, max_width, font_path, starting_size, fill):
    size = starting_size
    while True:
        font, (x0, y0, x1, y1) = measure(value, font_path, size)
        if x1 - x0 <= max_width * SCALE or size <= 1:
            break
        size -= 1
    d.text((cx * SCALE - (x0 + x1) / 2, cy * SCALE - (y0 + y1) / 2),
           value, font=font, fill=fill)


def coords(seq):
    return tuple(round(x * SCALE) for x in seq)


def rect(box, fill, width=0):
    d.rectangle(coords(box), outline=fill if width else None,
                fill=None if width else fill, width=width * SCALE)


def ellipse(box, fill):
    d.ellipse(coords(box), fill=fill)


def line(points, fill, width):
    d.line([coords(p) for p in points], fill=fill, width=width * SCALE, joint="curve")


def crab(cx, cy):
    coral = "#ff9378"
    ink = "#24434d"
    for side in (-1, 1):
        for i in range(3):
            y = cy + 14 + i * 7
            line([(cx + side * 12, y - 9), (cx + side * (26 + i * 2), y),
                  (cx + side * (30 + i * 2), y + 6)], coral, 3)
        line([(cx + side * 17, cy + 17), (cx + side * 24, cy + 10),
              (cx + side * 28, cy - 3)], coral, 4)
        ellipse((cx + side * 25 - 8, cy - 10, cx + side * 25 + 8, cy + 4), coral)
        line([(cx + side * 24, cy - 11), (cx + side * 27, cy - 5)], ink, 3)
        ellipse((cx + side * 7 - 3, cy + 4, cx + side * 7 + 3, cy + 11), coral)
    ellipse((cx - 21, cy + 10, cx + 21, cy + 33), coral)
    for side in (-1, 1):
        ellipse((cx + side * 7 - 1.5, cy + 6, cx + side * 7 + 1.5, cy + 8.5), ink)


for yy in range(HEIGHT * SCALE):
    y = yy / SCALE
    a = max(0.0, math.sin(math.pi * y / HEIGHT))
    c = (int(33 + 7 * a), int(64 + 14 * a), int(74 + 15 * a))
    d.line((0, yy, WIDTH * SCALE, yy), fill=c)
rect((9, 9, 758, 374), "#f2c887", width=5)
rect((21, 21, 746, 362), "#658388", width=1)
for x in (29, 738):
    for y in (28, 355):
        ellipse((x - 5, y - 5, x + 5, y + 5), "#ebbd7a")
        line([(x - 2, y + 1), (x + 2, y - 1)], "#705e55", 1)

headline = "#fff1d2"
paint_text("КРАБОВАЯ", 384, 89, 522, sys.argv[1], 97, headline)
paint_text("ИНСПЕКЦИЯ", 384, 195, 660, sys.argv[1], 128, headline)
for x in (104, 664):
    crab(x, 78)
rect((43, 268, 724, 341), "#e8c287")
rect((43, 268, 724, 270), "#ffddb0")
paint_text("ВЗНОС: ОДНА РАКУШКА", 384, 305, 644, sys.argv[2], 54, "#1c3e45")

out = Path(__file__).resolve().parents[1] / "gameplay/boardwalk_print/crab_bureau_enamel.png"
img.resize((WIDTH, HEIGHT), Image.Resampling.LANCZOS).save(out, optimize=True)
