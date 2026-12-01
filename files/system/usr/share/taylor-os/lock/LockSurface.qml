// Her lock screen on one screen, while the session is locked (Quickshell's WlSessionLock gives one per screen).
import Quickshell
import Quickshell.Wayland
import QtQuick

WlSessionLockSurface {
    id: surf
    property string mode: "now"
    property string who: ""
    property real fade: 0
    property bool primary: false
    readonly property var scene: sceneLoader.item
    // Hyprland's invisible stand-in screen ("FALLBACK", while her monitor sleeps) gets only the dark: a scene made for it
    // and dropped when her monitor came back jammed Qt's JavaScript memory clean-up for good, and the lock crawled from
    // then on (2026-11-30, found on the test PC: 2,000 small objects took 0.66 s instead of 1 ms).
    readonly property bool real: !!screen && !!screen.name && screen.name !== "FALLBACK" && screen.width > 0 && screen.height > 0
    signal sceneReady()
    signal keyTyped(string text)
    signal keyErase()
    signal keyEnter()
    signal keyEscape()
    signal keyNote(string s)
    signal moved()
    color: "#0B0D0C"

    Loader {
        id: sceneLoader
        anchors.fill: parent
        active: surf.real
        focus: true          // a Loader is a focus scope: without this her keys never reach the scene (VM run 46582520294)
        onLoaded: surf.sceneReady()
        sourceComponent: Component {
            LockScene {
                primary: surf.primary
                mode: surf.mode
                who: surf.who
                fade: surf.fade
                onKeyTyped: (t) => surf.keyTyped(t)
                onKeyErase: surf.keyErase()
                onKeyEnter: surf.keyEnter()
                onKeyEscape: surf.keyEscape()
                onKeyNote: (s) => surf.keyNote(s)
                onMoved: surf.moved()
            }
        }
    }
}
