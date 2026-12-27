#!/usr/bin/env python3
"""A window for glitches.sh: one flat colour that keeps moving a little, and a log of every click it is given.

    glitch_app.py CLASS R,G,B WIDTH HEIGHT [clear|still]
still: it does not move. clear: the window asks for a see-through surface (as Electron apps do), so Hyprland blurs what is behind it.
The log is /tmp/CLASS.log: "down X Y" and "up X Y" lines, in the window's own pixels.
"""
import sys

import gi
gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, GLib, Gtk

cls, rgb, ww, hh = sys.argv[1], [int(v) / 255 for v in sys.argv[2].split(",")], int(sys.argv[3]), int(sys.argv[4])
mode = sys.argv[5] if len(sys.argv) > 5 else ""
clear = mode == "clear"
log = open(f"/tmp/{cls}.log", "w", buffering=1)
GLib.set_prgname(cls)
w = Gtk.Window(title=cls)
w.set_default_size(ww, hh)
if clear:
    w.set_visual(w.get_screen().get_rgba_visual())
    w.set_app_paintable(True)
area = Gtk.DrawingArea()
area.add_events(Gdk.EventMask.BUTTON_PRESS_MASK | Gdk.EventMask.BUTTON_RELEASE_MASK)
n = [0]


def draw(a, c):
    c.set_operator(1)      # SOURCE: replace what was there, see-through part included
    k = 0.9 + 0.1 * (n[0] % 2)
    c.set_source_rgba(rgb[0] * k, rgb[1] * k, rgb[2] * k, 0.97 if clear else 1)
    c.paint()


def tick():
    n[0] += 1
    area.queue_draw()
    return True


area.connect("draw", draw)
area.connect("button-press-event", lambda a, e: log.write(f"down {int(e.x)} {int(e.y)}\n") and False)
area.connect("button-release-event", lambda a, e: log.write(f"up {int(e.x)} {int(e.y)}\n") and False)
w.add(area)
w.connect("destroy", Gtk.main_quit)
w.show_all()
if mode != "still":
    GLib.timeout_add(33, tick)
Gtk.main()
