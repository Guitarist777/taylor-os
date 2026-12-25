pragma Singleton
// Bring a window forward and give it the keyboard, at once (her report 2026-12-25: "when swapping between windows, the
// copy doesn't work reliably and I paste the wrong thing"). The switcher, the dock and the taskbar each asked Hyprland to
// bring back anything put away, waited 150 ms, and only then handed over the keyboard: a quick Ctrl + C or Ctrl + V after
// Alt + Tab went to the window she had just left (measured: wrong 16 times of 16 under 150 ms, right after).
// Now a window that is only behind another gets the keyboard straight away. One that is put away (minimised, or aside with
// Windows key + D) comes back and takes the keyboard in a single request, by its own address: asking by app name could
// bring back a different window of the same app.
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

Singleton {
    id: b
    property var want: null
    property string app: ""
    property string title: ""

    function hyprOf(t) { return Hyprland.toplevels.values.find((x) => x.wayland === t) || null; }
    function to(t, peeked) {
        if (!t) return;
        const h = hyprOf(t);
        const away = !!peeked || !h || !h.workspace || /^special:/.test(h.workspace.name || "");
        want = t; app = String(t.appId || ""); title = String(t.title || "");
        if (!away) t.activate();
        else {
            const addr = h ? "0x" + String(h.address).replace(/^0x/, "").replace(/[^0-9a-fA-F]/g, "") : "";
            const name = app.replace(/[^A-Za-z0-9._ -]/g, "");
            Quickshell.execDetached(["hyprctl", "eval", "if taylor then if taylor.unhide then taylor.unhide() end; if taylor.unminimize then taylor.unminimize('" + (addr || name) + "') end"
                + (addr ? "; if taylor.focusWindow then taylor.focusWindow('" + addr + "') end" : "") + " end"]);
        }
        check.restart();
    }
    // A moment later: is she in it? A window coming back can get a NEW handle (her log 2026-12-08), so look for the live one
    // with the same app and title, else the same app. Already there: nothing to do.
    Timer {
        id: check; interval: 150
        onTriggered: {
            const all = ToplevelManager.toplevels.values, now = ToplevelManager.activeToplevel;
            let t = all.indexOf(b.want) >= 0 ? b.want : null;
            if (!t) t = all.find((x) => (x.appId || "") === b.app && (x.title || "") === b.title) || all.find((x) => (x.appId || "") === b.app) || null;
            b.want = null;
            if (t && now !== t) { console.info("taylor-bring: asked again for " + b.app); t.activate(); }
        }
    }
}
