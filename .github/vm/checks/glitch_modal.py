#!/usr/bin/env python3
"""A big window with its own modal box over it (GTK 4, which tells the desktop the box is modal), for glitches.sh.
Each writes the clicks it is given to /tmp/gMparent.log and /tmp/gMbox.log."""
import gi
gi.require_version("Gtk", "4.0")
from gi.repository import GLib, Gtk


def watch(w, name):
    log = open(f"/tmp/{name}.log", "w", buffering=1)
    g = Gtk.GestureClick()
    g.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
    g.connect("pressed", lambda _g, _n, x, y: log.write(f"down {int(x)} {int(y)}\n"))
    w.add_controller(g)


def start(app):
    big = Gtk.ApplicationWindow(application=app, title="gMparent", default_width=1100, default_height=640)
    big.set_child(Gtk.Label(label="the big one"))
    watch(big, "gMparent")
    big.present()

    def box():
        b = Gtk.Window(title="gMbox", transient_for=big, modal=True, default_width=420, default_height=260)
        b.set_child(Gtk.Label(label="the modal box"))
        watch(b, "gMbox")
        b.present()
        return False
    GLib.timeout_add(2500, box)


a = Gtk.Application(application_id="os.taylor.gmodal")
a.connect("activate", start)
a.run()
