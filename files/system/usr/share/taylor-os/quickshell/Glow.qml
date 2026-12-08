// TAYLOR's look flourish (her ask 2026-12-08: "like when Gemini comes up around the Pixel... a cute green flourish",
// with her video of it). Windows key + O makes TAYLOR look at the window she is in and learn from it (TAYLOR's
// screen_look.py); this is what she SEES while that happens:
//   1. start(): her screen squeezes in a little to a rounded card on black and springs back, while a green light wraps
//      the edges from the bottom middle up both sides (about 0.9 s);
//   2. thinking: the light stays as a soft glow, breathing, its greens drifting round the edge;
//   3. done(): sparkles run out along the bottom edge and the glow fades (TAYLOR's "Got it: ..." note shows then);
//      refused(): the light turns grey and fades quickly (she did not look; her note says why).
// TAYLOR's server calls these (quickshell ipc call glow ...) only AFTER it has taken its picture, so the glow is never in
// the picture. The squeeze is a picture of her screen taken just then (start's path), shown scaled; once it springs
// back to full size the picture is dropped, so from then on she sees her live screen under the glow.
// It never takes the keyboard and lets every click through. Motion follows the clock (Timer + Date.now()), not Qt's
// animations (they stall under her desktop's threaded render loop, 2026-11-29). Theme.still (reduced motion, or a game
// is on): no squeeze and no wrap, the glow only fades in and out. A look that never finishes fades out after 30 s.
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

PanelWindow {
    id: win
    property QtObject theme
    readonly property bool still: !!(theme && theme.still)

    property string phase: ""        // "" (hidden) | "in" | "think" | "done" | "no"
    property real t0: 0              // when the flourish began
    property real tEnd: 0            // when done/refused began
    property string pic: ""          // the frozen screen for the squeeze ("" = none)
    property bool picReady: false
    property bool quick: false       // refused before it began: the whole edge lights at once, no wrap

    // what the shader draws (glow.frag)
    property real inset: 0
    property real radius: 0
    property real shot: 0
    property real sweep: 0
    property real glow: 0
    property real spark: 0
    property real grey: 0

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "taylor-glow"
    mask: Region {}
    visible: phase !== ""

    function screenNamed(name) {
        const all = Quickshell.screens;
        for (let i = 0; i < all.length; i++) if (all[i].name === name) return all[i];
        return null;
    }
    function begin(path, name) {
        const sc = name ? screenNamed(name) : null;
        if (sc) win.screen = sc;
        win.grey = 0; win.spark = 0; win.sweep = 0; win.glow = 0;
        win.inset = 0; win.radius = 0;
        win.pic = (!win.still && path) ? "file://" + path : "";
        win.picReady = false;
        win.quick = false;
        win.shot = 0;
        win.tEnd = 0;
        win.t0 = Date.now();
        win.phase = "in";
        console.info("taylor-glow: start" + (win.pic ? " (squeeze)" : ""));
    }
    function finish(how) {
        if (win.phase === "") {
            if (how !== "no") return;
            begin("", "");                      // refused before it began (a password window): only the grey light
            win.quick = true;
        }
        win.phase = how;
        win.tEnd = Date.now();
        console.info("taylor-glow: " + how);
    }
    function hide() { win.phase = ""; win.pic = ""; win.shot = 0; }

    // ease helpers
    function out3(v) { return 1 - Math.pow(1 - v, 3); }
    function inout(v) { return v < 0.5 ? 4 * v * v * v : 1 - Math.pow(-2 * v + 2, 3) / 2; }
    function clamp01(v) { return Math.max(0, Math.min(1, v)); }

    Timer {
        interval: 4
        repeat: true
        running: win.phase !== ""
        onTriggered: {
            const now = Date.now();
            if (win.pic && !win.picReady) {           // wait for the picture (a few ms); past 0.15 s go without the squeeze
                if (now - win.t0 < 150) return;
                win.pic = ""; win.t0 = now;
            }
            const t = (now - win.t0) / 1000;
            const sf = Math.max(0.5, win.height / 1440);
            // the squeeze: in over 0.22 s, then a spring back to full size by about 0.7 s
            if (win.pic && win.picReady && t < 0.75) {
                let k;
                if (t < 0.22) k = win.out3(t / 0.22);
                else { const u = (t - 0.22) / 0.48; k = Math.exp(-6 * u) * Math.cos(u * 9.5); }   // 1 -> a hair past 0 -> 0
                win.shot = 1;
                win.inset = Math.max(0, 30 * sf * k);
                win.radius = Math.max(0, 34 * sf * Math.min(1, Math.abs(k) * 3));
            } else {
                win.shot = 0; win.inset = 0; win.radius = 0;
                if (win.pic && t >= 0.75) win.pic = "";
            }
            const breath = 0.62 + 0.12 * Math.sin(t * 2 * Math.PI / 1.8);
            if (win.still || win.quick) {
                win.sweep = 1;
                win.glow = Math.min(breath, win.clamp01(t / 0.4) * breath);
            } else {
                win.sweep = win.inout(win.clamp01((t - 0.12) / 0.75));
                // bright while it wraps, then settles into the breathing glow
                win.glow = t < 0.9 ? win.clamp01(t / 0.25) : breath + (1 - breath) * Math.max(0, 1 - (t - 0.9) / 0.5);
            }
            if (win.phase === "in" && t > 0.9) win.phase = "think";
            if (win.phase === "think" && t > 30) win.finish("no");
            if (win.phase === "done" || win.phase === "no") {
                const e = (now - win.tEnd) / 1000;
                if (win.phase === "done") {
                    win.spark = win.still ? 0 : win.clamp01(e / 1.1);
                    win.glow *= 1 - win.clamp01((e - 0.25) / 0.85);
                    if (e > 1.15) win.hide();
                } else {
                    win.grey = win.clamp01(e / 0.18);
                    win.glow *= 1 - win.clamp01((e - 0.25) / 0.45);
                    if (e > 0.72) win.hide();
                }
            }
        }
    }

    Image {
        id: frozen
        anchors.fill: parent
        visible: false
        source: win.pic
        asynchronous: true
        cache: false
        onStatusChanged: if (status === Image.Ready && win.pic) { win.picReady = true; win.t0 = Date.now(); }
    }

    ShaderEffect {
        anchors.fill: parent
        property size size: Qt.size(width, height)
        property real t: 0
        property real inset: win.inset
        property real radius: win.radius
        property real shot: win.shot
        property real sweep: win.sweep
        property real glow: win.glow
        property real spark: win.spark
        property real grey: win.grey
        property real s: Math.max(0.5, height / 1440)
        property variant src: frozen
        fragmentShader: "shaders/glow.frag.qsb"
        Timer {
            interval: 4; repeat: true; running: win.phase !== ""
            onTriggered: parent.t = (Date.now() - win.t0) / 1000
        }
    }

    IpcHandler {
        target: "glow"
        function start(path: string, screen: string): string { win.begin(path, screen); return "ok"; }
        function done(): string { win.finish("done"); return "ok"; }
        function refused(): string { win.finish("no"); return "ok"; }
        function state(): string { return win.phase || "none"; }
    }
}
