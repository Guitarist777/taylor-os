// The red "Recording 0:12" pill while a screen recording runs (her ask 2026-11-29; taylor-record). It sits just above the
// clock, in the tray's look, with a slowly pulsing red dot and a stop square; a click anywhere on it stops the recording
// (Windows key + Shift + R again does too). taylor-record says "started" / "stopped" here (ipc "record"); at start this
// also asks taylor-record, so a recording that was already running when the desktop restarted still shows.
// The time and the pulse follow the clock (Qt's animations stall under her desktop's threaded render loop). On the Top
// layer, so a full-screen game covers it (and it is not in a recording of the game); the keys still stop it.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Scope {
    id: rc
    property var screen
    property QtObject theme
    property bool on: false
    property real t0: 0
    property real nowT: 0

    function stop() {
        console.info("taylor-record: stop asked");
        Quickshell.execDetached(["/usr/libexec/taylor-record", "stop"]);
    }

    IpcHandler {
        target: "record"
        function started(): string { rc.on = true; rc.t0 = Date.now(); rc.nowT = rc.t0; console.info("taylor-record: recording"); return "ok"; }
        function stopped(): string { rc.on = false; console.info("taylor-record: stopped"); return "ok"; }
        function state(): string { return rc.on ? "recording" : "idle"; }
    }
    Process {
        running: true
        command: ["/usr/libexec/taylor-record", "status"]
        stdout: StdioCollector { onStreamFinished: if (this.text.trim() === "recording") { rc.on = true; rc.t0 = Date.now(); } }
    }
    Timer { interval: 50; repeat: true; running: rc.on; onTriggered: rc.nowT = Date.now() }

    PanelWindow {
        id: pillW
        screen: rc.screen
        anchors { bottom: true; right: true }
        margins { bottom: 14 + 52 + 10; right: 14 }   // just above the tray (52 high, 14 up)
        implicitWidth: pill.width
        implicitHeight: 40
        color: "transparent"
        visible: rc.on
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "taylor-record"

        Rectangle {
            id: pill
            objectName: "recordpill"
            height: 40
            width: rowR.implicitWidth + 28
            radius: 14
            color: hit.containsMouse ? rc.theme.panel : rc.theme.bar
            border.width: 1
            border.color: hit.containsMouse ? "#E5484D" : rc.theme.line
            Row {
                id: rowR
                anchors.centerIn: parent
                spacing: 10
                Rectangle {        // the red dot, pulsing once every 1.6 s (steady with less motion)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10; height: 10; radius: 5; color: "#E5484D"
                    opacity: rc.theme && rc.theme.still ? 1 : 0.55 + 0.45 * (0.5 + 0.5 * Math.cos((rc.nowT - rc.t0) / 1600 * 2 * Math.PI))
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        const s = Math.max(0, Math.floor((rc.nowT - rc.t0) / 1000));
                        return "Recording " + Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
                    }
                    font.family: rc.theme.sans
                    font.pixelSize: 14
                    color: rc.theme.text
                }
                Rectangle {        // the stop square
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22; height: 22; radius: 6
                    color: hit.containsMouse ? "#E5484D" : Qt.rgba(1, 1, 1, 0.08)
                    Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 1.5; color: hit.containsMouse ? "#FFFFFF" : rc.theme.text }
                }
            }
            MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rc.stop() }
        }
    }
}
