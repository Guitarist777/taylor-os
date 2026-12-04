// The Spotify card, bottom right on the desktop (her mockup and her picks, 2026-12-01): on the wallpaper like the clock card
// (behind her windows), the cover on the left, the song and the artist, a progress line she can click to jump, and back /
// play / next. It follows Spotify only: a video in the browser or a game's sound never takes it over. With Spotify closed it
// says "Nothing playing yet" and its play button opens Spotify.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Mpris
import QtQuick
import "dial_draw.js" as Dial

PanelWindow {
    id: win
    property QtObject theme
    property real arrive: 1           // her arrival after signing in (shell.qml): 0 hidden, 1 in place
    // Bottom right, above the tray (52 high, 14 up) and the recording pill over it (40 high). On a screen too small for that
    // corner to clear the quote under the dial (Quote.qml: centred on the dial, at least 460 wide), it goes to the bottom left
    // instead, which is empty: on 1280 x 800 the card covered the quote's heart and skip (VM run 46807751158). Her 2560 x 1440
    // keeps it on the right.
    readonly property var sp: Dial.spot(screen ? screen.width : 1920, screen ? screen.height : 1080)
    readonly property real quoteRight: sp.x + Math.max(Math.round(170 * sp.k), 460) / 2
    readonly property bool onLeft: (screen ? screen.width : 1920) - 40 - implicitWidth < quoteRight + 16
    anchors { bottom: true; right: !onLeft; left: onLeft }
    margins { bottom: 130; right: 40; left: 40 }
    implicitWidth: 420
    implicitHeight: 148
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "taylor-media"

    // Spotify, and only Spotify (the flatpak's bus name is org.mpris.MediaPlayer2.spotify; its identity is "Spotify")
    readonly property var player: {
        const ps = Mpris.players.values;
        for (let i = 0; i < ps.length; i++) {
            const p = ps[i];
            if (!p) continue;
            if ((p.dbusName || "").indexOf("org.mpris.MediaPlayer2.spotify") === 0 || p.identity === "Spotify") return p;
        }
        return null;
    }
    readonly property bool has: !!player && (player.trackTitle || "") !== ""
    readonly property bool playing: !!player && player.isPlaying
    readonly property real len: player && player.length > 0 ? player.length : 0
    // Where the song is. Spotify does not send its position as it plays, and the player's own number goes stale on a skip or a
    // pause (measured on the stand-in, 2026-12-01: after "next" it still showed the old song's time). So the card keeps the
    // clock itself: a starting point and the moment it was taken, running while she plays, frozen when she pauses, back to 0:00
    // on a new song, and set again whenever the player really reports one (a jump, or play starting).
    property real basePos: 0
    property double baseAt: 0
    property real pos: 0
    function sync(p) { basePos = Math.max(0, p || 0); baseAt = Date.now(); tick(); }
    function tick() { const p = basePos + (playing ? (Date.now() - baseAt) / 1000 : 0); pos = len > 0 ? Math.min(len, p) : p; }
    Timer { interval: 1000; repeat: true; running: win.playing; onTriggered: win.tick() }
    Connections {
        target: win.player
        ignoreUnknownSignals: true
        function onPositionChanged() { win.sync(win.player.position); }
        function onTrackTitleChanged() { win.sync(0); }
        function onIsPlayingChanged() { if (win.player.isPlaying) win.sync(win.player.position); else win.sync(win.basePos + (Date.now() - win.baseAt) / 1000); }
    }
    onPlayerChanged: sync(player ? player.position : 0)

    function clock(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }
    function openSpotify() { console.info("taylor-media: opening Spotify"); opener.running = true; }
    Process { id: opener; command: ["sh", "-c", "flatpak run com.spotify.Client >/dev/null 2>&1 || spotify >/dev/null 2>&1"] }

    function playPause() { if (player) { console.info("taylor-media: " + (playing ? "pause" : "play")); player.togglePlaying(); } else openSpotify(); }
    function next() { if (player && player.canGoNext) { console.info("taylor-media: next"); player.next(); } }
    function previous() { if (player && player.canGoPrevious) { console.info("taylor-media: back"); player.previous(); } }
    function seekTo(frac) {
        if (!player || !player.canSeek || len <= 0) return;
        const to = Math.max(0, Math.min(1, frac)) * len;
        console.info("taylor-media: jump to " + clock(to));
        player.position = to;
        sync(to);
    }

    Rectangle {
        id: card
        anchors.fill: parent
        opacity: win.arrive
        transform: Translate { x: (1 - win.arrive) * (win.onLeft ? -80 : 80) }   // slides in from its own side
        radius: 22
        color: win.theme.glass
        border.color: win.theme.line
        border.width: 1

        // the cover (a green-grey square with a note when there is none)
        ClippingRectangle {
            id: art
            anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
            width: 112; height: 112; radius: 14
            color: win.theme.chip
            Canvas {
                anchors.fill: parent
                visible: cover.status !== Image.Ready
                onPaint: {
                    const x = getContext("2d"); x.reset();
                    const c = width / 2;
                    x.strokeStyle = win.theme.muted; x.fillStyle = win.theme.muted; x.globalAlpha = 0.6; x.lineWidth = 2; x.lineCap = "round";
                    x.beginPath(); x.moveTo(c + 6, c + 10); x.lineTo(c + 6, c - 16); x.lineTo(c + 18, c - 12); x.stroke();
                    x.beginPath(); x.ellipse(c - 6, c + 4, 12, 10); x.fill();
                }
            }
            Image {
                id: cover
                objectName: "cover"
                anchors.fill: parent
                source: win.has ? (win.player.trackArtUrl || "") : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: 224; sourceSize.height: 224
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { enabled: !win.theme.still; NumberAnimation { duration: 220 } }
            }
        }

        Column {
            id: words
            anchors { left: art.right; leftMargin: 18; right: parent.right; rightMargin: 20; top: parent.top; topMargin: 18 }
            spacing: 3
            Text {
                objectName: "mediaLabel"
                text: "NOW PLAYING"          // her dream brief (2026-12-03); the line under the song still says it is Spotify's
                font.family: win.theme.sans; font.pixelSize: 10; font.letterSpacing: 1.6; font.weight: Font.DemiBold
                color: win.theme.muted
            }
            Text {
                objectName: "title"
                width: parent.width
                text: win.has ? win.player.trackTitle : "Nothing playing yet"
                elide: Text.ElideRight
                font.family: win.theme.sans; font.pixelSize: 16; font.weight: Font.DemiBold
                color: win.theme.text
            }
            Text {
                objectName: "artist"
                width: parent.width
                text: win.has ? ((win.player.trackArtist ? win.player.trackArtist + " \u00B7 " : "") + "Spotify") : (win.player ? "Spotify is open: pick something to play" : "Press play to open Spotify")
                elide: Text.ElideRight
                font.family: win.theme.sans; font.pixelSize: 12
                color: win.theme.text2
            }
        }

        // the progress line: click (or drag) anywhere on it to jump; the times either side
        Item {
            id: bar
            anchors { left: words.left; right: words.right; top: words.bottom; topMargin: 10 }
            height: 14
            readonly property real frac: win.len > 0 ? Math.max(0, Math.min(1, win.pos / win.len)) : 0
            Rectangle { id: trk; anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter } height: 4; radius: 2; color: win.theme.track }
            Rectangle { anchors { left: trk.left; verticalCenter: trk.verticalCenter } height: 4; radius: 2; width: trk.width * bar.frac; color: win.theme.accent }
            Rectangle {
                visible: win.has && (seekMa.containsMouse || seekMa.pressed)
                x: trk.width * bar.frac - width / 2; anchors.verticalCenter: trk.verticalCenter
                width: 10; height: 10; radius: 5; color: win.theme.accent
            }
            MouseArea {
                id: seekMa
                objectName: "seek"
                anchors { fill: parent; topMargin: -6; bottomMargin: -6 }
                enabled: win.has && !!win.player && win.player.canSeek
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onReleased: (m) => win.seekTo(m.x / width)
            }
        }
        Text {
            anchors { left: bar.left; top: bar.bottom; topMargin: 2 }
            visible: win.has && win.len > 0
            text: win.clock(win.pos)
            font.family: win.theme.sans; font.pixelSize: 10; color: win.theme.muted
        }
        Text {
            anchors { right: bar.right; top: bar.bottom; topMargin: 2 }
            visible: win.has && win.len > 0
            text: win.clock(win.len)
            font.family: win.theme.sans; font.pixelSize: 10; color: win.theme.muted
        }

        // back / play-pause / next
        Row {
            id: ctl
            anchors { horizontalCenter: bar.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 }
            spacing: 14
            Repeater {
                model: ["back", "play", "next"]
                delegate: Rectangle {
                    id: b
                    required property string modelData
                    objectName: "btn-" + modelData
                    readonly property bool main: modelData === "play"
                    readonly property bool can: main ? true : (win.has && !!win.player && (modelData === "next" ? win.player.canGoNext : win.player.canGoPrevious))
                    width: main ? 40 : 32; height: width; radius: width / 2
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    color: main ? (bma.containsMouse ? Qt.lighter(win.theme.accent, 1.1) : win.theme.accent) : (bma.containsMouse && can ? win.theme.chip : "transparent")
                    border.width: main ? 0 : 1
                    border.color: win.theme.line
                    opacity: can ? 1 : 0.4
                    Canvas {
                        id: ic
                        anchors.fill: parent
                        property bool playing: win.playing
                        onPlayingChanged: requestPaint()
                        onPaint: {
                            const x = getContext("2d"); x.reset();
                            const c = width / 2;
                            x.fillStyle = b.main ? win.theme.accentInk : win.theme.text2;
                            const tri = (x0, dir, h) => { x.beginPath(); x.moveTo(x0, c - h); x.lineTo(x0 + dir * h * 1.5, c); x.lineTo(x0, c + h); x.closePath(); x.fill(); };
                            if (b.modelData === "play") {
                                if (ic.playing) { x.fillRect(c - 6, c - 7, 4, 14); x.fillRect(c + 2, c - 7, 4, 14); }
                                else tri(c - 4, 1, 7);
                            } else if (b.modelData === "next") { tri(c - 6, 1, 5.5); x.fillRect(c + 3, c - 5.5, 2, 11); }
                            else { tri(c + 6, -1, 5.5); x.fillRect(c - 5, c - 5.5, 2, 11); }
                        }
                    }
                    MouseArea {
                        id: bma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: b.can ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: b.modelData === "play" ? win.playPause() : b.modelData === "next" ? win.next() : win.previous()
                    }
                }
            }
        }
    }

    // the virtual PC's real clicks (.github/vm/checks/media.sh): where each control is, and what the card shows
    function places() {
        const out = [];
        const add = (n, it, fx) => {
            if (!it || !it.visible) return;
            const p = it.mapToItem(win.contentItem, it.width * (fx === undefined ? 0.5 : fx), it.height / 2);
            out.push(n + " " + Math.round((win.onLeft ? win.margins.left : win.screen.width - win.margins.right - win.width) + p.x) + " " + Math.round(win.screen.height - win.margins.bottom - win.height + p.y));
        };
        for (let i = 0; i < ctl.children.length; i++) { const k = ctl.children[i]; if ((k.objectName || "").indexOf("btn-") === 0) add(k.objectName.slice(4), k); }
        add("seek75", bar, 0.75); add("card", card);
        return out.join("\n");
    }
    function state() {
        return "player=" + (player ? (player.identity || "?") : "none") + " title=" + (has ? player.trackTitle : "") + " artist=" + (has ? (player.trackArtist || "") : "")
            + " playing=" + playing + " pos=" + Math.round(pos) + " len=" + Math.round(len) + " cover=" + (cover.status === Image.Ready ? "ready" : cover.status === Image.Loading ? "loading" : cover.status === Image.Error ? "error" : "none");
    }
}
