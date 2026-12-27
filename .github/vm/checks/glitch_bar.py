#!/usr/bin/env python3
"""Is the small window's title bar whole in every screenshot? (glitches.sh)

    glitch_bar.py X Y W FILE...    X Y W: the window's left edge, its top (under the bar) and its width, in pixels
Looks at the plain stretch of the bar (right of the title, left of the buttons) and counts pixels that are not the bar's
own colour (#141917). Prints one line per bad picture and "BARS bad N of M".
"""
import sys
from PIL import Image

x, y, w = (int(v) for v in sys.argv[1:4])
bad = 0
for f in sys.argv[4:]:
    im = Image.open(f).convert("RGB")
    pts = [(px, py) for px in range(x + 110, x + w - 100, 4) for py in range(y - 26, y - 3, 3)]
    off = [p for p in pts if any(abs(a - b) > 8 for a, b in zip(im.getpixel(p), (20, 25, 23)))]
    if len(off) > 0.02 * len(pts):
        bad += 1
        print("bad", f.split("/")[-1], f"{len(off)} of {len(pts)} points, e.g. {off[0]} is {im.getpixel(off[0])}")
print(f"BARS bad {bad} of {len(sys.argv) - 4}")
