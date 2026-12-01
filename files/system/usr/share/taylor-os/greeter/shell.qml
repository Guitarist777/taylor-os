//@ pragma IconTheme breeze-dark
// TAYLOR OS login screen (her designs of 2026-11-18/19): her opening, the hand-off to the night sky, and TAYLOR's dial
// that takes her password one star at a time. One Scene per screen; the keyboard goes to the first screen.
// greetd checks the password (through GreetdLink.qml); nothing here ever writes it down, logs it or shows it.
// After "Welcome back" her TAYLOR desktop starts (Hyprland through uwsm, as the old login screen did).
// Without greetd (the automatic preview) it runs as a demo: the password "taylortest" is right, anything else wrong.
// TAYLOR_GREETER_FROM=20 starts 20 s in; TAYLOR_GREETER_TYPED=5 then types 5 letters; with
// TAYLOR_GREETER_ANSWER=ok or wrong, it then shows that answer (the preview's frames).
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    id: root

    property string user: ""
    property string who: ""
    property string pw: ""
    property bool busy: false
    property bool launching: false
    property real fade: 0

    // greetd (2026-11-25: our own line to it, which reads every answer whole; see GreetdLink.qml)
    GreetdLink { id: greetd }

    // Started exactly so: on 2026-11-19 wrapping it (screen cleared, its lines sent to the journal) made uwsm stop at
    // once and her login came back. uwsm's own quiet switch (UWSM_SILENT_START=1, uwsm 0.24) keeps its start-up lines
    // off the text screen instead; they still go to the journal, and its warnings still show.
    // taylor-session-wait (2026-11-21) only waits for the desktop before to finish closing, then runs this line unchanged.
    readonly property var session: ["/usr/libexec/taylor-session-wait", "uwsm", "start", "-e", "-D", "Hyprland", "hyprland.desktop"]
    readonly property var sessionEnv: ["XDG_SESSION_TYPE=wayland", "XDG_CURRENT_DESKTOP=Hyprland", "XDG_SESSION_DESKTOP=Hyprland", "UWSM_SILENT_START=1"]
    // The KDE backup (her build brief: KDE always works as a backup login). F2 on this screen picks it for the next
    // sign-in only; the hint says "KDE next" while it is picked, and F2 again takes it back.
    property bool kde: false
    readonly property var kdeSession: ["/usr/libexec/taylor-session-wait", "/usr/libexec/taylor-kde-session"]
    readonly property var kdeEnv: ["XDG_SESSION_TYPE=wayland", "XDG_CURRENT_DESKTOP=KDE", "XDG_SESSION_DESKTOP=KDE"]
    // Her ruling 2026-11-20: when her TAYLOR desktop failed to start 5 times in a row (/usr/libexec/taylor-greeter
    // counts them), this screen picks KDE itself and says why; F2 takes it back. A desktop that runs resets the count.
    readonly property int kdeAfter: 5
    property int desktopFails: 0
    signal sKdeAuto(int n)
    Process {
        running: true
        command: ["cat", "/tmp/taylor-desktop-fails"]
        stdout: StdioCollector {
            onStreamFinished: {
                const n = parseInt(this.text.trim());
                if (isNaN(n) || n < root.kdeAfter) return;
                root.desktopFails = n;
                root.kde = true;
                console.info("taylor-greeter: her TAYLOR desktop failed to start " + n + " times; next sign-in opens the KDE backup");
                root.sKdeAuto(n);
            }
        }
    }
    // Written just before her desktop starts; the start script reads it when this screen comes back.
    Process { id: startFile }

    // Her two Settings choices for this screen, "Boot animation: play the full opening" and "Reduce motion" (hers, or the
    // system's no-animations setting). This screen runs as the greeter account and cannot read her home, so a root job
    // (/usr/libexec/taylor-greeter-prefs) copies just those two to /var/lib/taylor-os/greeter.json. Only two true/false
    // values are taken from it; a missing, broken or strange file means the defaults (the full opening, with motion).
    FileView {
        id: prefsFile
        path: Quickshell.env("TAYLOR_GREETER_PREFS") || "/var/lib/taylor-os/greeter.json"
        blockLoading: true
        printErrors: false
    }
    readonly property var motion: {
        const o = { full: true, still: false, from: "the defaults" };
        try {
            const j = JSON.parse(prefsFile.text());
            if (j !== null && typeof j === "object" && !Array.isArray(j)) {
                if (typeof j.bootAnimation === "boolean") o.full = j.bootAnimation;
                if (typeof j.reduceMotion === "boolean") o.still = j.reduceMotion;
                o.from = "her settings";
            }
        } catch (e) {}
        return o;
    }
    Component.onCompleted: {
        console.info("taylor-greeter: motion from " + motion.from + ": opening " + (motion.full ? "full" : "off") + ", reduce motion " + (motion.still ? "on" : "off"));
        if (reconnected) console.info("taylor-greeter: a fresh login scene after a lost sign-in; asking for her password once more");
        if (woke) console.info("taylor-greeter: a fresh login scene after her screen came back");
        if (Quickshell.env("TAYLOR_GREETER_KDE") === "1") { kde = true; kdeKeep.start(); }   // her F2 choice, kept across a fresh scene
    }

    signal sTyped()
    signal sErase(int left)
    signal sClear()
    signal sEmpty()
    signal sWaiting()
    signal sAccepted()
    signal sRejected()
    signal sSkip()
    signal sKde(bool on)

    // Whose PC it is: the first person's account (her name as the account has it, else the account name).
    Process {
        running: true
        command: ["sh", "-c", "getent passwd | awk -F: '$3 >= 1000 && $3 < 60000 && $7 !~ /nologin|false/ {print $1 \":\" $5; exit}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = this.text.trim();
                const i = line.indexOf(":");
                if (i < 0) return;
                root.user = line.slice(0, i);
                const real = line.slice(i + 1).split(",")[0].trim();
                const first = real.split(" ")[0];
                root.who = first !== "" ? first : root.user.charAt(0).toUpperCase() + root.user.slice(1);
                console.info("taylor-greeter: signing in " + root.user);
            }
        }
    }

    function typed(ch) {
        if (busy || launching) return;
        pw += ch;
        sTyped();
    }
    function erase() {
        if (busy || launching || pw.length === 0) return;
        pw = pw.slice(0, -1);
        sErase(pw.length);
    }
    function clear() {
        if (busy || launching) return;
        pw = "";
        sClear();
    }
    function toggleKde() {
        if (busy || launching) return;
        kde = !kde;
        console.info("taylor-greeter: next sign-in opens " + (kde ? "the KDE backup" : "her TAYLOR desktop"));
        sKde(kde);
    }
    function submit() {
        if (busy || launching) return;
        if (pw.length === 0) { sEmpty(); return; }
        busy = true;
        sWaiting();
        if (!greetd.available) { demo.start(); return; }
        mark("password sent");
        answerWatch.tries = 0;
        answerWatch.restart();
        greetd.createSession(user);
    }
    // greetd sometimes never answers a sign-in (virtual PC runs 44998803379 and 45008051770, 2026-11-22; 45332474835 and
    // 45341496537, 2026-11-24). The cause is on this side: Quickshell's greetd reader takes an answer before all of it has
    // arrived ("unexpected greetd response" in the scene log), and from then on every answer on that connection is read
    // out of step, so asking again on it never works (both tries failed in 45341496537, the test PC stayed at its login
    // screen). After 8 s with no answer this login scene ends and taylor-greeter-scene starts a fresh one in the same
    // screen, with a new connection to greetd: it skips the opening and asks for her password once more. Her password is
    // never kept for it.
    readonly property bool reconnected: Quickshell.env("TAYLOR_GREETER_RECONNECT") === "1"
    // Once her opening has played (20 s in), a screen that comes back (her monitor waking from sleep at the login
    // screen: it leaves and comes back as a new screen) starts at the hand-off, not the whole opening again (her PC,
    // 2026-11-30 03:04: the opening replayed on waking, at 11 frames a second while the screen was still waking).
    property bool openingDone: false
    // Her monitor waking at the login screen (her PC, 2026-11-30 22:50, "unusable with how laggy it is"): a sleeping
    // monitor leaves, Hyprland puts in an invisible stand-in ("FALLBACK") and Qt one with no name and no size, and the
    // monitor comes back as a new screen. Each change made and dropped a login scene, and after that Qt's JavaScript
    // memory clean-up stayed jammed for good (found on the test PC: making 2,000 small objects took 0.7 s instead of
    // 1 ms, and forcing a clean-up did nothing), so every frame of the new scene took about 70 ms: 14 frames a second
    // instead of 240, until she signed in. Not fixable from here, so:
    //   - only real monitors get a scene (no stand-ins), each once;
    //   - when a monitor that had a scene comes back after leaving, this login scene ends and taylor-greeter-scene
    //     starts a fresh one at once (a new process, so a clean memory), at the stars, with no note. Not while she is
    //     typing or signing in: then the scene she is using stays.
    readonly property bool woke: Quickshell.env("TAYLOR_GREETER_WOKE") === "1"
    readonly property var realScreens: {
        const out = [], seen = {};
        for (const sc of Quickshell.screens) {
            if (!sc || !sc.name || sc.name === "FALLBACK" || sc.width <= 0 || sc.height <= 0 || seen[sc.name]) continue;
            seen[sc.name] = true; out.push(sc);
        }
        return out;
    }
    property var hadScreens: ({})
    property bool lostScreen: false
    property bool waking: false
    onRealScreensChanged: {
        const names = realScreens.map((s) => s.name);
        console.info("taylor-greeter: screens " + Quickshell.screens.length + ", real " + (names.length ? realScreens.map((s) => s.name + " " + s.width + "x" + s.height).join(", ") : "none"));
        for (const n in hadScreens) if (names.indexOf(n) < 0) lostScreen = true;
        const had = Object.assign({}, hadScreens);
        for (const n of names) had[n] = true;
        hadScreens = had;
        if (lostScreen && names.length > 0) wake();
    }
    function wake() {
        if (waking) return;
        if (busy || launching || pw.length > 0) {
            console.info("taylor-greeter: a screen came back while she is signing in; this scene stays");
            lostScreen = false;
            return;
        }
        waking = true;
        console.info("taylor-greeter: a screen came back; a fresh login scene takes over");
        root.mark("screen came back; fresh login scene");
        if (greetd.gstate !== "Inactive") greetd.cancelSession();
        wokeFile.command = ["sh", "-c", "echo " + (kde ? "kde" : "taylor") + " > /tmp/taylor-greeter-woke"];
        wokeFile.running = true;
    }
    Timer { id: kdeKeep; interval: 600; onTriggered: root.sKde(true) }
    Process {
        id: wokeFile
        onExited: Qt.quit()
    }
    Timer { interval: 20000; running: true; onTriggered: { root.openingDone = true; } }
    Timer {
        id: answerWatch
        interval: 8000
        property int tries: 0
        onTriggered: {
            if (!root.busy) return;
            tries += 1;
            console.info("taylor-greeter: greetd did not answer in 8 s; state " + greetd.gstate + "; starting a fresh login scene");
            root.mark("greetd did not answer; fresh login scene");
            if (greetd.gstate !== "Inactive") greetd.cancelSession();
            root.pw = "";
            reconnectFile.running = true;
        }
    }
    Process {
        id: reconnectFile
        command: ["touch", "/tmp/taylor-greeter-reconnect"]
        onExited: Qt.quit()
    }
    // times, for /tmp/taylor-greeter-times.log (seconds since boot; nothing private): where the wait after her
    // password goes. taylor-greeter adds "login screen starting"; her desktop's start is logind's (the session's
    // TimestampMonotonic): greetd ends taylor-greeter itself before it could write anything after Hyprland.
    function mark(what) {
        Quickshell.execDetached(["sh", "-c", "echo \"$(cut -d' ' -f1 /proc/uptime) $1\" >> /tmp/taylor-greeter-times.log", "sh", what]);
    }
    function good() {
        answerWatch.stop();
        mark("password accepted");
        pw = "";
        busy = false;
        launching = true;
        sAccepted();
        okFile.running = true;
        startFile.command = ["sh", "-c", "echo " + (kde ? "kde" : "taylor") + " $(date +%s) > /tmp/taylor-desktop-start"];
        startFile.running = true;
        launchWatch.start();
    }
    function bad(why) {
        answerWatch.stop();
        pw = "";
        busy = false;
        console.info("taylor-greeter: not signed in (" + why + ")");
        sRejected();
    }

    Connections {
        target: greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) greetd.respond(root.pw);
            else console.info("taylor-greeter: " + (error ? "error: " : "") + message);
        }
        function onAuthFailure(message) {
            root.bad("wrong password");
            // close the refused session so the next password starts a fresh one (2026-11-22)
            if (greetd.gstate !== "Inactive") greetd.cancelSession();
        }
        function onReadyToLaunch() { root.good(); }
        // greetd has her desktop's start in hand: close this login screen's Hyprland now; her desktop can only start
        // once this screen is gone. Before 2026-11-21 nothing closed it (the old exit command is refused by Hyprland
        // 0.57), so greetd waited its 5 s and ended it: 5 s of black after her password.
        function onLaunched() {
            closeWatch.stop();
            root.mark("launched; closing the login screen");
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.exit()"]);   // Lua form (Hyprland 0.57)
        }
        function onError(error) {
            root.bad("greetd: " + error);
            if (greetd.gstate !== "Inactive") greetd.cancelSession();
        }
    }

    // The demo answer, when there is no greetd.
    Timer {
        id: demo
        interval: 400
        onTriggered: { if (root.pw === "taylortest") root.good(); else root.bad("demo"); }
    }

    // Tells /usr/libexec/taylor-greeter that this start went well (so the text sign-in is not needed). The count is
    // set back to none HERE, when her password is accepted: the start script's own reset after Hyprland ends never ran
    // (greetd ends it when her desktop starts), so every sign-out added one and the second sign-out of a boot got the
    // text sign-in (found by the virtual PC, run 44862946750).
    Process { id: okFile; command: ["sh", "-c", "touch /tmp/taylor-greeter-ok; echo 0 > /tmp/taylor-greeter-fails-$(id -u)"] }

    // "Welcome back" plays (her ring fill, spin and pulse), the screen fades, then her desktop starts.
    Timer {
        id: launchWatch
        interval: 50
        repeat: true
        property real faded: -1
        onTriggered: {
            const w = sceneList.count > 0 ? sceneList.objectAt(0).welcomeFor() : 2;
            // her ruling 2026-11-24: "Welcome back" short, about 2 s from Enter to the fade, not 6.5 (her sign-in log: the
            // password took 0.13 s, the welcome 6.5 s). The ring fills, spins and sends its pulse; the screen fades 0.9 s
            // after "Welcome back", over 0.4 s. Her unlock picture (stars rising, the desktop dial drawn) is left out:
            // her desktop plays its own arrival.
            if (w < 0.9) return;
            root.fade = Math.min(1, (w - 0.9) / 0.4);
            if (root.fade >= 1) {
                stop();
                if (greetd.available) {
                    console.info("taylor-greeter: starting " + (root.kde ? "the KDE backup" : "her desktop"));
                    root.mark("welcome and fade done; asking greetd to start " + (root.kde ? "kde" : "taylor"));
                    greetd.launch(root.kde ? root.kdeSession : root.session, root.kde ? root.kdeEnv : root.sessionEnv, true);
                    closeWatch.start();
                } else {
                    console.info("taylor-greeter: demo signed in");
                    root.fade = 0;   // the demo stays on "Welcome back", for the preview's picture
                }
            }
        }
    }

    // greetd's answer to the start can be lost the same way as a sign-in's (virtual PC run 45565559136, 2026-11-25: after
    // a fresh login scene, no "launched" came, so nothing closed this screen and greetd waited its 5 s: 5 s of black).
    // greetd has the start the moment it is sent (it answers in about 0.01 s), so 1 s with no answer closes the screen.
    Timer {
        id: closeWatch
        interval: 1000
        onTriggered: {
            root.mark("greetd did not confirm the start in 1 s; closing the login screen");
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.exit()"]);
        }
    }

    Variants {
        id: sceneList
        property int count: instances.length
        function objectAt(i) { return instances[i]; }
        // Real monitors only, each once; none while a fresh scene is on its way (see wake()).
        model: root.waking ? [] : root.realScreens
        delegate: Component {
            Scene {
                id: sc
                required property var modelData
                screen: modelData
                primary: modelData === root.realScreens[0]
                who: root.who
                fade: root.fade
                still: root.motion.still
                full: root.motion.full && !root.reconnected && !root.woke && !root.openingDone   // a fresh scene after a lost sign-in, or a screen back from sleep, starts at the hand-off
                onKeyTyped: (text) => root.typed(text)
                onKeyErase: root.erase()
                onKeyEnter: root.submit()
                onKeyEscape: root.clear()
                onSkipped: root.sSkip()
                onKeyKde: root.toggleKde()
                Component.onCompleted: {
                    if (root.desktopFails >= root.kdeAfter && root.kde) autoKde(root.desktopFails);
                    if (root.reconnected) setNote("Sorry, that didn\u2019t go through. Type your password once more");
                }
                Connections {
                    target: root
                    function onSTyped() { sc.letter(); }
                    function onSErase(left) { sc.erase(left); }
                    function onSClear() { sc.clearAll(); }
                    function onSEmpty() { sc.emptyEnter(); }
                    function onSWaiting() { sc.waiting(); }
                    function onSAccepted() { sc.accepted(); }
                    function onSRejected() { sc.rejected(); }
                    function onSSkip() { sc.skip(); }
                    function onSKde(on) { sc.setKde(on); }
                    function onSKdeAuto(n) { sc.autoKde(n); }
                }
            }
        }
    }

    // The preview's still frames: letters typed, then the answer.
    Timer {
        running: (Quickshell.env("TAYLOR_GREETER_TYPED") || "") !== ""
        interval: 1500
        onTriggered: {
            const n = parseInt(Quickshell.env("TAYLOR_GREETER_TYPED"));
            for (let i = 0; i < n; i++) root.typed("x");
            const a = Quickshell.env("TAYLOR_GREETER_ANSWER") || "";
            if (a === "ok") { root.pw = "taylortest"; root.submit(); }
            else if (a === "wrong") root.submit();
        }
    }
}
