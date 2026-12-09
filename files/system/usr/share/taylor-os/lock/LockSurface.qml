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
    // Hyprland's invisible stand-in screen ("FALLBACK", while her monitor sleeps) gets only the dark: a scene made for it
    // and dropped when her monitor came back jammed Qt's JavaScript memory clean-up for good, and the lock crawled from
    // then on (2026-11-30, found on the test PC: 2,000 small objects took 0.66 s instead of 1 ms).
    readonly property bool real: !!screen && !!screen.name && screen.name !== "FALLBACK" && screen.width > 0 && screen.height > 0
    // Her monitor's own scene outlives this surface (2026-12-08, her report: the lock "at 5 frames per second"): when her
    // monitor sleeps deeply it leaves the PC, Hyprland drops this surface, and the scene that was in it used to go with it.
    // The new surface on waking made a new scene, and that drop jammed Qt's JavaScript clean-up the same way FALLBACK
    // did (5a13e35): the lock crawled, "Welcome back" took over 7 s. Now shell.qml keeps one scene per monitor (by name)
    // for the whole lock, and a surface only shows it: on waking, the same scene comes back, as it was.
    // TAYLOR_LOCK_OLDWAY=1 (tests only) makes a scene per surface again, to show the difference on the test PC.
    property var keep: null                 // shell.qml's sceneFor(name)
    property var park: null                 // shell.qml's keeper item (where a scene waits while its monitor sleeps)
    readonly property bool oldWay: Quickshell.env("TAYLOR_LOCK_OLDWAY") === "1"
    property var held: null
    readonly property var scene: oldWay ? sceneLoader.item : held
    function attach() {
        if (oldWay || held || !real || !keep) return;
        held = keep(screen.name);
        held.parent = surf.contentItem;
        held.width = Qt.binding(() => surf.width);
        held.height = Qt.binding(() => surf.height);
        held.shown = true;
        held.takeKeys();
        console.info("taylor-lock: " + screen.name + " shows its scene");
        surf.sceneReady();
    }
    onRealChanged: attach()
    onKeepChanged: attach()
    Component.onCompleted: attach()
    Component.onDestruction: {
        if (!held) return;
        const h = held;
        held = null;
        h.shown = false;
        h.width = h.width; h.height = h.height;      // keep its size (no restart when it comes back)
        h.parent = park;
        console.info("taylor-lock: a screen left; its scene waits");
    }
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
        active: surf.real && surf.oldWay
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
