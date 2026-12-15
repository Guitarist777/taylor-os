// TAYLOR OS Viewer: her pictures and videos in their own window, in her colours (her ask 2026-11-29: "screenshots make me
// open chrome and I do not like that. I also want a video playback viewer too").
// taylor-view FILE opens it (it is the default for pictures and videos; a screenshot's little picture opens here).
//
// Pictures: fit to the window; the wheel zooms where the pointer is, a drag moves it, a double click goes between fit
// and actual size. Videos: they start playing; Space or a click plays and pauses, the bar under it seeks, Left / Right
// go 5 s back and on, Up / Down the volume, M mutes. Both: the arrows at the sides (and Page Up / Page Down, or Left /
// Right for pictures) go through the other pictures and videos in the same folder; Ctrl+C copies a picture; Delete
// moves it to the trash (it can be brought back from there); F or a double click on a video fills the screen; Esc
// leaves full screen, then closes.
// Its window's title ends in " — Viewer": the window switcher, the dock and the minimised chips know it by that
// (quickshell windows all share one app name).
import Quickshell
import Quickshell.Io
import QtQuick
import QtMultimedia

ShellRoot {
    id: root
    // her colours (Theme.qml's TAYLOR scheme)
    readonly property color bg: "#0B0D0C"
    readonly property color panel: "#171918"
    readonly property color text: "#EDEFEE"
    readonly property color muted: "#9AA19D"
    readonly property color accent: "#4FB386"
    readonly property color line: Qt.rgba(1, 1, 1, 0.10)
    readonly property string sans: "Manrope"

    readonly property var picExt: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "avif", "heic", "tif", "tiff", "svg"]
    readonly property var vidExt: ["mp4", "mkv", "webm", "mov", "m4v", "avi"]
    function ext(p) { const m = /\.([^./]+)$/.exec(p || ""); return m ? m[1].toLowerCase() : ""; }
    function isVideo(p) { return vidExt.indexOf(ext(p)) >= 0; }
    function baseName(p) { return String(p || "").split("/").pop(); }
    function dirOf(p) { const s = String(p || ""); return s.slice(0, s.lastIndexOf("/")) || "/"; }

    property string path: Quickshell.env("TAYLOR_VIEW_FILE") || ""
    property var siblings: []           // the pictures and videos in the same folder, by name
    readonly property int at: siblings.indexOf(path)
    readonly property bool video: isVideo(path)
    property string note: ""             // a short line at the bottom ("Copied", "Moved to the trash")

    // the folder's other pictures and videos
    Process {
        id: lister
        command: ["sh", "-c", "cd \"$1\" && ls -1 -- 2>/dev/null", "sh", root.dirOf(root.path)]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.dirOf(root.path);
                root.siblings = this.text.split("\n").filter((n) => n && (root.picExt.indexOf(root.ext(n)) >= 0 || root.vidExt.indexOf(root.ext(n)) >= 0))
                    .sort((a, b) => a.localeCompare(b, undefined, { numeric: true })).map((n) => d + "/" + n);
            }
        }
    }
    Component.onCompleted: { if (path) lister.running = true; console.info("taylor-viewer: open " + (video ? "a video" : "a picture")); }
    function go(step) {
        if (siblings.length < 2) return;
        const i = at < 0 ? 0 : (at + step + siblings.length) % siblings.length;
        path = siblings[i];
        view.reset();
    }
    function flash(t) { note = t; noteT.restart(); }
    Timer { id: noteT; interval: 1800; onTriggered: root.note = "" }
    function copy() {
        if (video) return;
        Quickshell.execDetached(["sh", "-c", "wl-copy --type \"$(file -b --mime-type \"$1\")\" < \"$1\"", "sh", path]);
        flash("Copied");
    }
    function trash() {
        const gone = path;
        const rest = siblings.filter((p) => p !== gone);
        Quickshell.execDetached(["gio", "trash", "--", gone]);
        console.info("taylor-viewer: moved to the trash");
        if (!rest.length) { Qt.quit(); return; }
        const i = Math.min(Math.max(0, at), rest.length - 1);
        siblings = rest; path = rest[i]; view.reset();
        flash("Moved to the trash");
    }

    FloatingWindow {
        id: view
        title: root.baseName(root.path) + " — Viewer"
        color: root.bg
        // never bigger than 90% of her screen (VM run 46329868247: 1320 x 840 on a 1280 x 800 screen put its edges and
        // the side arrows off the screen)
        readonly property real maxW: (Quickshell.screens.length ? Quickshell.screens[0].width : 1920) * 0.9
        readonly property real maxH: (Quickshell.screens.length ? Quickshell.screens[0].height : 1080) * 0.9
        implicitWidth: Math.round(Math.min(maxW, 1600, Math.max(640, (pic.implicitWidth || 1280) + 40)))
        implicitHeight: Math.round(Math.min(maxH, 1000, Math.max(420, (pic.implicitHeight || 720) + 120)))
        visible: true
        onVisibleChanged: if (!visible) Qt.quit()

        // pictures: zoom (1 = fit) and where the picture sits
        property real zoom: 1
        property real ox: 0
        property real oy: 0
        readonly property real fitScale: pic.implicitWidth > 0 ? Math.min(stage.width / pic.implicitWidth, stage.height / pic.implicitHeight, 1) : 1
        function reset() { zoom = 1; ox = 0; oy = 0; }

        Item {
            id: stage
            anchors { left: parent.left; right: parent.right; top: parent.top; bottom: bar.top }
            clip: true
            focus: true

            Image {
                id: pic
                visible: !root.video
                source: !root.video && root.path ? "file://" + root.path : ""
                asynchronous: true
                cache: false
                autoTransform: true
                smooth: view.zoom * view.fitScale < 2
                mipmap: true
                width: implicitWidth * view.fitScale * view.zoom
                height: implicitHeight * view.fitScale * view.zoom
                x: (stage.width - width) / 2 + view.ox
                y: (stage.height - height) / 2 + view.oy
            }
            Text {
                anchors.centerIn: parent
                visible: !root.video && pic.status === Image.Error
                text: "Couldn't open this picture."
                color: root.muted; font.family: root.sans; font.pixelSize: 15
            }

            MediaPlayer {
                id: player
                source: root.video && root.path ? "file://" + root.path : ""
                videoOutput: vout
                audioOutput: AudioOutput { id: aout; volume: 0.8 }
                onSourceChanged: if (source != "") play()
                onErrorOccurred: (e, s) => console.warn("taylor-viewer: video error " + s)
            }
            VideoOutput {
                id: vout
                anchors.fill: parent
                visible: root.video
                fillMode: VideoOutput.PreserveAspectFit
            }
            // the big play mark while paused
            Rectangle {
                visible: root.video && player.playbackState !== MediaPlayer.PlayingState
                anchors.centerIn: parent; width: 72; height: 72; radius: 36
                color: Qt.rgba(0, 0, 0, 0.5); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.3)
                Canvas {
                    anchors.fill: parent
                    onPaint: { const x = getContext("2d"); x.reset(); x.fillStyle = "#EDEFEE"; x.beginPath(); x.moveTo(29, 22); x.lineTo(52, 36); x.lineTo(29, 50); x.closePath(); x.fill(); }
                }
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                property real px: 0
                property real py: 0
                property bool dragged: false
                cursorShape: !root.video && view.zoom > 1 ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
                onPressed: (m) => { px = m.x; py = m.y; dragged = false; }
                onPositionChanged: (m) => {
                    if (!pressed || root.video) return;
                    if (Math.abs(m.x - px) + Math.abs(m.y - py) > 2) dragged = true;
                    view.ox += m.x - px; view.oy += m.y - py; px = m.x; py = m.y;
                }
                onClicked: if (root.video && !dragged) { if (player.playbackState === MediaPlayer.PlayingState) player.pause(); else player.play(); }
                onDoubleClicked: (m) => {
                    if (root.video) { root.toggleFull(); return; }
                    if (view.zoom !== 1) view.reset();
                    else { const z = 1 / Math.max(0.01, view.fitScale); view.zoom = Math.max(1, z); view.ox = (stage.width / 2 - m.x) * (view.zoom - 1); view.oy = (stage.height / 2 - m.y) * (view.zoom - 1); }
                }
                onWheel: (w) => {
                    if (root.video) return;
                    const f = w.angleDelta.y > 0 ? 1.15 : 1 / 1.15;
                    const nz = Math.max(1, Math.min(40, view.zoom * f));
                    const k = nz / view.zoom;
                    // keep the spot under the pointer where it is
                    const cx = w.x - stage.width / 2 - view.ox, cy = w.y - stage.height / 2 - view.oy;
                    view.ox -= cx * (k - 1); view.oy -= cy * (k - 1);
                    view.zoom = nz;
                    if (nz === 1) { view.ox = 0; view.oy = 0; }
                }
            }

            // the side arrows, on hover, when the folder has more
            Repeater {
                model: root.siblings.length > 1 ? [-1, 1] : []
                delegate: Rectangle {
                    required property int modelData
                    objectName: modelData < 0 ? "prev" : "next"
                    anchors.verticalCenter: parent.verticalCenter
                    x: modelData < 0 ? 16 : stage.width - width - 16
                    width: 44; height: 44; radius: 22
                    color: sideHit.containsMouse ? Qt.rgba(0, 0, 0, 0.7) : Qt.rgba(0, 0, 0, 0.45)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.2)
                    opacity: area.containsMouse || sideHit.containsMouse ? 1 : 0
                    Text { anchors.centerIn: parent; text: modelData < 0 ? "‹" : "›"; color: root.text; font.pixelSize: 30; anchors.verticalCenterOffset: -2 }
                    MouseArea { id: sideHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.go(parent.modelData) }
                }
            }

            Keys.onPressed: (e) => {
                const ctrl = e.modifiers & Qt.ControlModifier;
                if (e.key === Qt.Key_Escape) { if (root.full) root.toggleFull(); else Qt.quit(); }
                else if (e.key === Qt.Key_F || e.key === Qt.Key_F11) root.toggleFull();
                else if (e.key === Qt.Key_PageDown) root.go(1);
                else if (e.key === Qt.Key_PageUp) root.go(-1);
                else if (e.key === Qt.Key_Delete) root.trash();
                else if (ctrl && e.key === Qt.Key_C) root.copy();
                else if (ctrl && (e.key === Qt.Key_Plus || e.key === Qt.Key_Equal)) view.zoom = Math.min(40, view.zoom * 1.25);
                else if (ctrl && e.key === Qt.Key_Minus) { view.zoom = Math.max(1, view.zoom / 1.25); if (view.zoom === 1) view.reset(); }
                else if (ctrl && e.key === Qt.Key_0) view.reset();
                else if (root.video) {
                    if (e.key === Qt.Key_Space) { if (player.playbackState === MediaPlayer.PlayingState) player.pause(); else player.play(); }
                    else if (e.key === Qt.Key_Left) player.position = Math.max(0, player.position - 5000);
                    else if (e.key === Qt.Key_Right) player.position = Math.min(player.duration, player.position + 5000);
                    else if (e.key === Qt.Key_Up) aout.volume = Math.min(1, aout.volume + 0.1);
                    else if (e.key === Qt.Key_Down) aout.volume = Math.max(0, aout.volume - 0.1);
                    else if (e.key === Qt.Key_M) aout.muted = !aout.muted;
                    else return;
                } else {
                    if (e.key === Qt.Key_Left) root.go(-1);
                    else if (e.key === Qt.Key_Right || e.key === Qt.Key_Space) root.go(1);
                    else return;
                }
                e.accepted = true;
            }
        }

        // the bar along the bottom
        Rectangle {
            id: bar
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: root.full ? 0 : 52
            visible: !root.full
            color: root.panel
            Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; color: root.line }

            Row {      // left: the name, where it is in the folder
                anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                spacing: 12
                Text {
                    text: root.baseName(root.path)
                    color: root.text; font.family: root.sans; font.pixelSize: 13
                    elide: Text.ElideMiddle
                    width: Math.min(implicitWidth, bar.width * (root.video ? 0.22 : 0.45))
                }
                Text {
                    visible: root.siblings.length > 1 && root.at >= 0
                    text: (root.at + 1) + " of " + root.siblings.length
                    color: root.muted; font.family: root.sans; font.pixelSize: 12
                }
                Text {
                    visible: !root.video && pic.implicitWidth > 0
                    text: Math.round(view.fitScale * view.zoom * 100) + "%"
                    color: root.muted; font.family: root.sans; font.pixelSize: 12
                }
            }

            // a video's controls: play, time, the seek bar, volume
            Row {
                visible: root.video
                anchors { left: parent.left; leftMargin: Math.round(bar.width * 0.3); right: tools.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                spacing: 12
                Rectangle {
                    objectName: "playbtn"
                    width: 32; height: 32; radius: 16; color: playHit.containsMouse ? root.accent : Qt.rgba(1, 1, 1, 0.08)
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        anchors.centerIn: parent
                        text: player.playbackState === MediaPlayer.PlayingState ? "❚❚" : "▶"
                        color: root.text; font.pixelSize: player.playbackState === MediaPlayer.PlayingState ? 10 : 13
                    }
                    MouseArea { id: playHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: if (player.playbackState === MediaPlayer.PlayingState) player.pause(); else player.play() }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    function t(ms) { const s = Math.floor(Math.max(0, ms) / 1000); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }
                    text: t(player.position) + " / " + t(player.duration)
                    color: root.muted; font.family: root.sans; font.pixelSize: 12
                }
                Item {     // the seek bar
                    id: seek
                    objectName: "seekbar"
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(80, parent.width - 32 - 12 - 90 - 12 - 12 - 80)
                    height: 24
                    readonly property real f: player.duration > 0 ? player.position / player.duration : 0
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.12) }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * seek.f; height: 4; radius: 2; color: root.accent }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; x: parent.width * seek.f - 6; width: 12; height: 12; radius: 6; color: root.text; visible: seekHit.containsMouse || seekHit.pressed }
                    MouseArea {
                        id: seekHit
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        function to(x) { if (player.duration > 0) player.position = Math.max(0, Math.min(1, x / width)) * player.duration; }
                        onPressed: (m) => to(m.x)
                        onPositionChanged: (m) => { if (pressed) to(m.x); }
                    }
                }
                Item {     // volume
                    anchors.verticalCenter: parent.verticalCenter
                    width: 80; height: 24
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.12) }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * (aout.muted ? 0 : aout.volume); height: 4; radius: 2; color: aout.muted ? root.muted : root.text }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        function to(x) { aout.muted = false; aout.volume = Math.max(0, Math.min(1, x / width)); }
                        onPressed: (m) => to(m.x)
                        onPositionChanged: (m) => { if (pressed) to(m.x); }
                    }
                }
            }

            Row {      // right: copy, show in Files, trash
                id: tools
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                spacing: 6
                Repeater {
                    model: [
                        { n: "copy", t: "Copy", show: !root.video },
                        { n: "folder", t: "Show in Files", show: true },
                        { n: "trash", t: "Delete", show: true }
                    ].filter((b) => b.show)
                    delegate: Rectangle {
                        required property var modelData
                        objectName: "tool-" + modelData.n
                        height: 32; width: lbl.implicitWidth + 24; radius: 10
                        color: toolHit.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                        border.width: 1; border.color: root.line
                        Text { id: lbl; anchors.centerIn: parent; text: modelData.t; color: root.text; font.family: root.sans; font.pixelSize: 12 }
                        MouseArea {
                            id: toolHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const n = parent.modelData.n;
                                if (n === "copy") root.copy();
                                else if (n === "trash") root.trash();
                                else Quickshell.execDetached(["dbus-send", "--session", "--dest=org.freedesktop.FileManager1", "--type=method_call",
                                                              "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1.ShowItems",
                                                              "array:string:file://" + root.path, "string:"]);
                            }
                        }
                    }
                }
            }
        }

        // a short note ("Copied")
        Rectangle {
            visible: root.note !== ""
            anchors { horizontalCenter: parent.horizontalCenter; bottom: bar.top; bottomMargin: 16 }
            width: nt.implicitWidth + 28; height: 34; radius: 12
            color: root.panel; border.width: 1; border.color: root.line
            Text { id: nt; anchors.centerIn: parent; text: root.note; color: root.text; font.family: root.sans; font.pixelSize: 13 }
        }
    }

    // full screen: Hyprland's own (the window keeps its place to come back to)
    property bool full: false
    function toggleFull() {
        full = !full;
        Quickshell.execDetached(["hyprctl", "eval", "if taylor and taylor.toggleFull then taylor.toggleFull() end"]);
    }

    // for the checks: what is showing
    IpcHandler {
        target: "viewer"
        function state(): string {
            return "file=" + root.baseName(root.path) + " video=" + root.video + " at=" + root.at + "/" + root.siblings.length
                + " zoom=" + view.zoom.toFixed(2) + " playing=" + (player.playbackState === MediaPlayer.PlayingState)
                + " pos=" + player.position + " dur=" + player.duration + " pic=" + pic.status + " full=" + root.full;
        }
    }
}
