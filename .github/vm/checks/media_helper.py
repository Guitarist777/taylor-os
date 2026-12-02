#!/usr/bin/env python3
"""A stand-in Spotify on the session bus for the Spotify card's checks (.github/vm/checks/media.sh): it takes
org.mpris.MediaPlayer2.spotify (identity "Spotify") exactly as the real flatpak does, plays a pretend playlist of three
songs, and writes every control the card sends (PlayPause, Next, Previous, SetPosition) to a log, one line each.

    media_helper.py LOG COVER.png [NAME IDENTITY]     runs until killed; NAME/IDENTITY make it another player (a browser, say)
"""
import sys
import time

from gi.repository import Gio, GLib

LOG, COVER = sys.argv[1], sys.argv[2]


def write_cover(path, w=64):
    """A plain green square as the album cover (a real PNG, made here: nothing to download)."""
    import struct
    import zlib
    raw = b"".join(b"\x00" + bytes([40, 160, 120]) * w for _ in range(w))
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, w, 8, 2, 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw)) + ch(b"IEND", b""))


import os
NAME = sys.argv[3] if len(sys.argv) > 3 else "spotify"
IDENTITY = sys.argv[4] if len(sys.argv) > 4 else "Spotify"
if not os.path.exists(COVER):
    write_cover(COVER)
SONGS = [("First Light", "The Test Band", 200), ("Second Wind", "The Test Band", 180), ("Third Time", "Another Artist", 240)]

XML = """<node>
 <interface name="org.mpris.MediaPlayer2">
  <method name="Raise"/><method name="Quit"/>
  <property name="Identity" type="s" access="read"/><property name="DesktopEntry" type="s" access="read"/>
  <property name="CanQuit" type="b" access="read"/><property name="CanRaise" type="b" access="read"/>
  <property name="HasTrackList" type="b" access="read"/>
  <property name="SupportedUriSchemes" type="as" access="read"/><property name="SupportedMimeTypes" type="as" access="read"/>
 </interface>
 <interface name="org.mpris.MediaPlayer2.Player">
  <method name="Next"/><method name="Previous"/><method name="Pause"/><method name="PlayPause"/><method name="Stop"/><method name="Play"/>
  <method name="Seek"><arg direction="in" name="Offset" type="x"/></method>
  <method name="SetPosition"><arg direction="in" name="TrackId" type="o"/><arg direction="in" name="Position" type="x"/></method>
  <method name="OpenUri"><arg direction="in" name="Uri" type="s"/></method>
  <signal name="Seeked"><arg name="Position" type="x"/></signal>
  <property name="PlaybackStatus" type="s" access="read"/><property name="LoopStatus" type="s" access="readwrite"/>
  <property name="Rate" type="d" access="readwrite"/><property name="Shuffle" type="b" access="readwrite"/>
  <property name="Metadata" type="a{sv}" access="read"/><property name="Volume" type="d" access="readwrite"/>
  <property name="Position" type="x" access="read"/>
  <property name="MinimumRate" type="d" access="read"/><property name="MaximumRate" type="d" access="read"/>
  <property name="CanGoNext" type="b" access="read"/><property name="CanGoPrevious" type="b" access="read"/>
  <property name="CanPlay" type="b" access="read"/><property name="CanPause" type="b" access="read"/>
  <property name="CanSeek" type="b" access="read"/><property name="CanControl" type="b" access="read"/>
 </interface>
</node>"""

st = {"i": 0, "playing": True, "base": 30.0, "t0": time.monotonic()}
conn = None


def log(s):
    with open(LOG, "a") as f:
        f.write(s + "\n")


def pos():
    return st["base"] + ((time.monotonic() - st["t0"]) if st["playing"] else 0.0)


def set_pos(p):
    st["base"], st["t0"] = max(0.0, p), time.monotonic()


def meta():
    t, a, ln = SONGS[st["i"]]
    return {"mpris:trackid": GLib.Variant("o", f"/test/track/{st['i']}"), "xesam:title": GLib.Variant("s", t),
            "xesam:artist": GLib.Variant("as", [a]), "xesam:album": GLib.Variant("s", "Test Album"),
            "mpris:length": GLib.Variant("x", ln * 1_000_000), "mpris:artUrl": GLib.Variant("s", "file://" + COVER)}


def prop(iface, name):
    if iface == "org.mpris.MediaPlayer2":
        return {"Identity": GLib.Variant("s", IDENTITY), "DesktopEntry": GLib.Variant("s", NAME), "CanQuit": GLib.Variant("b", True),
                "CanRaise": GLib.Variant("b", True), "HasTrackList": GLib.Variant("b", False),
                "SupportedUriSchemes": GLib.Variant("as", []), "SupportedMimeTypes": GLib.Variant("as", [])}[name]
    return {"PlaybackStatus": GLib.Variant("s", "Playing" if st["playing"] else "Paused"), "LoopStatus": GLib.Variant("s", "None"),
            "Rate": GLib.Variant("d", 1.0), "Shuffle": GLib.Variant("b", False), "Metadata": GLib.Variant("a{sv}", meta()),
            "Volume": GLib.Variant("d", 1.0), "Position": GLib.Variant("x", int(pos() * 1_000_000)),
            "MinimumRate": GLib.Variant("d", 1.0), "MaximumRate": GLib.Variant("d", 1.0),
            **{k: GLib.Variant("b", True) for k in ("CanGoNext", "CanGoPrevious", "CanPlay", "CanPause", "CanSeek", "CanControl")}}[name]


def changed(*names):
    conn.emit_signal(None, "/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties", "PropertiesChanged",
                     GLib.Variant("(sa{sv}as)", ("org.mpris.MediaPlayer2.Player", {n: prop("org.mpris.MediaPlayer2.Player", n) for n in names}, [])))


def call(c, sender, path, iface, method, params, inv):
    log(method + ("" if method != "SetPosition" else f" {params.unpack()[1] // 1_000_000}"))
    if method in ("PlayPause", "Play", "Pause"):
        p = pos()
        st["playing"] = (not st["playing"]) if method == "PlayPause" else (method == "Play")
        set_pos(p)
        changed("PlaybackStatus")
    elif method in ("Next", "Previous"):
        st["i"] = (st["i"] + (1 if method == "Next" else -1)) % len(SONGS)
        set_pos(0)
        changed("Metadata", "PlaybackStatus")
    elif method == "SetPosition":
        set_pos(params.unpack()[1] / 1_000_000)
        c.emit_signal(None, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "Seeked", GLib.Variant("(x)", (int(pos() * 1_000_000),)))
    elif method == "Seek":
        set_pos(pos() + params.unpack()[0] / 1_000_000)
    inv.return_value(None)


def get(c, sender, path, iface, name):
    return prop(iface, name)


def acquired(c, name):
    global conn
    conn = c
    node = Gio.DBusNodeInfo.new_for_xml(XML)
    for i in node.interfaces:
        c.register_object("/org/mpris/MediaPlayer2", i, call, get, None)


def named(c, name):
    log("READY")


Gio.bus_own_name(Gio.BusType.SESSION, "org.mpris.MediaPlayer2." + NAME, Gio.BusNameOwnerFlags.NONE, acquired, named, lambda *a: log("LOST"))
GLib.MainLoop().run()
