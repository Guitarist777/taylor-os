// One button on her Windows-style taskbar (Taskbar.qml): a rounded square that lights up under the pointer, darker
// while pressed, a soft fill for the app she is in. The whole square takes the click (44 x 40 px at her screen size).
// tap(x) on a left click, menu(x) on a right click; x is the button's middle on the screen (for the menu and the name).
import QtQuick

Item {
    id: b
    property var tbar
    property string tipText: ""
    property bool current: false
    signal tap(real x)
    signal menu(real x)
    width: tbar.bw
    height: tbar.bh
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    function midX() { return b.mapToItem(null, b.width / 2, 0).x; }

    Rectangle {
        anchors.fill: parent
        radius: 6 * b.tbar.s
        readonly property color t: b.tbar.theme.text
        color: ma.pressed ? Qt.rgba(t.r, t.g, t.b, 0.05)
             : ma.containsMouse ? Qt.rgba(t.r, t.g, t.b, 0.10)
             : b.current ? Qt.rgba(t.r, t.g, t.b, 0.06) : "transparent"
        border.width: b.current || ma.containsMouse ? 1 : 0
        border.color: Qt.rgba(t.r, t.g, t.b, 0.08)
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (m) => { b.tbar.hover("", 0); if (m.button === Qt.RightButton) b.menu(b.midX()); else b.tap(b.midX()); }
        onContainsMouseChanged: b.tbar.hover(containsMouse ? b.tipText : "", b.midX())
    }
}
