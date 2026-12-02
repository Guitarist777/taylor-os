#!/usr/bin/env python3
"""A window that presses its OWN minimise (as Edge's or Steam's own button does: xdg_toplevel.set_minimized on Wayland,
_NET_WM_STATE / WM_CHANGE_STATE iconic on X11) a few seconds after it opens, for minimize.sh.

    GDK_BACKEND=wayland|x11 ownmin_app.py CLASS     the window's class is CLASS; it stays open 60 s
"""
import sys

import gi
gi.require_version("Gtk", "3.0")
from gi.repository import GLib, Gtk

GLib.set_prgname(sys.argv[1])
w = Gtk.Window(title="Own minimise " + sys.argv[1])
w.set_wmclass(sys.argv[1], sys.argv[1])   # X11 takes its class from here (else "Ownmin.py", from the file name: VM run 46801538809)
w.set_default_size(420, 260)
w.add(Gtk.Label(label="this window minimises itself"))
w.show_all()
GLib.timeout_add(4000, lambda: (w.iconify(), print("iconify sent", flush=True)) and False)
GLib.timeout_add(60000, Gtk.main_quit)
Gtk.main()
