// Switching windows (her ask 2026-11-22: "that thing on Mac, Cmd + Tab"). Windows key + Tab, or Alt + Tab as on Windows,
// shows a strip of her open windows in the middle of the screen, the one she used last first: each one's app icon
// with its window name under it. While the key is held, Tab moves along (Shift + Tab goes back); letting go of the
// Windows key (or Alt) brings that window forward. Escape, or a click outside, closes the strip and changes nothing.
// Windows that Windows key + D put aside are in the strip too; picking one brings it back.
// Hyprland sends the keys (windows.lua binds them, and the letting go): "quickshell ipc call switcher next | prev |
// commit | cancel". Colours are her scheme's (Theme.qml). Less motion: the strip appears with no fade.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

PanelWindow {
    id: sw
    property QtObject theme
    property bool open: false
    property int sel: 0
    property var items: []          // the toplevels, most recent first, while open

    // the order she used them in (the one in front first), kept as she moves between windows
    property var order: []
    readonly property var active: ToplevelManager.activeToplevel
    onActiveChanged: {
        if (!active) return;
        const o = order.filter((t) => t !== active && ToplevelManager.toplevels.values.indexOf(t) >= 0);
        o.unshift(active);
        order = o;
    }
    function recent() {
        // the desktop's own windows stay out, except her Viewer's (a picture or video; its title ends in " — Viewer")
        const all = ToplevelManager.toplevels.values.filter((t) => !/^(org\.)?quickshell$/i.test(t.appId || "") || / \u2014 (Viewer|Files)$/.test(t.title || ""));      // and her Files (2026-12-03)
        const known = order.filter((t) => all.indexOf(t) >= 0);
        return known.concat(all.filter((t) => known.indexOf(t) < 0));
    }

    // a safety net: if letting go of the key is ever missed, the strip does not stay over her screen; 4 s with no key
    // pressed switches to the one picked
    // (20 s once her desktop is showing: she may be on her way to the taskbar with the mouse)
    Timer { id: idle; interval: sw.peeking ? 20000 : 4000; onTriggered: { console.info("taylor-switcher: no key for a while, switching"); sw.commit(); } }

    // Peek (her ask 2026-12-10): held half a second, the windows step aside so her desktop and taskbar are there to use
    // (windows.lua T.peek); they come back when the strip closes. A quick Alt + Tab never shows the desktop.
    property bool peeking: false
    property int gap: 0             // the taskbar's height: the strip's click-away area stops above it, so the bar takes clicks
    Timer { id: peekT; interval: 450; onTriggered: if (sw.open) { sw.peeking = true; Quickshell.execDetached(["hyprctl", "eval", "if taylor and taylor.peek then taylor.peek() end"]); console.info("taylor-switcher: held, showing the desktop"); } }
    onOpenChanged: if (open) peekT.restart(); else { peekT.stop(); }
    function unpeek() {
        if (!peeking) return;
        peeking = false;
        Quickshell.execDetached(["hyprctl", "eval", "if taylor and taylor.unpeek then taylor.unpeek() end"]);
    }
    // a click on the taskbar while the strip is open: the strip closes and her windows come back; the click does its thing
    function barTouched() { if (open) { console.info("taylor-switcher: the taskbar was used"); cancel(); } }
    function step(d) {
        idle.restart();
        if (!open) {
            items = recent();
            if (items.length === 0) return;
            sel = items.length > 1 ? (d > 0 ? 1 : items.length - 1) : 0;   // the first press goes to the one before
            open = true;
            console.info("taylor-switcher: open, " + items.length + " windows");
            return;
        }
        if (items.length) sel = (sel + d + items.length) % items.length;
    }
    function commit() {
        idle.stop();
        if (!open) return;
        const t = items[sel];
        open = false;
        if (peeking) { peeking = false; if (!t) Quickshell.execDetached(["hyprctl", "eval", "if taylor and taylor.unpeek then taylor.unpeek() end"]); }
        if (t) {
            console.info("taylor-switcher: switch to " + (t.appId || "?"));
            // windows put aside by Windows key + D come back first (windows.lua), then this one comes forward
            Quickshell.execDetached(["hyprctl", "eval", "if taylor and taylor.unhide then taylor.unhide() end; if taylor and taylor.unminimize then taylor.unminimize('" + String(t.appId || "").replace(/'/g, "") + "') end"]);
            pending = t;
            pendingApp = String(t.appId || "");
            pendingTitle = String(t.title || "");
            later.restart();
        }
        items = [];
    }
    property var pending: null
    property string pendingApp: ""
    property string pendingTitle: ""
    // A minimised window coming back can get a NEW handle, so the one picked may be gone by now (her log 2026-12-08:
    // "Property 'activate' ... is not a function", the switch silently did nothing). Use the live one with the same app and
    // title, else the same app, else ask Hyprland to focus that app.
    Timer {
        id: later; interval: 150
        onTriggered: {
            const all = ToplevelManager.toplevels.values;
            let t = all.indexOf(sw.pending) >= 0 ? sw.pending : null;
            if (!t) t = all.find((x) => (x.appId || "") === sw.pendingApp && (x.title || "") === sw.pendingTitle) || null;
            if (!t) t = all.find((x) => (x.appId || "") === sw.pendingApp) || null;
            if (t) t.activate();
            else if (sw.pendingApp) Quickshell.execDetached(["hyprctl", "eval", "if taylor and taylor.focusWindow then taylor.focusWindow(\"" + sw.pendingApp.replace(/[^A-Za-z0-9._-]/g, "") + "\") end"]);
            if (!t) console.info("taylor-switcher: the picked window had a new handle; focused " + (sw.pendingApp || "nothing"));
            sw.pending = null;
        }
    }
    function cancel() { idle.stop(); if (open) { open = false; items = []; console.info("taylor-switcher: closed, nothing changed"); } unpeek(); }

    IpcHandler {
        target: "switcher"
        function next(): void { sw.step(1); }
        function prev(): void { sw.step(-1); }
        function commit(): void { sw.commit(); }
        function cancel(): void { sw.cancel(); }
        function state(): string { return (sw.open ? "open " + sw.sel + "/" + sw.items.length : "closed") + (sw.peeking ? " peeking" : ""); }
    }

    visible: open
    anchors { top: true; bottom: true; left: true; right: true }
    margins.bottom: gap
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "taylor-switcher"
    // while open the strip holds the keyboard, so letting go of the Windows key or Alt reaches it (Hyprland's own
    // release binds did not on the 2026-11-22 test PC; they stay as a second way)
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea { anchors.fill: parent; onClicked: sw.cancel() }
    Item {
        anchors.fill: parent
        focus: sw.open
        Keys.onEscapePressed: sw.cancel()
        Keys.onReleased: (e) => {
            if (e.key === Qt.Key_Meta || e.key === Qt.Key_Super_L || e.key === Qt.Key_Super_R || e.key === Qt.Key_Alt) {
                console.info("taylor-switcher: the key was let go");
                sw.commit();
            }
        }
        Keys.onReturnPressed: sw.commit()
        Keys.onLeftPressed: sw.step(-1)
        Keys.onRightPressed: sw.step(1)
    }

    Rectangle {
        id: strip
        anchors.centerIn: parent
        readonly property real cell: 112
        width: Math.min(parent.width - 80, row.implicitWidth + 28)
        height: cell + 28
        radius: 18
        color: Qt.rgba(sw.theme.panel.r, sw.theme.panel.g, sw.theme.panel.b, 0.94)
        border.color: sw.theme.line
        border.width: 1
        opacity: sw.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: sw.theme.ms(120) } }
        clip: true

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6
            Repeater {
                model: sw.items
                delegate: Item {
                    id: cellItem
                    required property var modelData
                    required property int index
                    readonly property bool on: index === sw.sel
                    readonly property var entry: DesktopEntries.heuristicLookup(/ \u2014 Viewer$/.test(modelData.title || "") ? "taylor-viewer" : / \u2014 Files$/.test(modelData.title || "") ? "taylor-files" : (modelData.appId || ""))
                    width: strip.cell; height: strip.cell
                    Rectangle {
                        anchors.fill: parent
                        radius: 12
                        color: cellItem.on ? Qt.rgba(sw.theme.accent.r, sw.theme.accent.g, sw.theme.accent.b, 0.16) : "transparent"
                        border.width: cellItem.on ? 1.5 : 0
                        border.color: sw.theme.accent
                    }
                    IconImage {
                        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 14 }
                        implicitSize: 56
                        source: {
                            const e = cellItem.entry;
                            const n = e && e.icon ? e.icon : (cellItem.modelData.appId || "");
                            return Quickshell.iconPath(n, "application-x-executable");
                        }
                    }
                    Text {
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 }
                        width: parent.width - 12
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: cellItem.modelData.title || (cellItem.entry ? cellItem.entry.name : cellItem.modelData.appId) || ""
                        font.family: sw.theme.sans
                        font.pixelSize: 12
                        color: cellItem.on ? sw.theme.text : sw.theme.muted
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: { sw.sel = cellItem.index; sw.commit(); }
                    }
                }
            }
        }
    }
}
