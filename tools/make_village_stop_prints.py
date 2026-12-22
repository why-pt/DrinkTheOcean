#!/usr/bin/env python3
"""Regenerate the two small, opaque enamel faces with Pillow and OFL fonts.
Usage: python tools/make_village_stop_prints.py Oswald-Bold.ttf Jost-Bold.ttf
"""
from pathlib import Path
import sys
from PIL import Image, ImageDraw, ImageFont

A, B = sys.argv[1:3]
OUT = Path(__file__).resolve().parents[1] / "gameplay" / "boardwalk_print"
S = 2


def enamel(w, h):
    image = Image.new("RGB", (w*S, h*S), "#264852")
    draw = ImageDraw.Draw(image)
    for y in range(h * S):
        t = 1 - abs(y / (h * S) - .48)
        draw.line((0, y, w*S, y), fill=(int(34+9*t),int(64+12*t),int(74+13*t)))
    draw.rectangle((8*S,8*S,(w-8)*S,(h-8)*S),outline="#d9b477",width=4*S)
    return image, draw


def font(draw, text, f, x, y, sz, max_width, color):
    while sz>1:
        face = ImageFont.truetype(f,sz*S)
        l,t,r,b = draw.textbbox((0,0),text,font=face)
        if r-l <= max_width*S:
            break
        sz -= 1
    draw.text((x*S-(l+r)/2,y*S-(t+b)/2),text,font=face,fill=color)


def save(image, w, h, tag):
    image.resize((w,h),Image.Resampling.LANCZOS).save(OUT/tag,optimize=True)


w,h = 768,112
image,d = enamel(w,h)
font(d,"ЖИЛОЙ КВАРТАЛ",A,w/2,h/2,80,w-76,"#fff1d2")
save(image,w,h,"village_stop_title.png")

w,h = 624,480
image,d = enamel(w,h)
font(d,"РАСПИСАНИЕ",A,w/2,68,85,w-80,"#fff1d2")
font(d,"ПАРОМА",A,w/2,156,98,w-80,"#fff1d2")
d.line((50*S,225*S,(w-50)*S,225*S),fill="#d9b477",width=3*S)
d.line(((w/2-57)*S,273*S,(w/2+57)*S,273*S),fill="#d9b477",width=5*S)
d.polygon(((w/2+57)*S,254*S,(w/2+88)*S,273*S,(w/2+57)*S,292*S),fill="#d9b477")
font(d,"К ПРИЧАЛУ — ПО ТРОПЕ",B,w/2,334,47,w-80,"#fff1d2")
d.rectangle((37*S,378*S,(w-37)*S,439*S),fill="#d8b274")
font(d,"ВРЕМЯ УТОЧНЯЙТЕ В ПОРТУ",B,w/2,409,31,w-90,"#233e48")
save(image,w,h,"village_stop_board.png")
