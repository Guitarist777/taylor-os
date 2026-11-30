// Under TAYLOR's dial (and clear of the minimised-window chips along the bottom): the day's quote and today's focus (her ask 2026-11-29, Momentum's new-tab page "while she's a dial
// on my desktop"; her picks: real hand-picked quotes TAYLOR chooses from for her day, under the dial, the author on
// hover, keep / skip, today's focus). The greeting is on the clock card (ClockCard.qml).
//   * The quote, quiet, just below her status line and its passing notification line. With the pointer on it: who said
//     it (and where), a heart to keep it and a skip for another one. A kept quote's kinds come up more often; a skipped
//     one never comes back (taylor-quote).
//   * "What's your main focus today?" under it: a click lets her type one thing (Enter keeps it, Esc leaves it). Then it
//     shows with a checkbox until tomorrow; the x on hover clears it.
// Everything is /usr/libexec/taylor-quote's (the pick, what she kept and skipped, the focus, all on this PC). It is part
// of the background like the dial (the Bottom layer): every window draws over it. It takes the keyboard only while she
// is typing her focus. "Show TAYLOR" off hides it with the dial.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "dial_draw.js" as Dial

PanelWindow {
    id: win
    property QtObject theme
    property real arrive2: 1

    readonly property var sp: Dial.spot(screen ? screen.width : 1920, screen ? screen.height : 1080)
    readonly property real k: sp.k
    readonly property real wide: Math.max(Math.round(170 * k), 460)
    // the room between here and the minimised-window chips' row (52 high, 14 up, and a gap)
    readonly property real room: (screen ? screen.height : 1080) - 74 - Math.round(sp.y + 148 * k)
    readonly property real fs: Math.max(13, Math.round(5.6 * k))      // the quote's size (about 21 px on her 1440 screen)

    property var quote: null           // {id, text, author, source, kept}
    property string focusText: ""
    property bool done: false
    property string day: ""
    property bool editing: false

    anchors { top: true; left: true }
    // below the status (118k) and its quiet line (138k); on a short screen it moves up just enough to stay clear of the
    // minimised-window chips' row (VM run 46315049671, 1280 x 800: it ran into that row)
    // her ask 2026-11-30 ("way too much space in between everything"): straight under the status (118k), no longer below
    // the room kept for its quiet line (138k); while a quiet line shows (about 5 s when a notification comes in) the quote
    // steps out of its way (hush)
    margins { left: Math.round(sp.x - wide / 2); top: Math.round(Math.min(sp.y + 130 * k, (screen ? screen.height : 1080) - 74 - implicitHeight)) }
    implicitWidth: wide
    implicitHeight: Math.ceil(col.implicitHeight + 8)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Bottom
    // On demand all the time: Wayland hands a layer the keyboard on the click itself, so switching to it only once she
    // clicked was too late (VM run 46315049671: the box opened, her letters never arrived). A click on the quote may
    // take the keyboard from a window; a click on a window gives it back.
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "taylor-quote"

    // ---- taylor-quote ----
    function ask(args) {
        if (tq.running) { tq.queued = args; return; }
        tq.command = ["/usr/libexec/taylor-quote"].concat(args);
        tq.running = true;
    }
    Process {
        id: tq
        property var queued: null
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(this.text);
                    win.quote = j.quote; win.focusText = j.focus || ""; win.done = !!j.done; win.day = j.date || "";
                    win.greetName = j.name || "";
                } catch (e) { console.warn("taylor-quote: no answer"); }
            }
        }
        onExited: if (queued) { const a = queued; queued = null; win.ask(a); }
    }
    property string greetName: ""
    // where each control is on the screen, "name x y" per line (the virtual PC clicks there for real)
    function places() {
        const out = [];
        const add = (n, it) => {
            if (!it || !it.visible) return;
            const p = it.mapToItem(win.contentItem, it.width / 2, it.height / 2);
            out.push(n + " " + Math.round(win.margins.left + p.x) + " " + Math.round(win.margins.top + p.y));
        };
        add("quote", qt); add("keep", keepHit); add("skip", skipHit); add("ask", askHit); add("check", checkHit); add("clear", clrHit);
        return out.join("\n");
    }
    function state() { return "quote=" + (win.quote ? win.quote.id : "none") + " kept=" + (win.quote ? win.quote.kept : false) + " focus=" + win.focusText + " done=" + win.done + " editing=" + win.editing + " name=" + win.greetName; }
    Component.onCompleted: ask(["today"])
    // a new day: a new quote, and yesterday's focus goes
    Timer {
        interval: 60000; repeat: true; running: true
        onTriggered: { const d = new Date(); const iso = d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0"); if (iso !== win.day) win.ask(["today"]); }
    }

    property var whisper: null
    property bool hush: false
    onWhisperChanged: if (whisper) { hush = true; hushT.restart(); }
    Timer { id: hushT; interval: 5300; onTriggered: win.hush = false }

    HoverHandler { id: hov }
    Column {
        id: col
        width: parent.width
        spacing: Math.round(1.2 * win.k)
        opacity: win.arrive2 * (win.hush ? 0 : 1)
        Behavior on opacity { OpacityAnimator { duration: 280 } }

        Text {
            id: qt
            objectName: "quotetext"
            width: parent.width
            visible: win.quote !== null
            text: win.quote ? "“" + win.quote.text + "”" : ""
            wrapMode: Text.WordWrap
            maximumLineCount: win.room < 110 ? 2 : 3
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            font.family: win.theme.sans
            font.pixelSize: win.fs
            font.weight: Font.Light
            lineHeight: 1.15
            color: win.theme.text
            opacity: 0.8
        }
        // who said it, keep, skip: on hover
        Item {
            width: parent.width
            height: Math.max(20, Math.round(4.6 * win.k))     // room for the heart and its click (14 px at the least)
            visible: win.quote !== null
            opacity: hov.hovered ? 1 : 0
            Row {
                anchors.centerIn: parent
                spacing: Math.round(3 * win.k)
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.quote ? "— " + win.quote.author + (win.quote.source ? ", " + win.quote.source : "") : ""
                    font.family: win.theme.sans
                    font.pixelSize: Math.max(12, Math.round(3.9 * win.k))
                    color: win.theme.muted
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, win.wide - 2 * icon.width - 40)
                }
                Text {    // keep (the heart)
                    id: icon
                    objectName: "quotekeep"
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.quote && win.quote.kept ? "♥" : "♡"
                    font.pixelSize: Math.max(14, Math.round(4.8 * win.k))
                    color: win.quote && win.quote.kept ? win.theme.accent : (keepHit.containsMouse ? win.theme.text : win.theme.muted)
                    MouseArea { id: keepHit; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: win.ask([win.quote && win.quote.kept ? "unkeep" : "keep"]) }
                }
                Text {    // skip
                    objectName: "quoteskip"
                    anchors.verticalCenter: parent.verticalCenter
                    text: "↻"
                    font.pixelSize: Math.max(14, Math.round(4.6 * win.k))
                    color: skipHit.containsMouse ? win.theme.text : win.theme.muted
                    MouseArea { id: skipHit; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: win.ask(["skip"]) }
                }
            }
        }

        // today's focus
        Item {
            width: parent.width
            height: Math.round(9 * win.k)
            // the question, before she has one
            Text {
                objectName: "focusask"
                anchors.centerIn: parent
                visible: !win.focusText && !win.editing
                text: "What's your main focus today?"
                font.family: win.theme.sans
                font.pixelSize: Math.max(13, Math.round(4.4 * win.k))
                color: askHit.containsMouse ? win.theme.text : win.theme.muted
                MouseArea { id: askHit; anchors.fill: parent; anchors.leftMargin: -8; anchors.rightMargin: -8; anchors.topMargin: -2; anchors.bottomMargin: -4; hoverEnabled: true; cursorShape: Qt.IBeamCursor
                    onClicked: { win.editing = true; field.text = ""; field.forceActiveFocus(); } }
            }
            // typing it
            Rectangle {
                visible: win.editing
                anchors.centerIn: parent
                width: Math.min(win.wide, Math.round(120 * win.k)); height: Math.round(9 * win.k)
                radius: 10
                color: Qt.rgba(0, 0, 0, 0.25)
                border.width: 1; border.color: win.theme.accent
                TextInput {
                    id: field
                    objectName: "focusfield"
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                    verticalAlignment: TextInput.AlignVCenter
                    horizontalAlignment: TextInput.AlignHCenter
                    font.family: win.theme.sans
                    font.pixelSize: Math.max(13, Math.round(4.4 * win.k))
                    color: win.theme.text
                    selectionColor: win.theme.accent
                    maximumLength: 120
                    clip: true
                    onAccepted: { const t = text.trim(); win.editing = false; if (t) win.ask(["focus", t]); }
                    Keys.onEscapePressed: win.editing = false
                    onActiveFocusChanged: if (!activeFocus && win.editing) { const t = text.trim(); win.editing = false; if (t) win.ask(["focus", t]); }
                }
            }
            // her focus, with its checkbox
            Row {
                visible: win.focusText !== "" && !win.editing
                anchors.centerIn: parent
                spacing: 10
                Rectangle {
                    objectName: "focuscheck"
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(16, Math.round(4.6 * win.k)); height: width; radius: 5
                    color: win.done ? win.theme.accent : "transparent"
                    border.width: 1.5; border.color: win.done ? win.theme.accent : win.theme.muted
                    Text { anchors.centerIn: parent; visible: win.done; text: "✓"; color: win.theme.accentInk; font.pixelSize: parent.width * 0.75 }
                    MouseArea { id: checkHit; anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: win.ask(["done", win.done ? "0" : "1"]) }
                }
                Text {
                    objectName: "focustext"
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.focusText
                    font.family: win.theme.sans
                    font.pixelSize: Math.max(13, Math.round(4.8 * win.k))
                    font.strikeout: win.done
                    color: win.theme.text
                    opacity: win.done ? 0.55 : 0.9
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, win.wide - 80)
                }
                Text {    // clear it (on hover)
                    objectName: "focusclear"
                    anchors.verticalCenter: parent.verticalCenter
                    text: "×"
                    opacity: hov.hovered ? 1 : 0
                    font.pixelSize: Math.max(14, Math.round(4.8 * win.k))
                    color: clrHit.containsMouse ? win.theme.text : win.theme.muted
                    MouseArea { id: clrHit; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: win.ask(["focus", ""]) }
                }
            }
        }
    }
}
