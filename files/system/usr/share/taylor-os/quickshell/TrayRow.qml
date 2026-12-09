// The tray's icons (wifi or cable, Bluetooth, sound, TAYLOR's dot, the time and date), shared by the floating tray
// (Tray.qml) and the Windows-style taskbar (Taskbar.qml). Moved here from Tray.qml 2026-12-08 unchanged, except that every
// icon now takes clicks over a 34 px square around it (they were 18 px: her report "clicks don't land", 2026-12-08), and
// the network and Bluetooth looks stop while this row is not shown (active: false).
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import Quickshell.Io
import QtQuick

Row {
    id: tr
    property QtObject theme
    property bool wants: false
    property bool active: true
    signal taylorClicked()
    spacing: 14

    // How she is connected (2026-11-23: the icon was always Wi-Fi, but her PC is on a cable): a cable wins over Wi-Fi,
    // Wi-Fi shows its signal in four steps, nothing connected shows offline. NetworkManager is asked every 5 seconds.
    property string netIcon: "network-wired-activated"
    // Bluetooth: is there a controller, and is it on (asked every 10 seconds)
    property bool btHere: false
    property bool btOn: false
    Process {
        id: btRead
        command: ["sh", "-c", "timeout 5 bluetoothctl show 2>/dev/null | grep -E '^Controller|Powered:'"]
        stdout: StdioCollector { onStreamFinished: { const t = this.text; tr.btHere = /Controller/.test(t); tr.btOn = /Powered: yes/.test(t); } }
    }
    // every 10 s on a PC with Bluetooth; once a minute where there is none (the check costs nothing to skip)
    Timer { interval: tr.btHere ? 10000 : 60000; repeat: true; running: tr.active; triggeredOnStart: true; onTriggered: btRead.running = true }
    Process {
        id: netRead
        command: ["sh", "-c", "nmcli -t -f TYPE,STATE device 2>/dev/null; echo ---; nmcli -t -f IN-USE,SIGNAL device wifi list --rescan no 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.split("---"), devs = parts[0].split("\n");
                let wired = false, wifi = false, sig = -1;
                for (const l of devs) {
                    if (/^ethernet:connected$/.test(l.trim())) wired = true;
                    if (/^wifi:connected$/.test(l.trim())) wifi = true;
                }
                for (const l of (parts[1] || "").split("\n")) { const m = l.trim().match(/^\*:(\d+)$/); if (m) sig = parseInt(m[1]); }
                tr.netIcon = wired ? "network-wired-activated"
                    : wifi ? (sig >= 75 ? "network-wireless-signal-excellent" : sig >= 50 ? "network-wireless-signal-good"
                              : sig >= 25 ? "network-wireless-signal-ok" : "network-wireless-signal-weak")
                    : "network-offline";
            }
        }
    }
    Timer { interval: 5000; repeat: true; running: tr.active; triggeredOnStart: true; onTriggered: netRead.running = true }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
    readonly property bool soundOff: Pipewire.defaultAudioSink !== null && Pipewire.defaultAudioSink.audio !== null && Pipewire.defaultAudioSink.audio.muted

        Image {
            anchors.verticalCenter: parent.verticalCenter
            width: 18; height: 18; sourceSize: Qt.size(36, 36)
            source: Quickshell.iconPath(tr.netIcon, "network-wired")   // her icon set; follows how she is connected (netRead)
            MouseArea { anchors.fill: parent; anchors.margins: -7; cursorShape: Qt.PointingHandCursor; onClicked: { console.info("taylor-tray: network settings"); Quickshell.execDetached(["systemsettings", "kcm_networkmanagement"]); } }
        }
        // Bluetooth (2026-11-30, the walkthrough "what would Windows or a Mac have here"): one click to pair and connect,
        // as on both; it opens the Bluetooth settings (KDE's, already in the image). Only when the PC has Bluetooth.
        Image {
            id: btIcon
            visible: tr.btHere
            anchors.verticalCenter: parent.verticalCenter
            width: 18; height: 18; sourceSize: Qt.size(36, 36)
            source: Quickshell.iconPath(tr.btOn ? "bluetooth-active" : "bluetooth-disabled", "bluetooth")
            MouseArea { anchors.fill: parent; anchors.margins: -7; cursorShape: Qt.PointingHandCursor
                onClicked: { console.info("taylor-tray: Bluetooth settings"); Quickshell.execDetached(["systemsettings", "kcm_bluetooth"]); } }
        }
        Image {
            anchors.verticalCenter: parent.verticalCenter
            width: 18; height: 18; sourceSize: Qt.size(36, 36)
            source: Quickshell.iconPath(tr.soundOff ? "audio-volume-muted" : "audio-volume-high", "audio-card")   // her icon set
            MouseArea {
                anchors.fill: parent
                anchors.margins: -7
                cursorShape: Qt.PointingHandCursor
                onClicked: { const s = Pipewire.defaultAudioSink; if (s && s.audio) s.audio.muted = !s.audio.muted }
                // a scroll over it turns the sound up and down, 5% a notch, as on Windows (the walkthrough 2026-11-30)
                onWheel: (w) => {
                    const s = Pipewire.defaultAudioSink;
                    if (!s || !s.audio) return;
                    const v = Math.max(0, Math.min(1, s.audio.volume + (w.angleDelta.y > 0 ? 0.05 : w.angleDelta.y < 0 ? -0.05 : 0)));
                    s.audio.volume = Math.round(v * 20) / 20;
                    if (s.audio.muted && w.angleDelta.y > 0) s.audio.muted = false;
                }
            }
        }
        // TAYLOR's dot (her preview's trayT): a ring with a green centre; it blinks while she wants Jessica
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 18; height: 18
            Rectangle { anchors.centerIn: parent; width: 13; height: 13; radius: 6.5; color: "transparent"; border.width: 1.5; border.color: tr.theme.accent }
            Rectangle {
                id: herDot
                anchors.centerIn: parent; width: 4.4; height: 4.4; radius: 2.2; color: tr.theme.accent
                SequentialAnimation on opacity {
                    id: blink
                    running: tr.wants && !tr.theme.still; loops: Animation.Infinite
                    NumberAnimation { from: 1; to: 0.15; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.15; to: 1; duration: 700; easing.type: Easing.InOutSine }
                }
                Connections { target: blink; function onRunningChanged() { if (!blink.running) herDot.opacity = 1; } }
            }
            MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: { console.info("taylor-tray: her dot was clicked"); tr.taylorClicked(); } }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Text {
                anchors.right: parent.right
                text: Qt.formatDateTime(clock.date, "h:mm AP")
                font.family: tr.theme.sans
                font.weight: Font.DemiBold
                font.pixelSize: 13
                color: tr.theme.text
            }
            Text {
                anchors.right: parent.right
                text: Qt.formatDateTime(clock.date, "M/d/yyyy")
                font.family: tr.theme.sans
                font.pixelSize: 11
                color: tr.theme.muted
            }
        }
}
