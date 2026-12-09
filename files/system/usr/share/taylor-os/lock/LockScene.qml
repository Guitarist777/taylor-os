// One screen of her lock screen. The drawing is her login screen's own scene engine, loaded from where the login
// screen keeps it (/usr/share/taylor-os/greeter/scene_engine.js): each screen gets its own copy of it, and this file
// only sets where in her scene it starts, runs its clock, and passes on what shell.qml tells it.
//   now:   straight to her login picture (sky, clock, date, dial, name, "Type your password"), out of the dark in 0.5 s.
//   burst: the end of her timeout (her design tour part 9): TAYLOR, swollen in the middle, bursts into specks that
//          fly out, slow, sway and drift upward for 4.5 s (at night some stay as stars) with a barely visible pop
//          ring; meanwhile the sky brightens out of the dark, the big clock and date fade in, the dial draws itself at
//          its usual spot in 1.75 s, then her name and the hint.
// Screens other than her main one show the sky only.
import Quickshell
import QtQuick
import "file:///usr/share/taylor-os/greeter/scene_engine.js" as Eng
import "file:///usr/share/taylor-os/greeter/dial_draw.js" as Dial
import "file:///usr/share/taylor-os/greeter/gpu_draw.js" as Gpu

Item {
    id: sc
    property bool primary: true
    property string mode: "now"
    property string who: ""
    property real fade: 0
    signal keyTyped(string text)
    signal keyErase()
    signal keyEnter()
    signal keyEscape()
    signal keyNote(string s)     // Caps Lock / Num Lock, for the hint on the main screen's dial
    signal moved()               // the pointer moved on this screen (shell.qml wakes every screen)
    property bool shown: true    // false while its monitor sleeps (LockSurface.qml keeps the scene; nothing draws)
    function takeKeys() { keysIn.forceActiveFocus(); }
    // frames drawn in the last whole second (the test PC reads it: "taylor-lock: probe")
    property int fps: 0
    property int fpsN: 0
    property double fpsAt: 0

    // Her rest (2026-11-30, RestWord.qml): left alone this long, the lock fades to her held word at 30 a second and
    // the full scene underneath stops drawing; any key or pointer movement brings the scene back at full speed.
    readonly property real restAfterS: {
        const v = parseFloat(Quickshell.env("TAYLOR_LOCK_REST_S") || "");
        return isNaN(v) ? 120 : v;
    }
    property double inputMs: Date.now()
    property double restAt: -1        // when the rest began to fade in (-1: not resting)
    property double wakeAt: -1        // when it began to fade out again
    property real wakeFrom: 0
    property real restU: 0            // how much of the screen the rest covers, 0..1
    readonly property bool restFull: restU >= 1 && wakeAt < 0
    function poke() {
        inputMs = Date.now();
        if (restAt >= 0 && wakeAt < 0) { wakeAt = Date.now(); wakeFrom = restU; console.info("taylor-lock: awake from the rest"); }
    }
    function restTick() {
        if (restAt < 0) return;
        if (wakeAt < 0) { restU = sm((Date.now() - restAt) / 1500); return; }
        restU = wakeFrom * (1 - sm((Date.now() - wakeAt) / 400));
        if (restU <= 0.001) { restU = 0; restAt = -1; wakeAt = -1; }
    }
    Timer {
        interval: 1000
        repeat: true
        running: sc.started && sc.restAfterS > 0 && sc.restAt < 0
        onTriggered: {
            const idle = Date.now() - sc.inputMs;
            if (idle > Math.max(0, sc.restAfterS - 6) * 1000) rest.warm = true;    // ready by the time it is needed
            if (idle < sc.restAfterS * 1000 || sc.fade > 0 || !rest.ready) return;
            if (sc.mode === "burst" && sc.primary && sc.bt < 6) return;            // her timeout's burst plays out first
            if (Eng.mode !== "idle") return;                                      // a password being checked, a shake
            sc.restAt = Date.now();
            console.info("taylor-lock: resting (left alone " + sc.restAfterS + " s)");
        }
    }

    property bool started: false
    property double startedMs: 0
    property real bt: -0.15        // seconds into the burst (before 0: her swollen dial waits a moment)
    property var specks: []

    function cl(v) { return Math.max(0, Math.min(1, v)); }
    function sm(v) { v = cl(v); return v * v * (3 - 2 * v); }

    // her login picture's sky only: the moment the sky is in and the clock not yet (the opening's waves left out)
    readonly property real skyOnly: 3.69

    function begin() {
        if (width <= 200 || height <= 200) return;
        if (started && Date.now() - startedMs > 1500) { Eng.setSize(width, height); return; }
        started = true;
        startedMs = Date.now();
        Eng.setSize(width, height);
        if (manrope.status === FontLoader.Ready) Eng.setFont(manrope.name);
        Eng.setName(who);
        Eng.spawn();
        if (mode === "burst" || !primary) {
            // Her sky as the hand-off leaves it, every spark already in place: the stars where they rest, the rest
            // gone. Then the scene clock is set back so the sky brightens, the clock, date and dial come in.
            Eng.beginHandoff(0);
            for (let i = 0; i < Eng.P.length; i++) Eng.P[i].dl = -9;
            Eng.waves = function () {};
            Eng.tb = primary ? 1.6 : skyOnly;
            if (primary) makeSpecks();
        } else {
            Eng.skipToLogin();
        }
        console.info("taylor-lock: scene " + width + "x" + height + (primary ? " (main screen)" : " (sky)") + ", drawn by the graphics card");
        dataC.requestPaint();
    }
    onWidthChanged: begin()
    onHeightChanged: begin()
    onWhoChanged: Eng.setName(who)
    Component.onCompleted: begin()

    // a key during the burst: straight to the lock screen (no dark cover; the burst itself carries on above)
    function ready() { if (mode === "burst" && Eng.tb < 6.8) Eng.tb = 6.8; }
    function letter() { poke(); if (!primary) return; ready(); Eng.addChar(); }
    function erase(left) { poke(); if (primary) Eng.delChar(left); }
    function clearAll() { poke(); if (primary) Eng.clearAll(); }
    function emptyEnter() { poke(); if (!primary) return; ready(); Eng.emptyEnter(); }
    function waiting() { poke(); if (primary) Eng.waiting(); }
    function accepted() { poke(); if (primary) Eng.accepted(); }
    function rejected() { poke(); if (primary) Eng.rejected(); }
    function note(s) { poke(); if (primary) Eng.keyNote(s); }
    function welcomeFor() { return Eng.welcomeFor(); }

    FontLoader {
        id: manrope
        source: "file:///usr/share/fonts/taylor/Manrope-Variable.ttf"
        onStatusChanged: if (status === FontLoader.Ready) { Eng.setFont(name); sc.fontName = name; }
    }
    property string fontName: "Manrope"

    // Her burst (design tour part 9, her numbers): 300 specks from the ring, the inner ring, the ticks and the arcs.
    readonly property var cols: ['#4FB386', '#7FD0A8', '#3A9A70', '#A8E3C6', '#2E7F5C', '#E4EEE8']
    function centre() { const k = height / 380; return { x: width / 2, y: 172 * k, k: k }; }
    function makeSpecks() {
        const c = centre(), k = c.k, R = 58 * k, kk = R / 30, s = [];
        for (let i = 0; i < 300; i++) {
            const q = Math.random(), a = Math.random() * 6.2832, f = Math.random();
            const r = q < 0.38 ? R : (q < 0.52 ? R * 0.62 : (q < 0.72 ? R + (6 + Math.random() * 6) * kk : R + 18 * kk));
            s.push({ x: c.x + Math.cos(a) * r, y: c.y + Math.sin(a) * r, dir: a + (Math.random() - 0.5) * 0.9, v: (110 + f * f * 430) * k,
                     kd: 1.15 + Math.random() * 0.5, up: (5 + Math.random() * 15) * k, f: 0.7 + Math.random() * 1.3, ph: Math.random() * 6.28,
                     amp: (4 + Math.random() * 10) * k, life: 0.55 + Math.random() * 0.45, s: (1 + Math.random() * 1.5) * k,
                     c: cols[Math.floor(Math.random() * cols.length)], tw: Math.random() * 6.28 });
        }
        specks = s;
    }
    readonly property bool day: { const h = new Date().getHours(); return h >= 6 && h < 18; }

    function drawBurst(x, T) {
        const c = centre(), k = c.k, u = bt, D = 4.5;
        if (u < 0) {
            // her dial, swollen, in the middle (where Away.qml left it), "STILL THERE?" under it
            // (drawn by the graphics card there is no canvas scale: the same dial at 1.08 times the radius)
            const R = 58 * k, puff = 1.08;
            Dial.draw(x, c.x, c.y, R * puff, 0.75, 1, 1, 0, Dial.arcAngle(), T);
            return;
        }
        if (u < 0.4) {
            x.strokeStyle = '#A8E3C6'; x.globalAlpha = 0.14 * (1 - sm(u / 0.4)); x.lineWidth = k;
            x.beginPath(); x.arc(c.x, c.y, 58 * k * 1.08 + u * 90 * k, 0, 6.2832, false); x.stroke();
        }
        const H = height;
        for (let n = 0; n < specks.length; n++) {
            const p = specks[n], life = D * p.life;
            if (u > life && day) continue;
            const dist = p.v * (1 - Math.exp(-p.kd * u)) / p.kd, sw = Math.sin(u * p.f + p.ph) * p.amp * sm(u / 1.4);
            const px = p.x + Math.cos(p.dir) * dist + sw, py = p.y + Math.sin(p.dir) * dist - p.up * Math.pow(Math.min(u, life), 1.15);
            let al = sm(u / 0.06) * (1 - sm((u - life * 0.5) / (life * 0.5)));
            al *= 0.7 + 0.3 * Math.sin(u * 3.2 + p.tw);
            if (!day && py < H * 0.6) al = Math.max(al, 0.4 * sm(u / 1.5) * (0.7 + 0.3 * Math.sin(T * 1.3 + p.tw)));
            if (al <= 0.01) continue;
            x.globalAlpha = cl(al); x.fillStyle = p.c; x.beginPath(); x.arc(px, py, p.s, 0, 6.2832, false); x.fill();
        }
        x.globalAlpha = 1;
    }

    // Drawn by the graphics card, as her login screen is (2026-11-30, her report: "even the lock screen lags so horribly"):
    // it was a 2560 x 1440 canvas painted on the processor every frame, 240 times a second. Now the same engine draws
    // into gpu_draw.js's small data texture and the login's own shaders draw it (sky, waves, the shapes under and over
    // the hills, the hills), with her words as Qt Quick text; the timeout's burst goes into the same shapes.
    readonly property int dataCols: 384
    readonly property int dataRows: 96
    property var rec: null
    Item {
        id: live
        anchors.fill: parent
        visible: sc.restU < 1
        Rectangle { anchors.fill: parent; color: "#0B0D0C" }
        ShaderEffect {
            id: sky
            anchors.fill: parent
            property real kk: 0
            visible: kk > 0
            fragmentShader: "file:///usr/share/taylor-os/greeter/shaders/sky.frag.qsb"
        }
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
        Shapes { id: under }
        ShaderEffect {
            id: hillsFx
            anchors.fill: parent
            property real kk: 0
            property real k: 1
            property size size: Qt.size(width, height)
            visible: kk > 0
            fragmentShader: "file:///usr/share/taylor-os/greeter/shaders/hills.frag.qsb"
        }
        Word { id: w0 }
        Word { id: w1 }
        Shapes { id: over }
        Word { id: w2 }
        Word { id: w3 }
        Rectangle { id: skipDark; anchors.fill: parent; color: "#0B0D0C"; opacity: 0; visible: opacity > 0 }
        Rectangle { anchors.fill: parent; color: "#0F1010"; opacity: sc.fade; visible: opacity > 0 }   // the fade to her desktop
    }
    component Shapes: ShaderEffect {
        anchors.fill: parent
        property var prims: dataC
        property real first: 0
        property real count: 0
        property real cols: sc.dataCols
        property real cells: 4 * sc.dataCols * sc.dataRows / 6 - 1
        visible: count > 0
        mesh: GridMesh { resolution: Qt.size(4 * sc.dataCols * sc.dataRows / 6 - 1, 1) }
        vertexShader: "file:///usr/share/taylor-os/greeter/shaders/prims.vert.qsb"
        fragmentShader: "file:///usr/share/taylor-os/greeter/shaders/prims.frag.qsb"
    }
    // a word on the lock: first the bare sky in its letter shapes, then the word (as on her login)
    component Word: Item {
        id: wd
        property string s: ""
        property real px: 0
        property real py: 0
        property real size: 12
        property color col: "#EDEFEE"
        property real al: 0
        property color skyCol: "#0B0D0C"
        property real skyAl: 0
        anchors.fill: parent
        Text {
            text: wd.s; font.family: sc.fontName; font.pixelSize: Math.max(1, wd.size); color: wd.skyCol; opacity: wd.skyAl
            x: Math.round(wd.px - width / 2); y: Math.round(wd.py + 0.235 * wd.size - baselineOffset)
        }
        Text {
            text: wd.s; font.family: sc.fontName; font.pixelSize: Math.max(1, wd.size); color: wd.col; opacity: wd.al
            x: Math.round(wd.px - width / 2); y: Math.round(wd.py + 0.235 * wd.size - baselineOffset)
        }
    }
    function word(w, l) {
        if (!l) { w.al = 0; w.skyAl = 0; w.s = ""; return; }
        w.s = l.s; w.px = l.x; w.py = l.y; w.size = l.size; w.col = l.col; w.al = l.al; w.skyCol = l.skyCol; w.skyAl = l.skyAl;
    }
    // the shapes of each frame, 6 texels each (gpu_draw.js), off the screen: only the shaders read it
    Canvas {
        id: dataC
        x: -sc.dataCols - 16; y: 0
        width: sc.dataCols; height: sc.dataRows
        canvasSize: Qt.size(sc.dataCols, sc.dataRows)
        renderStrategy: Canvas.Cooperative
        onPaint: {
            if (!sc.started) return;
            const ctx = getContext("2d");
            if (!sc.rec) sc.rec = Gpu.make(sc.dataCols, sc.dataRows);
            const r = sc.rec;
            r.begin(ctx);
            Eng.drawGpu(r);
            if (sc.mode === "burst" && sc.primary && sc.bt < 6) { r.toTop(); sc.drawBurst(r, Date.now() / 1000); }
            r.end();
            under.count = r.split;
            over.first = r.split; over.count = r.n - r.split;
            sky.kk = r.skyK;
            hillsFx.kk = r.hillsK; hillsFx.k = sc.height / 380;
            wavesFx.al = r.wavesAl; wavesFx.vt = r.wavesT; wavesFx.sc = r.wavesS;
            const lo = [], hi = [];
            for (let i = 0; i < r.labels.length; i++) (r.labels[i].top ? hi : lo).push(r.labels[i]);
            sc.word(w0, lo[0]); sc.word(w1, lo[1]); sc.word(w2, hi[0]); sc.word(w3, hi[1]);
            skipDark.opacity = Eng.coverAmt();
            if (!sc.gpuSaid) { sc.gpuSaid = true; console.info("taylor-lock: drawn by the graphics card (" + r.n + " shapes in the first frame)"); }
        }
    }
    property bool gpuSaid: false

    RestWord {
        id: rest
        anchors.fill: parent
        opacity: sc.restU
        visible: sc.restU > 0
        running: sc.restU > 0
        font: manrope.status === FontLoader.Ready ? manrope.name : ""
    }

    // while the pointer moves on this screen (not a click: the lock takes keys only)
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        property real lx: -1
        property real ly: -1
        onPositionChanged: (m) => {
            const far = lx < 0 || Math.abs(m.x - lx) > 3 || Math.abs(m.y - ly) > 3;
            lx = m.x; ly = m.y;
            if (far) { sc.poke(); sc.moved(); }
        }
    }

    FrameAnimation {
        running: sc.started && !sc.restFull && sc.shown
        onTriggered: {
            const now = Date.now();
            sc.fpsN++;
            if (now - sc.fpsAt >= 1000) { sc.fps = sc.fpsAt > 0 ? Math.round(sc.fpsN * 1000 / (now - sc.fpsAt)) : 0; sc.fpsN = 0; sc.fpsAt = now; }
            sc.restTick();
            if (sc.restFull) return;
            const dt = Math.min(0.033, sc.evenDt(frameTime));
            if (sc.mode === "burst" && sc.primary && sc.bt < 0) {
                sc.bt += dt;          // the swollen dial waits; the scene's clock waits with it
            } else {
                if (sc.mode === "burst" && sc.primary) sc.bt += dt;
                Eng.advance(dt);
                if (!sc.primary) Eng.tb = sc.skyOnly;
            }
            dataC.requestPaint();
        }
    }
    // even steps (as her login screen, Scene.qml): a whole number of the screen's beat, not Qt's wobbling frame time
    property real beat: 0
    property int shortRun: 0
    function evenDt(ft) {
        if (!(ft > 0)) return 0;
        if (beat <= 0) beat = ft;
        if (ft < beat * 0.6) { if (++shortRun >= 6) { beat = ft; shortRun = 0; } }
        else shortRun = 0;
        if (ft > beat * 0.6 && ft < beat * 1.4) beat = beat * 0.97 + ft * 0.03;
        return beat * Math.max(1, Math.round(ft / beat));
    }

    // Her keys (every screen passes them on; the dots land on the main screen's dial).
    Item {
        id: keysIn
        anchors.fill: parent
        focus: true
        Keys.onPressed: (event) => {
            event.accepted = true;
            // A held key never repeats into her password (2026-11-24: her login screen refused her password twice; a slow
            // frame can make one press look held, and the letter then counts twice). Backspace still repeats.
            if (event.isAutoRepeat && event.key !== Qt.Key_Backspace) return;
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) sc.keyEnter();
            else if (event.key === Qt.Key_Backspace) sc.keyErase();
            else if (event.key === Qt.Key_Escape) sc.keyEscape();
            else if (event.text.length === 1 && event.text.charCodeAt(0) >= 32 && !(event.modifiers & Qt.ControlModifier)) {
                const t = event.text;
                if (t.toLowerCase() !== t.toUpperCase()) sc.keyNote((t === t.toUpperCase()) !== ((event.modifiers & Qt.ShiftModifier) !== 0) ? "caps" : "nocaps");
                sc.keyTyped(t);
            }
            else if ((event.modifiers & Qt.KeypadModifier) && event.text === "" && [Qt.Key_Insert, Qt.Key_End, Qt.Key_Down, Qt.Key_PageDown, Qt.Key_Left, Qt.Key_Clear, Qt.Key_Right, Qt.Key_Home, Qt.Key_Up, Qt.Key_PageUp, Qt.Key_Delete].indexOf(event.key) >= 0) sc.keyNote("num");
            else event.accepted = false;
        }
    }
}
