// Her Windows-style taskbar (her ask 2026-12-08: "the bottom right little thing should just be like how windows does its
// bottom bar... the bar at the top should integrate into that... the option to have it look like that in settings... with
// the option to pin things to said taskbar"; her pick: Windows 11, centered). Settings > Appearance > Taskbar switches
// between this and the floating dock at the top (Prefs.taskbarStyle); both stay, so she can see which she likes using.
//
// One bar along the bottom of her main screen, 48 px (more on a bigger screen), that windows stay above (a maximised window
// stops at it; a full-screen game covers it). In the middle: TAYLOR's dial (opens TAYLOR), search (her launcher), then the
// pinned apps, then any other open app. On the right: the notification count, power, and the tray (wifi, Bluetooth,
// sound, TAYLOR's dot, time and date: TrayRow.qml, the same as the floating tray).
//   * An app: a click opens it; on the app she is in, a click minimises it; on an open one, a click brings it forward
//     (Dock.qml's launch(), the dock's own behaviour, used as is). A small line under an open app; a longer green one under
//     the app she is in. An app that is starting breathes; an app not on the PC yet is dimmed.
//   * Right-click: Pin to taskbar / Unpin from taskbar, and Close window(s) for an open app.
//   * Hover: the app's name over it (after 0.5 s).
// Pins live in Prefs.taskbarPins (ids, comma separated; empty = the dock's own list). Ids are the dock's (files, edge,
// steam, ...; "browser" is whichever browser the dock's Browser slot shows) or "app:<app id>" for any other app.
// The log says what it does (ids and counts): "taylor-taskbar: ..." lines.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

Scope {
    id: tb
    property var screen: null
    property var dock: null                // Dock.qml: its apps, icons, launch() and what is running
    property QtObject theme
    property real arrive: 1
    property int waiting: 0
    property bool wants: false
    property bool hiddenForFullscreen: false
    signal countClicked()
    signal taylorClicked()                 // her dot in the tray
    signal openTaylor()                    // the dial at the start of the bar
    signal openLauncher()                  // search
    signal touched()                       // any press on the bar (the window switcher closes, 2026-12-10)

    readonly property bool on: Prefs.taskbarStyle === "taskbar"
    readonly property real s: Math.max(1, (screen ? screen.height : 1440) / 1440)
    readonly property int h: Math.round(48 * s)
    readonly property int bw: Math.round(44 * s)       // a button
    readonly property int bh: Math.round(40 * s)
    readonly property int ic: Math.round(24 * s)       // an icon

    // ---- what is on the bar ----
    readonly property var defaultPins: ["files", "browser", "terminal", "steam", "spotify", "messages", "scriptorium", "edgeboard", "keyvault", "mixer", "settings"]
    readonly property var pinList: Prefs.taskbarPins ? Prefs.taskbarPins.split(",").filter((x) => x) : defaultPins
    function realKey(p) { return p === "browser" ? dock.groupShows("browser") : p === "games" ? dock.groupShows("games") : p; }
    function keyOf(t) {
        const appId = t.appId || "", title = t.title || "";
        for (const k in dock.apps) { const a = dock.apps[k]; if (a.match && dock.matches(a, t)) return k; }
        if (/^(org\.)?quickshell$/i.test(appId)) return / — Viewer$/.test(title) ? "app:taylor-viewer" : "";   // the desktop's own pieces
        return appId ? "app:" + appId : "";
    }
    readonly property var buttons: {
        const run = {}, order = [];
        for (const t of ToplevelManager.toplevels.values) {
            const act = t.activated, ti = t.title;                   // read here so a change of either redoes this
            const k = keyOf(t);
            if (!k) continue;
            if (!run[k]) { run[k] = { n: 0, act: false }; order.push(k); }
            run[k].n++;
            if (act) run[k].act = true;
        }
        const out = [], seen = {};
        for (const p of pinList) {
            const k = realKey(p);
            if (seen[k] || (!dock.apps[k] && k.indexOf("app:") !== 0)) continue;
            seen[k] = true;
            out.push({ k: k, pin: p, pinned: true, n: run[k] ? run[k].n : 0, act: run[k] ? run[k].act : false });
        }
        for (const k of order) if (!seen[k]) { seen[k] = true; out.push({ k: k, pin: k, pinned: false, n: run[k].n, act: run[k].act }); }
        return out;
    }
    function entryOf(k) { return k.indexOf("app:") === 0 ? DesktopEntries.heuristicLookup(k.slice(4)) : null; }
    function iconOf(k) {
        if (dock.apps[k]) return dock.iconFor(k);
        const e = entryOf(k);
        return Quickshell.iconPath(e && e.icon ? e.icon : k.slice(4), "application-x-executable");
    }
    function nameOf(k) {
        if (dock.apps[k]) return dock.apps[k].tip || dock.apps[k].name;
        const e = entryOf(k);
        return e && e.name ? e.name : k.slice(4);
    }

    // ---- doing things ----
    property var pendingBring: null
    Timer { id: bringLater; interval: 150; onTriggered: { const all = ToplevelManager.toplevels.values; if (tb.pendingBring && all.indexOf(tb.pendingBring) >= 0) tb.pendingBring.activate(); tb.pendingBring = null; } }
    function clicked(b) {
        console.info("taylor-taskbar: click " + b.k + (b.n ? " (" + b.n + " open" + (b.act ? ", the one she is in" : "") + ")" : ""));
        if (dock.apps[b.k]) { dock.launch(b.k); return; }
        const ts = ToplevelManager.toplevels.values.filter((t) => keyOf(t) === b.k);
        if (ts.some((t) => t.activated)) {
            Quickshell.execDetached(["hyprctl", "eval", "if taylor and taylor.minimize then taylor.minimize(hl.get_active_window()) end"]);
            return;
        }
        if (ts.length) {
            const w = ts[ts.length - 1];
            Quickshell.execDetached(["hyprctl", "eval", "if taylor and taylor.unhide then taylor.unhide() end; if taylor and taylor.unminimize then taylor.unminimize('" + String(w.appId || "").replace(/'/g, "") + "') end"]);
            tb.pendingBring = w; bringLater.restart();
            return;
        }
        const e = entryOf(b.k);
        if (e) { console.info("taylor-taskbar: launch " + e.id + ".desktop"); e.execute(); }
        else console.info("taylor-taskbar: no way to open " + b.k);
    }
    function savePins(list) {
        Prefs.taskbarPins = list.join(",");
        console.info("taylor-taskbar: pins now " + list.join(","));
    }
    function pin(b) { const l = pinList.slice(); if (l.indexOf(b.pin) < 0) l.push(b.pin); savePins(l); }
    function unpin(b) { savePins(pinList.filter((p) => p !== b.pin)); }
    function closeAll(b) {
        const ts = ToplevelManager.toplevels.values.filter((t) => keyOf(t) === b.k);
        console.info("taylor-taskbar: close " + b.k + " (" + ts.length + " windows)");
        for (const t of ts) t.close();
    }

    // ---- the menu (right-click) and the name on hover: drawn in one see-through window over the screen ----
    property var menuFor: null               // a button's model, or "power"
    property real menuX: 0
    property string tip: ""
    property real tipX: 0
    Timer { id: tipWait; interval: 500; property string want: ""; property real wx: 0; onTriggered: { tb.tip = want; tb.tipX = wx; } }
    function hover(name, x) { if (name) { tipWait.want = name; tipWait.wx = x; if (tb.tip) { tb.tip = name; tb.tipX = x; } else tipWait.restart(); } else { tipWait.stop(); tb.tip = ""; } }
    readonly property var menuItems: {
        const m = menuFor;
        if (!m) return [];
        if (m === "power") return ["lock", "sleep", "restart", "shutdown"].map((k) => ({ label: dock.apps[k].name, act: "power:" + k }));
        const out = [];
        if (m.n) out.push({ label: m.n > 1 ? "Close all windows" : "Close window", act: "close" });
        out.push(m.pinned ? { label: "Unpin from taskbar", act: "unpin" } : { label: "Pin to taskbar", act: "pin" });
        return out;
    }
    function doMenu(act) {
        const m = menuFor;
        menuFor = null;
        if (act.indexOf("power:") === 0) {
            const k = act.slice(6);
            console.info("taylor-taskbar: power: " + k);
            Quickshell.execDetached(dock.apps[k].act);
            return;
        }
        if (act === "close") closeAll(m);
        else if (act === "pin") pin(m);
        else if (act === "unpin") unpin(m);
    }

    function places() {
        const out = [];
        const y = Math.round((bar.screen ? bar.screen.height : 1440) - tb.h / 2);
        for (let i = 0; i < mid.children.length; i++) {
            const c = mid.children[i];
            if (!c.visible || c.tipText === undefined) continue;
            const key = c.modelData ? c.modelData.k : (c.tipText === "TAYLOR" ? "dial" : c.tipText.toLowerCase());
            out.push(key + "=" + Math.round(c.mapToItem(null, c.width / 2, 0).x) + "," + y);
        }
        for (let i = 0; i < right.children.length; i++) {
            const c = right.children[i];
            if (c.visible && c.tipText !== undefined) out.push((c.tipText === "Power" ? "power" : "count") + "=" + Math.round(c.mapToItem(null, c.width / 2, 0).x) + "," + y);
        }
        for (let i = 0; i < tray.children.length; i++) {
            const c = tray.children[i];
            if (c.visible && c.width > 0) out.push("tray" + i + "=" + Math.round(c.mapToItem(null, c.width / 2, 0).x) + "," + y);
        }
        return out.join(" ");
    }

    // ================= the bar =================
    PanelWindow {
        id: bar
        screen: tb.screen
        visible: tb.on && !tb.hiddenForFullscreen
        anchors { bottom: true; left: true; right: true }
        implicitHeight: tb.h
        exclusiveZone: tb.h
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "taylor-taskbar"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        // sees every press on the bar without taking it from the button under it
        PointHandler { acceptedButtons: Qt.AllButtons; onActiveChanged: if (active) tb.touched() }

        Rectangle {
            anchors.fill: parent
            opacity: tb.arrive
            color: Qt.rgba(tb.theme.panel.r, tb.theme.panel.g, tb.theme.panel.b, 0.96)
            Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; color: tb.theme.line }

            // ---- the middle: TAYLOR, search, the apps ----
            Row {
                id: mid
                anchors.centerIn: parent
                spacing: Math.round(4 * tb.s)

                TbButton {
                    tbar: tb; tipText: "TAYLOR"
                    onTap: { console.info("taylor-taskbar: the dial opens TAYLOR"); tb.openTaylor(); }
                    Item {
                        anchors.centerIn: parent
                        width: tb.ic; height: tb.ic
                        Rectangle { anchors.centerIn: parent; width: tb.ic * 0.78; height: width; radius: width / 2; color: "transparent"; border.width: Math.max(2, 2 * tb.s); border.color: tb.theme.accent }
                        Rectangle { anchors.centerIn: parent; width: tb.ic * 0.26; height: width; radius: width / 2; color: tb.theme.accent }
                    }
                }
                TbButton {
                    tbar: tb; tipText: "Search"
                    onTap: { console.info("taylor-taskbar: search opens the launcher"); tb.openLauncher(); }
                    IconImage { anchors.centerIn: parent; implicitSize: Math.round(tb.ic * 0.85); source: Quickshell.iconPath("system-search", "edit-find") }
                }
                Rectangle { width: 1; height: tb.bh * 0.5; anchors.verticalCenter: parent.verticalCenter; color: tb.theme.line }

                Repeater {
                    model: tb.buttons
                    delegate: TbButton {
                        id: ab
                        required property var modelData
                        tbar: tb
                        tipText: tb.nameOf(modelData.k)
                        current: modelData.act
                        onTap: tb.clicked(modelData)
                        onMenu: (x) => { tb.menuX = x; tb.menuFor = modelData; console.info("taylor-taskbar: menu for " + modelData.k); }
                        readonly property bool starting: tb.dock.loading[modelData.k] !== undefined
                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: tb.ic
                            source: tb.iconOf(ab.modelData.k)
                            opacity: !tb.dock.present(ab.modelData.k) ? 0.45 : ab.starting ? 0.55 + 0.45 * Math.sin(tb.dock.clock * 4.5) : 1
                        }
                        // open: a short line; the app she is in: a longer green one
                        Rectangle {
                            visible: ab.modelData.n > 0
                            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Math.round(2 * tb.s) }
                            width: ab.modelData.act ? Math.round(16 * tb.s) : Math.round(6 * tb.s)
                            height: Math.max(3, Math.round(3 * tb.s)); radius: height / 2
                            color: ab.modelData.act ? tb.theme.accent : tb.theme.muted
                        }
                    }
                }
            }

            // ---- the right: notifications, power, the tray ----
            Row {
                id: right
                anchors { right: parent.right; rightMargin: Math.round(10 * tb.s); verticalCenter: parent.verticalCenter }
                spacing: Math.round(6 * tb.s)
                TbButton {
                    visible: tb.waiting > 0
                    tbar: tb; tipText: tb.waiting + " waiting"
                    width: Math.max(tb.bw, num.implicitWidth + 24 * tb.s)
                    onTap: { console.info("taylor-notes: the count was clicked"); tb.countClicked(); }
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.max(26 * tb.s, num.implicitWidth + 14 * tb.s); height: 26 * tb.s; radius: height / 2
                        color: tb.theme.accent
                        Text { id: num; anchors.centerIn: parent; text: String(tb.waiting); font.family: tb.theme.sans; font.weight: Font.DemiBold; font.pixelSize: Math.round(13 * tb.s); color: tb.theme.accentInk }
                    }
                }
                TbButton {
                    tbar: tb; tipText: "Power"
                    onTap: (x) => { tb.menuX = x; tb.menuFor = "power"; console.info("taylor-taskbar: power menu"); }
                    onMenu: (x) => { tb.menuX = x; tb.menuFor = "power"; }
                    IconImage { anchors.centerIn: parent; implicitSize: Math.round(tb.ic * 0.8); source: Quickshell.iconPath("system-shutdown", "application-exit") }
                }
                Item {
                    width: tray.width + 20 * tb.s; height: tb.bh
                    anchors.verticalCenter: parent.verticalCenter
                    TrayRow {
                        id: tray
                        anchors.centerIn: parent
                        theme: tb.theme
                        wants: tb.wants
                        active: bar.visible
                        onTaylorClicked: tb.taylorClicked()
                    }
                }
            }
        }
    }

    // ================= over the screen: the name on hover (takes no clicks) =================
    PanelWindow {
        screen: tb.screen
        visible: bar.visible && tb.tip !== "" && !tb.menuFor
        anchors { bottom: true; left: true; right: true }
        margins { bottom: tb.h + Math.round(6 * tb.s) }
        implicitHeight: Math.round(34 * tb.s)
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "taylor-taskbar-tip"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}
        Rectangle {
            x: Math.max(4, Math.min(parent.width - width - 4, tb.tipX - width / 2)); y: 0
            width: tipText.implicitWidth + 20 * tb.s; height: parent.height
            radius: 6 * tb.s
            color: tb.theme.panel
            border.color: tb.theme.line; border.width: 1
            Text { id: tipText; anchors.centerIn: parent; text: tb.tip; font.family: tb.theme.sans; font.pixelSize: Math.round(13 * tb.s); color: tb.theme.text }
        }
    }

    // ================= the menu: a click anywhere else closes it =================
    PanelWindow {
        screen: tb.screen
        visible: bar.visible && tb.menuFor !== null
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "taylor-taskbar-menu"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: { console.info("taylor-taskbar: menu closed"); tb.menuFor = null; } }
        Rectangle {
            id: menu
            readonly property int rowH: Math.round(36 * tb.s)
            width: Math.round(210 * tb.s)
            height: tb.menuItems.length * rowH + 12 * tb.s
            x: Math.max(6, Math.min(parent.width - width - 6, tb.menuX - width / 2))
            y: parent.height - tb.h - height - Math.round(8 * tb.s)
            radius: 8 * tb.s
            color: tb.theme.panel
            border.color: tb.theme.line; border.width: 1
            Column {
                anchors { fill: parent; margins: 6 * tb.s }
                Repeater {
                    model: tb.menuItems
                    delegate: Rectangle {
                        required property var modelData
                        width: parent.width; height: menu.rowH; radius: 5 * tb.s
                        color: mi.containsMouse ? Qt.rgba(tb.theme.text.r, tb.theme.text.g, tb.theme.text.b, 0.08) : "transparent"
                        Text { anchors { left: parent.left; leftMargin: 12 * tb.s; verticalCenter: parent.verticalCenter } text: parent.modelData.label; font.family: tb.theme.sans; font.pixelSize: Math.round(14 * tb.s); color: tb.theme.text }
                        MouseArea { id: mi; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tb.doMenu(parent.modelData.act) }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "taskbar"
        function list(): string { return tb.buttons.map((b) => b.k + (b.pinned ? "" : "(open)") + (b.act ? "*" : "")).join(" "); }
        function click(k: string): string { const b = tb.buttons.find((x) => x.k === k); if (!b) return "none"; tb.clicked(b); return "ok"; }
        function pin(k: string): string { const b = tb.buttons.find((x) => x.k === k); if (!b) return "none"; tb.pin(b); return "ok"; }
        function unpin(k: string): string { const b = tb.buttons.find((x) => x.k === k); if (!b) return "none"; tb.unpin(b); return "ok"; }
        function style(): string { return Prefs.taskbarStyle; }
        // where each button is on the screen, for the virtual PC's real clicks: "key=x,y key=x,y ..." (dial, search, the apps,
        // notifications, power) and the tray's icons ("tray0=x,y ..."), in screen pixels
        function places(): string { return tb.places(); }
    }
}
