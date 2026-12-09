// The dock's strip at the top of her main screen (84 px: the dock's 10 px margin, its 56 px pill, and the workspace
// dots under it), kept here rather than by
// the dock itself so the dock can step away from a snapped or full-screen window (Covers.qml) without the strip
// changing: a maximised Settings or Files window stays under the dock, new windows open below it. Snaps and full screen
// ignore the strip (her brief: edge to edge). Invisible, takes no clicks.
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    anchors { top: true; left: true; right: true }
    implicitHeight: 1
    color: "transparent"
    // let go while an app her square maximised is in front (Covers.wholeMax), so it fills the whole screen
    exclusiveZone: Covers.wholeMax || Prefs.taskbarStyle === "taskbar" ? 0 : 84   // no dock strip with the taskbar (it keeps its own, at the bottom)
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "taylor-reserve"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
}
