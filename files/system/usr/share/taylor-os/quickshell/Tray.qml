// The tray, bottom right (mockup: dark pill, wifi and sound icons, time over date).
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import Quickshell.Io
import QtQuick

PanelWindow {
    id: win
    property QtObject theme
    property real arrive: 1           // her arrival after signing in (shell.qml): 0 hidden, 1 in place
    property int waiting: 0           // her notifications waiting (her design tour, part 5): the green count
    property bool wants: false        // TAYLOR wants her (TaylorPanel.qml): her dot here blinks
    signal countClicked()
    signal taylorClicked()            // her dot by the clock opens her (her brief, 2026-11-25)

    anchors { bottom: true; right: true }
    margins { bottom: 14; right: 14 }
    implicitWidth: pill.width + (waiting > 0 ? count.width + 10 : 0)
    implicitHeight: 52
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "taylor-tray"
    property bool off: false          // the Windows-style taskbar is on (Prefs.taskbarStyle): its own tray shows instead
    visible: Covers.trayMapped && !off     // her windows (Covers.qml): away from a covering window, back at the bottom edge


    // The green count, left of the tray: how many notifications are waiting. A click shows or hides her list.
    Rectangle {
        id: count
        visible: win.waiting > 0
        opacity: win.arrive * Covers.trayShown
        anchors { right: pill.left; rightMargin: 10; verticalCenter: pill.verticalCenter }
        width: Math.max(32, num.implicitWidth + 16); height: 32; radius: 16
        color: win.theme.accent
        Text {
            id: num
            anchors.centerIn: parent
            text: String(win.waiting)
            font.family: win.theme.sans
            font.weight: Font.DemiBold
            font.pixelSize: 15
            color: win.theme.accentInk
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: { console.info("taylor-notes: the count was clicked"); win.countClicked(); }
        }
    }

    Rectangle {
        id: pill
        anchors.right: parent.right
        height: 52
        opacity: win.arrive * Covers.trayShown
        width: content.width + 32
        radius: 14
        color: win.theme.bar
        border.color: win.theme.line
        border.width: 1

        TrayRow {
            id: content
            anchors.centerIn: parent
            theme: win.theme
            wants: win.wants
            active: win.visible
            onTaylorClicked: win.taylorClicked()
        }
    }
}
