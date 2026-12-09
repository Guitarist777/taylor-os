// Minimised windows, at the bottom like Windows (her pick 2026-11-29: "Bottom-center chips"). One pill per minimised
// window along the bottom middle, its app's icon and its title, in the tray's own look (52 high, 14 up, radius 14). The
// row is only there while something is minimised. A click brings that window back where it was, in front.
// When a window is minimised a faint outline of it shrinks down into its chip (0.24 s), and grows back out of the chip
// when it comes back, so she sees where it went. The timing follows the clock, not Qt's animations (those stall under the
// threaded render loop her desktop uses, as TAYLOR's panel showed). Less motion: no outline.
// Minimising itself is Hyprland's side (windows.lua: the hidden workspace special:taylor-minimized). Like the tray, the row
// steps away while a window covers the bottom edge (Covers.qml), and a full-screen game covers it.
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick

Scope {
    id: mn
    property var screen
    property QtObject theme

    readonly property string hidden: "special:taylor-minimized"
    readonly property var items: Hyprland.toplevels.values.filter((t) => t.workspace && t.workspace.name === mn.hidden)
    readonly property real chipH: 52
    readonly property real chipMax: 240

    function appOf(t) {
        if (/ \u2014 Viewer$/.test(t.title || "")) return "taylor-viewer";      // her Viewer (a quickshell window; its title says so)
        if (/ \u2014 Files$/.test(t.title || "")) return "taylor-files";        // her Files (2026-12-03), the same way
        return (t.wayland && t.wayland.appId) || (t.lastIpcObject && t.lastIpcObject["class"]) || "";
    }
    function titleOf(t) {
        const e = DesktopEntries.heuristicLookup(appOf(t));
        return t.title || (t.wayland && t.wayland.title) || (e ? e.name : appOf(t)) || "Window";
    }
    function rectOf(t) {       // where the window was on her screen (Hyprland's last word on it), screen-relative
        const o = t.lastIpcObject || {};
        const at = o.at || [0, 0], sz = o.size || [0, 0];
        return { x: at[0] - (mn.screen ? mn.screen.x : 0), y: at[1] - (mn.screen ? mn.screen.y : 0), w: sz[0], h: sz[1] };
    }
    function restore(t) {
        const chip = chipRect(t.address);
        if (chip) ghost.fly(chip, rectOf(t));
        console.info("taylor-minimized: back " + appOf(t));
        Quickshell.execDetached(["hyprctl", "eval", "if taylor and taylor.unminimize then taylor.unminimize('0x" + String(t.address).replace(/^0x/, "").replace(/[^0-9a-fA-F]/g, "") + "') end"]);
    }
    // where a chip sits on the screen (for the outline)
    function chipRect(addr) {
        for (let i = 0; i < rep.count; i++) {
            const c = rep.itemAt(i);
            if (c && c.addr === addr) {
                const sw = mn.screen ? mn.screen.width : 1920, shh = mn.screen ? mn.screen.height : 1080;
                return { x: (sw - bar.implicitWidth) / 2 + row.x + c.x, y: shh - 14 - mn.chipH, w: c.width, h: c.height };
            }
        }
        return null;
    }

    // a newly minimised one: its outline shrinks into its chip (once the row has laid it out)
    property var known: ({})
    onItemsChanged: {
        const now = {};
        let fresh = null;
        for (const t of items) { now[t.address] = true; if (!known[t.address]) fresh = t; }
        known = now;
        if (fresh) { pendingFly.t = fresh; pendingFly.restart(); }
    }
    Timer {
        id: pendingFly
        property var t: null
        interval: 30
        onTriggered: { const c = t ? mn.chipRect(t.address) : null; if (c) ghost.fly(mn.rectOf(t), c); }
    }

    PanelWindow {
        id: bar
        screen: mn.screen
        anchors { bottom: true }
        margins { bottom: 14 }
        implicitWidth: Math.max(1, row.implicitWidth)
        implicitHeight: mn.chipH
        color: "transparent"
        visible: mn.items.length > 0 && Covers.trayMapped && !(Prefs.taskbarStyle === "taskbar")   // the taskbar shows minimised apps itself
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "taylor-minimized"

        Row {
            id: row
            spacing: 8
            opacity: Covers.trayShown
            Repeater {
                id: rep
                model: mn.items
                delegate: Rectangle {
                    id: chip
                    required property var modelData
                    readonly property string addr: modelData.address
                    readonly property var entry: DesktopEntries.heuristicLookup(mn.appOf(modelData))
                    objectName: "minchip"
                    height: mn.chipH
                    width: Math.min(mn.chipMax, label.implicitWidth + 32 + 26 + 10)
                    radius: 14
                    color: hit.containsMouse ? mn.theme.panel : mn.theme.bar
                    border.color: hit.containsMouse ? Qt.rgba(mn.theme.accent.r, mn.theme.accent.g, mn.theme.accent.b, 0.6) : mn.theme.line
                    border.width: 1
                    IconImage {
                        id: icon
                        anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                        implicitSize: 26
                        source: {
                            const e = chip.entry;
                            return Quickshell.iconPath(e && e.icon ? e.icon : mn.appOf(chip.modelData), "application-x-executable");
                        }
                    }
                    Text {
                        id: label
                        anchors { left: icon.right; leftMargin: 10; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        text: mn.titleOf(chip.modelData)
                        elide: Text.ElideRight
                        font.family: mn.theme.sans
                        font.pixelSize: 14
                        color: mn.theme.text
                    }
                    MouseArea {
                        id: hit
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mn.restore(chip.modelData)
                    }
                }
            }
        }
    }

    // the outline that flies between a window and its chip; its window is only there while it flies
    PanelWindow {
        id: ghost
        screen: mn.screen
        anchors { top: true; left: true }
        margins { left: Math.round(box.x0); top: Math.round(box.y0) }
        implicitWidth: Math.max(1, Math.round(box.x1 - box.x0))
        implicitHeight: Math.max(1, Math.round(box.y1 - box.y0))
        color: "transparent"
        visible: t0 > 0
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "taylor-minimized-fly"

        property var a: ({ x: 0, y: 0, w: 0, h: 0 })
        property var b: ({ x: 0, y: 0, w: 0, h: 0 })
        property var box: ({ x0: 0, y0: 0, x1: 1, y1: 1 })
        property real t0: 0
        property real u: 0
        property bool started: false
        readonly property int ms: 240

        function fly(from, to) {
            if (mn.theme && mn.theme.still) return;
            if (!from || !to || from.w < 2 || from.h < 2) return;
            a = from; b = to;
            box = { x0: Math.min(from.x, to.x), y0: Math.min(from.y, to.y),
                    x1: Math.max(from.x + from.w, to.x + to.w), y1: Math.max(from.y + from.h, to.y + to.h) };
            u = 0; started = false; t0 = Date.now();
        }
        Timer {
            interval: 4
            repeat: true
            running: ghost.t0 > 0
            onTriggered: {
                const now = Date.now();
                if (!ghost.started) { ghost.started = true; ghost.t0 = now - 4; }   // the clock starts at the first frame
                const v = Math.min(1, (now - ghost.t0) / ghost.ms);
                ghost.u = 1 - Math.pow(1 - v, 3);
                if (v >= 1) ghost.t0 = 0;
            }
        }
        Rectangle {
            readonly property real k: ghost.u
            x: ghost.a.x + (ghost.b.x - ghost.a.x) * k - ghost.box.x0
            y: ghost.a.y + (ghost.b.y - ghost.a.y) * k - ghost.box.y0
            width: ghost.a.w + (ghost.b.w - ghost.a.w) * k
            height: ghost.a.h + (ghost.b.h - ghost.a.h) * k
            radius: 14
            color: Qt.rgba(mn.theme.accent.r, mn.theme.accent.g, mn.theme.accent.b, 0.10)
            border.width: 1.5
            border.color: mn.theme.accent
            opacity: 0.85 * (1 - 0.6 * k)
        }
    }
}
