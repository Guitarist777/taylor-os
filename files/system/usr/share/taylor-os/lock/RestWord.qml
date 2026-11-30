// Her lock screen at rest (her pick 2026-11-30, from her own two pictures): once the lock has been left alone for a
// while, it settles on the "TaylorOS" word of her opening, held: the ring of sparks drifts on, the letters sway, and a
// soft glow walks through the word. It is drawn by the graphics card (the login's own shaders and gpu_draw.js) and only
// 30 times a second, so a lock screen left up all night costs a small part of what the full 240 a second login scene
// did. She saw the same motion at 240, 60 and 30 side by side and picked 30.
//
// Its own copy of her scene engine (this file imports it itself), so the lock's login scene underneath is untouched.
import QtQuick
import "file:///usr/share/taylor-os/greeter/scene_engine.js" as Eng
import "file:///usr/share/taylor-os/greeter/gpu_draw.js" as Gpu

Item {
    id: rw
    property bool running: false          // drawing (LockScene turns it on as the rest fades in, off once it is gone)
    property bool warm: false             // get the word ready (LockScene, a few seconds before the rest)
    property string font: ""
    readonly property real hold: 13.6     // the opening's second the word is held at (her pictures; before the ripple)
    readonly property int fps: 30
    property bool ready: false
    property real sec: 0                   // seconds into the rest, for the glow
    property double lastMs: 0

    readonly property int dataCols: 384
    readonly property int dataRows: 96
    property var rec: null

    // The held word, made once for this screen. Running her opening up to it (13.6 s in 1/60 s steps) took about two
    // seconds of work on the test PC, so instead every spark is put straight where the opening leaves it (the letters
    // on their places, the ring sparks on their orbit), then one second of her own physics lets them settle into the
    // same motion (about 60 steps, a few hundredths of a second).
    property double prepMs: 0
    function prepStep() {
        if (ready || width <= 200 || height <= 200) return;
        const t0 = Date.now();
        Eng.setSize(width, height);
        if (font) Eng.setFont(font);
        Eng.setMotion(false, true);
        Eng.spawn();
        Eng.t = hold;
        const P = Eng.P, W = width, H = height, T = Eng.T;
        for (let i = 0; i < P.length; i++) {
            const p = P[i];
            if (p.t) { p.x = p.tx; p.y = p.ty; }
            else { const a = p.ang + T * p.sp; p.x = W / 2 + Math.cos(a) * (W * 0.4 + p.rr); p.y = H / 2 + Math.sin(a) * (H * 0.37 + p.rr * 0.6); }
            p.vx = 0; p.vy = 0; p.age = hold; p.g = 1; p.m = 1; p.z = 0;
        }
        for (let k = 0; k < 60; k++) {
            Eng.T += 1 / 60;
            const TT = Eng.T;
            for (let i = 0; i < P.length; i++) Eng.step(P[i], 1 / 60, TT, hold);
        }
        prepMs = Date.now() - t0;
        ready = true;
        console.info("taylor-lock: rest word ready (" + Math.round(prepMs) + " ms, " + P.length + " sparks)");
    }
    onWarmChanged: if (warm) prepStep()
    onRunningChanged: if (running) { prepStep(); lastMs = Date.now(); dataC.requestPaint(); }
    onReadyChanged: if (ready && running) { lastMs = Date.now(); dataC.requestPaint(); }

    Rectangle { anchors.fill: parent; color: "#0B0D0C" }
    ShaderEffect {
        id: wavesFx
        anchors.fill: parent
        property real al: 0
        property real vt: 0
        property real sc: 1
        property size size: Qt.size(width, height)
        visible: al > 0
        fragmentShader: "file:///usr/share/taylor-os/greeter/shaders/waves.frag.qsb"
    }
    ShaderEffect {
        id: shapes
        anchors.fill: parent
        property var prims: dataC
        property real first: 0
        property real count: 0
        property real cols: rw.dataCols
        property real cells: 4 * rw.dataCols * rw.dataRows / 6 - 1
        visible: count > 0
        mesh: GridMesh { resolution: Qt.size(4 * rw.dataCols * rw.dataRows / 6 - 1, 1) }
        vertexShader: "file:///usr/share/taylor-os/greeter/shaders/prims.vert.qsb"
        fragmentShader: "file:///usr/share/taylor-os/greeter/shaders/prims.frag.qsb"
    }

    // the shapes of each frame as texels (gpu_draw.js), off the screen: only the shader reads it
    Canvas {
        id: dataC
        x: -rw.dataCols - 16; y: 0
        width: rw.dataCols; height: rw.dataRows
        canvasSize: Qt.size(rw.dataCols, rw.dataRows)
        renderStrategy: Canvas.Cooperative
        onPaint: {
            if (!rw.ready) return;
            const ctx = getContext("2d");
            if (!rw.rec) {
                const r = Gpu.make(rw.dataCols, rw.dataRows), dot = r.dot;
                // the glow: a soft band walking left to right through the word every 7 s, a little up and down
                r.dot = function (x, y, rad, al, cc) {
                    const W = rw.width, H = rw.height, s = rw.sec;
                    if (Math.abs(y - H / 2) < 0.16 * H) {
                        const gx = -0.1 * W + ((s / 7) % 1) * 1.2 * W, gy = H / 2 + Math.sin(s * 0.9) * 0.05 * H, sg = 0.07 * W;
                        const b = Math.exp(-((x - gx) * (x - gx) + (y - gy) * (y - gy) * 2) / (2 * sg * sg));
                        if (b > 0.01) { al = Math.min(1, al + 0.45 * b); rad = rad * (1 + 0.35 * b); }
                    }
                    dot(x, y, rad, al, cc);
                };
                rw.rec = r;
            }
            const r = rw.rec;
            r.begin(ctx);
            Eng.drawOpening(r, rw.hold);
            r.end();
            shapes.first = 0; shapes.count = r.n;
            wavesFx.al = r.wavesAl; wavesFx.vt = r.wavesT; wavesFx.sc = r.wavesS;
        }
    }

    // 30 a second: the sparks move on by the real time since the last frame, the word stays held
    Timer {
        interval: Math.round(1000 / rw.fps)
        repeat: true
        running: rw.running && rw.ready
        onTriggered: {
            const now = Date.now(), dt = Math.min(0.1, Math.max(0, (now - rw.lastMs) / 1000));
            rw.lastMs = now;
            rw.sec += dt;
            // in steps of at most 1/60 s, as her opening runs, so the springs stay as calm as at 240
            const n = Math.max(1, Math.ceil(dt * 60 - 1e-6)), h = dt / n, P = Eng.P;
            for (let k = 0; k < n; k++) {
                Eng.T += h;
                const T = Eng.T;
                for (let i = 0; i < P.length; i++) Eng.step(P[i], h, T, rw.hold);
            }
            dataC.requestPaint();
        }
    }
}
