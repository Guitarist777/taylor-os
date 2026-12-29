#!/usr/bin/env python3
"""Is the small window's title bar whole in every screenshot? (glitches.sh)

    glitch_bar.py X Y W FILE...    X Y W: the window's left edge, its top (under the bar) and its width, in pixels
The big window behind is magenta and nothing in the bar is, so any magenta in the bar is the window behind showing
through. Every pixel of the bar counts (2026-12-27: a first version left out the title's end and missed the hole there).
Prints one line per bad picture and "BARS bad N of M".
"""
import sys
from PIL import Image

x, y, w = (int(v) for v in sys.argv[1:4])
bad = 0
for f in sys.argv[4:]:
    im = Image.open(f).convert("RGB")
    off = []
    for px in range(x + 8, x + w - 8):
        for py in range(y - 24, y - 4):
            r, g, b = im.getpixel((px, py))
            if r > g + 40 and b > g + 20:
                off.append((px, py))
    if len(off) > 20:
        bad += 1
        xs, ys = [p[0] for p in off], [p[1] for p in off]
        print("bad", f.split("/")[-1], f"{len(off)} see-through pixels, x {min(xs)}-{max(xs)} y {min(ys)}-{max(ys)}")
print(f"BARS bad {bad} of {len(sys.argv) - 4}")
