// A screenshot's little picture in the bottom right (her ask 2026-11-27, the Mac's): it slides in just above the tray
// and stays about 6 s (longer while the pointer is on it).
//   * Drag it into an app (Claude, a message, a folder) and it goes there and is NOT saved to her PC.
//   * Leave it and it is saved to Pictures/Screenshots when it goes.
//   * Click it: saved, and it opens.        * The x on it (on hover): thrown away, not saved.
// Until then the picture waits in a hidden folder in her Downloads (Downloads/.taylor-shots: the one folder her sandboxed
// browsers may read, so a drop into Chrome, Edge or Firefox uploads;
// taylor-screenshot clears anything older than 30 minutes). taylor-screenshot captures, then calls pop(path) here (ipc: "shot pop"); a
// new screenshot first calls away(), so this picture is kept and never lands in the next one.
// It never takes the keyboard; it is on the Overlay layer so it shows over a full-screen window too.
// A screen recording shows here the same way (clip(): its first frame as the picture, a play mark and its length; kept
// recordings go to Videos/Screen Recordings; taylor-record). Slide and fade follow the clock, not Qt's animations, which
// stall under her desktop's threaded render loop (TAYLOR's panel, 2026-11-29).
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import QtQuick

PanelWindow {
    id: win
    property QtObject theme
    property string path: ""             // the picture (or recording) now showing ("" = none)
    property string thumb: ""            // a recording's first frame (a picture shows itself)
    property string label: ""            // a recording's length, "0:12"
    property real inAt: 0                // when it started sliding in (0 = not moving)
    property real outAt: 0               // when it started fading away
    property real slideU: 1              // 0 = just off to the right, 1 = in place
    property real fadeU: 0               // 1 = gone
    property bool out: false             // sliding away
    property string grabbed: ""          // the small picture the pointer carries while dragging

    readonly property int pad: 12
    readonly property real ratio: img.implicitWidth > 0 ? img.implicitHeight / img.implicitWidth : 0.5625
    readonly property real cw: Math.round(Math.min(260, 300 / Math.max(0.05, ratio)))
    readonly property real ch: Math.round(cw * ratio)

    anchors { bottom: true; right: true }
    margins { bottom: 66; right: 2 }      // the tray is 52 high, 14 up: this sits just above it
    implicitWidth: cw + 2 * pad
    implicitHeight: ch + 2 * pad
    visible: path !== ""
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "taylor-shot"

    function run(what, p, then) {
        Quickshell.execDetached(["sh", "-c", "/usr/libexec/taylor-screenshot " + what + " \"$1\"" + (then || ""), "sh", p]);
    }
    // keep = saved to Pictures/Screenshots; open = saved, then opened; forget = thrown away
    function finish(how) {
        if (!win.path) return;
        const p = win.path;
        console.info("taylor-shot: " + how);
        if (how === "keep") run("keep", p);
        else if (how === "open") run("keep", p, " | xargs -r -d '\\n' xdg-open");
        else if (how === "forget") run("forget", p);
        // "dropped": it went into an app; the file stays in the waiting folder for the app to read
        win.path = ""; win.thumb = ""; win.label = ""; win.grabbed = ""; win.out = false;
        win.outAt = 0; win.fadeU = 0;
        life.stop();
    }
    function show(p, th, lab) {
        if (win.path) finish("keep");
        win.out = false; win.grabbed = ""; win.outAt = 0; win.fadeU = 0;
        win.thumb = th || ""; win.label = lab || "";
        win.path = p;
        if (win.theme && win.theme.still) { win.slideU = 1; win.inAt = 0; } else { win.slideU = 0; win.inAt = Date.now(); }
        life.restart();
        console.info("taylor-shot: showing" + (th ? " a recording" : ""));
    }
    Timer {
        interval: 4
        repeat: true
        running: win.inAt > 0 || win.outAt > 0
        onTriggered: {
            const now = Date.now();
            if (win.inAt > 0) { const v = Math.min(1, (now - win.inAt) / 260); win.slideU = 1 - Math.pow(1 - v, 3); if (v >= 1) win.inAt = 0; }
            if (win.outAt > 0) { win.fadeU = Math.min(1, (now - win.outAt) / 240); if (win.fadeU >= 1) { win.outAt = 0; win.finish("keep"); } }
        }
    }
    function away() { if (win.path) finish("keep"); }

    // let go over a window = given to that app (not saved); over the bare desktop = it stays, then is saved as usual
    Process {
        id: landed
        command: ["/usr/libexec/taylor-screenshot", "landed"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text.trim() === "window") win.finish("dropped");
                else { console.info("taylor-shot: drag let go on the desktop"); life.restart(); }
            }
        }
    }
    Timer {
        id: life
        interval: 6000
        running: false
        onTriggered: if (ma.containsMouse || xm.containsMouse || ma.drag.active) restart(); else { win.out = true; win.outAt = Date.now(); }
    }

    Item {
        id: slide
        x: (1 - win.slideU) * (win.cw + win.pad)
        width: win.cw + 2 * win.pad; height: win.ch + 2 * win.pad
        opacity: 1 - win.fadeU

        Rectangle {              // a soft shadow
            x: win.pad - 2; y: win.pad + 1; width: win.cw + 4; height: win.ch + 4; radius: 12
            color: Qt.rgba(0, 0, 0, 0.35)
        }
        ClippingRectangle {      // rounds the picture itself (a plain Rectangle's clip is square)
            id: card
            x: win.pad; y: win.pad; width: win.cw; height: win.ch; radius: 10
            color: win.theme ? win.theme.panel : "#161a18"
            Image {
                id: img
                anchors.fill: parent
                source: win.thumb ? "file://" + win.thumb : (win.path ? "file://" + win.path : "")
                sourceSize.width: 520
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                onStatusChanged: if (status === Image.Ready) card.grabToImage(r => win.grabbed = r.url, Qt.size(win.cw * 0.6, win.ch * 0.6))
            }
            // a recording: a play mark in the middle and its length in the corner
            Rectangle {
                visible: win.thumb !== ""
                anchors.centerIn: parent; width: 44; height: 44; radius: 22
                color: Qt.rgba(0, 0, 0, 0.55); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.35)
                Canvas {
                    anchors.fill: parent
                    onPaint: { const x = getContext("2d"); x.reset(); x.fillStyle = "#EDEFEE"; x.beginPath(); x.moveTo(17, 13); x.lineTo(32, 22); x.lineTo(17, 31); x.closePath(); x.fill(); }
                }
            }
            Rectangle {
                visible: win.label !== ""
                anchors { right: parent.right; bottom: parent.bottom; margins: 7 }
                width: len.implicitWidth + 12; height: 20; radius: 6
                color: Qt.rgba(0, 0, 0, 0.6)
                Text { id: len; anchors.centerIn: parent; text: win.label; color: "#EDEFEE"; font.pixelSize: 12; font.family: win.theme ? win.theme.sans : "" }
            }
            Rectangle { anchors.fill: parent; radius: 10; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.28) }
            scale: ma.pressed && !ma.drag.active ? 0.97 : 1
            Behavior on scale { NumberAnimation { duration: 90 } }
        }

        // what the drag carries: the file itself (text/uri-list is what apps and Files take as a dropped file)
        Item {
            id: carry
            width: card.width; height: card.height
            Drag.active: ma.drag.active
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction
            Drag.proposedAction: Qt.CopyAction
            Drag.mimeData: ({ "text/uri-list": "file://" + encodeURI(win.path) + "\r\n" })
            Drag.imageSource: win.grabbed
            Drag.hotSpot.x: card.width * 0.3; Drag.hotSpot.y: card.height * 0.3
            Drag.onDragStarted: console.info("taylor-shot: drag started")
            Drag.onDragFinished: (action) => {
                carry.x = 0; carry.y = 0;
                if (action !== Qt.IgnoreAction) win.finish("dropped");
                else landed.running = true      // Wayland apps often take the file without saying so: ask where it was let go

            }
        }
        MouseArea {
            id: ma
            x: win.pad; y: win.pad; width: win.cw; height: win.ch
            hoverEnabled: true
            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
            drag.target: carry
            drag.threshold: 6
            onClicked: win.finish("open")
        }
        // the x, on hover: throw it away
        Rectangle {
            id: xBtn
            objectName: "shotx"
            x: win.pad + 6; y: win.pad + 6; width: 24; height: 24; radius: 12
            color: xm.containsMouse ? Qt.rgba(0, 0, 0, 0.85) : Qt.rgba(0, 0, 0, 0.6)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.3)
            opacity: ma.containsMouse || xm.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
            Text { anchors.centerIn: parent; text: "×"; color: "#EDEFEE"; font.pixelSize: 17; font.family: win.theme ? win.theme.sans : "" }
            MouseArea { id: xm; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: win.finish("forget") }
        }
    }
}
