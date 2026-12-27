//@ pragma IconTheme Slot-Dark-Icons
// TAYLOR OS Files: her folders and files in their own window, in her colours (her mockup, 2026-12-01: "this is what i envision").
// taylor-files [FOLDER | FILE] opens it (it is the default for folders; the dock's Files opens it at home).
//
// The window: places and drives on the left (each drive with a row of dots for how full it is), the path along the top
// (each part goes there), Grid / List, a search box for the folder, and "N items · size" along the bottom.
// Mouse: a click picks, Ctrl+click picks more, Shift+click picks a run, a double click opens (folders open here, files in
// their own app), a right click gives the menu, a drag carries the picked files to another app or folder, and files dropped
// on the window are copied here. The mouse's back and forward buttons go back and forward.
// Keys: Enter opens, Backspace or Alt+Up goes up, Alt+Left / Alt+Right back and forward, Ctrl+C / Ctrl+X / Ctrl+V copy, cut
// and paste, Delete moves to the trash, F2 renames, Ctrl+Shift+N makes a folder, Ctrl+A picks everything, Ctrl+H shows
// hidden files, Ctrl+F or just typing searches, Esc clears the search, then the picks.
// Its window's title ends in " — Files": the dock, the window switcher and the minimised chips know it by that.
// Not here yet (her mockup's TAYLOR parts: "ask TAYLOR to find, tidy or explain", TAYLOR-made, her changes): they wait on her
// decisions about TAYLOR reading her files.
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import Qt.labs.folderlistmodel

ShellRoot {
    id: root
    // her colours (Theme.qml's TAYLOR scheme, as the Viewer)
    readonly property color bg: "#0B0D0C"
    readonly property color panel: "#121413"
    readonly property color side: "#0F1110"
    readonly property color text: "#EDEFEE"
    readonly property color text2: "#C8CCCA"
    readonly property color muted: "#9AA19D"
    readonly property color accent: "#4FB386"
    readonly property color soft: "#A8E3C6"
    readonly property color line: Qt.rgba(1, 1, 1, 0.08)
    readonly property color chip: Qt.rgba(1, 1, 1, 0.06)
    readonly property color selC: Qt.rgba(79 / 255, 179 / 255, 134 / 255, 0.18)
    readonly property string sans: "Manrope"

    readonly property string home: Quickshell.env("HOME") || "/"
    // /home is /var/home on this system: a folder handed over as /var/home/... is shown under /home/... (so Home is Home)
    function tidy(p) { const h = home, alt = "/var" + home; return (p === alt || p.indexOf(alt + "/") === 0) ? h + p.slice(alt.length) : p; }
    readonly property string trashDir: home + "/.local/share/Trash/files"
    property string dir: tidy(Quickshell.env("TAYLOR_FILES_DIR") || home)
    property string pick: Quickshell.env("TAYLOR_FILES_PICK") || ""
    property var hist: [dir]
    property int hi: 0
    property string view: "grid"
    property string search: ""
    property bool hidden: false
    property var sel: ({})               // name -> true
    property string anchorName: ""       // where a Shift+click run starts
    property var clip: ({ paths: [], cut: false })
    property string note: ""
    property var items: []               // what the folder shows (after the search): {name, path, dir, size, mod, ext}
    readonly property bool inTrash: dir === trashDir

    // ---------- names ----------
    function baseName(p) { const s = String(p || ""); return s === "/" ? "/" : s.replace(/\/+$/, "").split("/").pop(); }
    function parentOf(p) { const s = String(p || "").replace(/\/+$/, ""); const i = s.lastIndexOf("/"); return i <= 0 ? "/" : s.slice(0, i); }
    function ext(n) { const m = /\.([^./]+)$/.exec(n || ""); return m && !/^\./.test(n) ? m[1].toLowerCase() : (m && n.lastIndexOf(".") > 0 ? m[1].toLowerCase() : ""); }
    function title(p) {
        if (p === home) return "Home";
        if (p === trashDir) return "Trash";
        return baseName(p);
    }
    function human(b) {
        if (b < 1000) return b + " B";
        const u = ["KB", "MB", "GB", "TB"]; let v = b, i = -1;
        do { v /= 1000; i++; } while (v >= 1000 && i < u.length - 1);
        return (v >= 100 ? Math.round(v) : v.toFixed(1)) + " " + u[i];
    }
    function gb(b) { return Math.round(b / 1e9); }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }
    // the inline components below cannot see this file's ids: they reach the window through these
    property alias menuBox: menu
    property alias wholeBox: whole
    readonly property real sideW: sideBar.width
    function focusContent() { content.forceActiveFocus(); }
    readonly property var kinds: ({
        picture: { c: "#6FA3C7", e: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "avif", "heic", "tif", "tiff", "svg"] },
        video: { c: "#B48CC0", e: ["mp4", "mkv", "webm", "mov", "m4v", "avi"] },
        audio: { c: "#D8C27A", e: ["mp3", "flac", "wav", "ogg", "opus", "m4a", "aac"] },
        document: { c: "#D9826B", e: ["pdf", "doc", "docx", "odt", "rtf", "txt", "md", "xls", "xlsx", "ods", "csv", "ppt", "pptx", "odp", "epub"] },
        archive: { c: "#9AA19D", e: ["zip", "tar", "gz", "xz", "bz2", "zst", "7z", "rar", "iso"] },
        code: { c: "#4FB386", e: ["py", "js", "ts", "mjs", "sh", "qml", "json", "html", "css", "lua", "c", "cpp", "h", "rs", "go", "java", "yml", "yaml", "toml", "conf"] },
        app: { c: "#95D5CD", e: ["appimage", "desktop", "exe", "msi", "flatpakref", "rpm", "deb"] }
    })
    function kindOf(e) { for (const k in kinds) if (kinds[k].e.indexOf(e) >= 0) return k; return "file"; }
    function kindColor(e) { const k = kindOf(e); return k === "file" ? muted : kinds[k].c; }
    function kindWord(it) { if (it.dir) return "Folder"; const k = kindOf(it.ext); return k === "file" ? (it.ext ? it.ext.toUpperCase() + " file" : "File") : k.charAt(0).toUpperCase() + k.slice(1); }

    // ---------- going places ----------
    function go(p, keepHist) {
        if (!p) return;
        if (p !== "/") p = p.replace(/\/+$/, "");
        p = tidy(p);
        if (p === dir) return;
        if (!keepHist) { hist = hist.slice(0, hi + 1).concat([p]); hi = hist.length - 1; }
        search = ""; searchBox.text = ""; setSel({}); anchorName = "";
        dir = p;
        console.info("taylor-files: open a folder");
    }
    function back() { if (hi > 0) { hi--; go(hist[hi], true); } }
    function forward() { if (hi < hist.length - 1) { hi++; go(hist[hi], true); } }
    function up() { if (dir !== "/") { const was = dir; go(parentOf(dir)); pick = was; } }
    function open(it) {
        if (!it) return;
        if (it.dir) { go(it.path); return; }
        if (inTrash) { flash("Bring it back from the trash first"); return; }
        Quickshell.execDetached(["gio", "open", it.path]);
        console.info("taylor-files: open a file");
    }

    // ---------- the list ----------
    FolderListModel {
        id: fm
        folder: "file://" + root.dir
        showDirsFirst: true
        showDotAndDotDot: false
        showHidden: root.hidden
        sortCaseSensitive: false
        sortField: FolderListModel.Name
        onStatusChanged: if (status === FolderListModel.Ready) root.rebuild()
        onCountChanged: root.rebuild()
    }
    onSearchChanged: rebuild()
    function rebuild() {
        const out = [], q = search.trim().toLowerCase();
        for (let i = 0; i < fm.count; i++) {
            const n = fm.get(i, "fileName");
            if (q && n.toLowerCase().indexOf(q) < 0) continue;
            const d = fm.get(i, "fileIsDir");
            out.push({ name: n, path: fm.get(i, "filePath"), dir: d, size: d ? 0 : fm.get(i, "fileSize"), mod: fm.get(i, "fileModified"), ext: d ? "" : ext(n) });
        }
        items = out;
        // what was picked and is gone is no longer picked
        const s = {}; for (const it of out) if (sel[it.name]) s[it.name] = true;
        if (pick && pick.indexOf("/") >= 0 && parentOf(pick) === dir) { const n = baseName(pick); if (out.some((x) => x.name === n)) { s[n] = true; anchorName = n; } }
        if (pick && fm.status === FolderListModel.Ready) pick = "";
        setSel(s);
    }
    readonly property real totalSize: { let t = 0; for (const it of items) t += it.size; return t; }
    readonly property var picked: items.filter((it) => sel[it.name])
    function setSel(s) { sel = s; }
    function clickPick(it, mods) {
        if (mods & Qt.ControlModifier) { const s = Object.assign({}, sel); if (s[it.name]) delete s[it.name]; else s[it.name] = true; setSel(s); anchorName = it.name; return; }
        if ((mods & Qt.ShiftModifier) && anchorName) {
            const a = items.findIndex((x) => x.name === anchorName), b = items.findIndex((x) => x.name === it.name);
            if (a >= 0 && b >= 0) { const s = {}; for (let i = Math.min(a, b); i <= Math.max(a, b); i++) s[items[i].name] = true; setSel(s); return; }
        }
        const s = {}; s[it.name] = true; setSel(s); anchorName = it.name;
    }
    function pickAll() { const s = {}; for (const it of items) s[it.name] = true; setSel(s); }
    function step(d) {
        if (!items.length) return;
        let i = items.findIndex((x) => x.name === anchorName);
        i = i < 0 ? 0 : Math.max(0, Math.min(items.length - 1, i + d));
        const s = {}; s[items[i].name] = true; setSel(s); anchorName = items[i].name;
        (view === "grid" ? grid : list).positionViewAtIndex(i, GridView.Contain);
    }

    // ---------- doing things to files ----------
    function flash(t) { note = t; noteT.restart(); }
    Timer { id: noteT; interval: 2200; onTriggered: root.note = "" }
    function copyPicked(cut) {
        const ps = picked.map((it) => it.path);
        if (!ps.length) return;
        clip = { paths: ps, cut: cut };
        // other apps can paste them too (a file list, as Files apps put it)
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy --type text/uri-list", "sh", ps.map((p) => "file://" + encodeURI(p)).join("\r\n") + "\r\n"]);
        flash((cut ? "Cut " : "Copied ") + (ps.length === 1 ? "1 item" : ps.length + " items"));
    }
    // copy (or move) these paths into a folder; a name already there gets " (copy)", " (copy 2)" ...
    readonly property string pasteScript: 'mode="$1"; dest="$2"; shift 2; for s in "$@"; do b=$(basename -- "$s"); t="$dest/$b"; ' +
        'if [ "$mode" = move ] && [ "$(dirname -- "$s")" = "$dest" ]; then continue; fi; ' +
        'if [ -e "$t" ]; then stem="$b"; ex=""; case "$b" in ?*.*) stem="${b%.*}"; ex=".${b##*.}";; esac; [ -d "$s" ] && { stem="$b"; ex=""; }; ' +
        't="$dest/$stem (copy)$ex"; n=2; while [ -e "$t" ]; do t="$dest/$stem (copy $n)$ex"; n=$((n+1)); done; fi; ' +
        'if [ "$mode" = move ]; then mv -n -- "$s" "$t"; else cp -a -- "$s" "$t"; fi; done'
    function putHere(paths, move) {
        if (!paths.length) return;
        if (inTrash) { flash("Things can't be put into the trash this way"); return; }
        for (const p of paths) if (dir === p || dir.indexOf(p + "/") === 0) { flash("A folder can't go inside itself"); return; }
        Quickshell.execDetached(["sh", "-c", pasteScript, "sh", move ? "move" : "copy", dir].concat(paths));
        flash((move ? "Moved " : "Copied ") + (paths.length === 1 ? "1 item" : paths.length + " items") + " here");
        console.info("taylor-files: " + (move ? "move" : "copy") + " " + paths.length);
    }
    function paste() {
        if (clip.paths.length) { putHere(clip.paths, clip.cut); if (clip.cut) clip = { paths: [], cut: false }; return; }
        pasteIn.running = true;            // files copied in another app
    }
    Process {
        id: pasteIn
        command: ["sh", "-c", "wl-paste --no-newline --type text/uri-list 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const ps = this.text.split(/\r?\n/).filter((u) => /^file:\/\//.test(u)).map((u) => decodeURIComponent(u.replace(/^file:\/\//, "")));
                if (ps.length) root.putHere(ps, false); else root.flash("Nothing to paste");
            }
        }
    }
    function trash() {
        const ps = picked.map((it) => it.path);
        if (!ps.length) return;
        if (inTrash) { flash("Already in the trash"); return; }
        Quickshell.execDetached(["gio", "trash", "--"].concat(ps));
        flash((ps.length === 1 ? "1 item" : ps.length + " items") + " moved to the trash");
        console.info("taylor-files: trash " + ps.length);
    }
    function restore() {
        const ns = picked.map((it) => "trash:///" + encodeURIComponent(it.name));
        if (!ns.length) return;
        Quickshell.execDetached(["gio", "trash", "--restore", "--"].concat(ns));
        flash("Put back where " + (ns.length === 1 ? "it was" : "they were"));
    }
    function emptyTrash() { Quickshell.execDetached(["gio", "trash", "--empty"]); flash("The trash is empty"); }
    // the bottom line asks for a name: "rename" or "folder"
    property string asking: ""
    function askName(what) {
        if (inTrash) return;
        if (what === "rename" && picked.length !== 1) return;
        asking = what;
        nameBox.text = what === "rename" ? picked[0].name : "New folder";
        nameBox.forceActiveFocus();
        const n = nameBox.text, dot = what === "rename" && !picked[0].dir ? n.lastIndexOf(".") : -1;
        nameBox.select(0, dot > 0 ? dot : n.length);
    }
    function answer() {
        const n = nameBox.text.trim();
        const what = asking; asking = ""; content.forceActiveFocus();
        if (!n || n.indexOf("/") >= 0 || n === "." || n === "..") { if (n) flash("A name can't have / in it"); return; }
        if (items.some((x) => x.name === n) && !(what === "rename" && picked.length && picked[0].name === n)) { flash("There's already something called " + n); return; }
        if (what === "rename") {
            if (picked[0].name === n) return;
            Quickshell.execDetached(["mv", "-n", "--", picked[0].path, dir + "/" + n]);
            pick = dir + "/" + n;
        } else {
            Quickshell.execDetached(["mkdir", "--", dir + "/" + n]);
            pick = dir + "/" + n;
        }
        console.info("taylor-files: " + what);
    }
    function terminalHere() { Quickshell.execDetached(["kitty", "--directory", dir]); }
    function copyPath() {
        const p = picked.length === 1 ? picked[0].path : dir;
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", p]);
        flash("Copied its address");
    }

    // ---------- places and drives ----------
    readonly property var placeList: [
        { id: "home", name: "Home", path: home, icon: "user-home" },
        { id: "desktop", name: "Desktop", path: home + "/Desktop", icon: "user-desktop" },
        { id: "documents", name: "Documents", path: home + "/Documents", icon: "folder-documents" },
        { id: "downloads", name: "Downloads", path: home + "/Downloads", icon: "folder-downloads" },
        { id: "music", name: "Music", path: home + "/Music", icon: "folder-music" },
        { id: "pictures", name: "Pictures", path: home + "/Pictures", icon: "folder-pictures" },
        { id: "videos", name: "Videos", path: home + "/Videos", icon: "folder-videos" },
        { id: "projects", name: "Projects", path: home + "/Projects", icon: "folder-development" },
        { id: "trash", name: "Trash", path: trashDir, icon: "user-trash" }
    ]
    property var have: ({})              // which places exist
    property var drives: []              // {name, path, size, used}
    Process {
        id: look
        running: true
        command: ["sh", "-c", 'for p in "$@"; do [ -d "$p" ] && echo "PLACE $p"; done; ' +
                 'df -B1 --output=source,size,used,target "$HOME" /var/mnt/* /run/media/"$(id -un)"/* 2>/dev/null | tail -n +2 | awk \'!seen[$1]++\' | sed "s/^ */DRIVE /"',
                 "sh"].concat(root.placeList.map((p) => p.path))
        stdout: StdioCollector {
            onStreamFinished: {
                const h = {}, d = [];
                for (const l of this.text.split("\n")) {
                    let m = /^PLACE (.+)$/.exec(l);
                    if (m) { h[m[1]] = true; continue; }
                    m = /^DRIVE\s+\S+\s+(\d+)\s+(\d+)\s+(.+)$/.exec(l);     // source size used where; one line per disk (the first, her home's, wins)
                    if (!m) continue;
                    const size = Number(m[1]), used = Number(m[2]), where = m[3];
                    if (size <= 0 || d.some((x) => x.path === where)) continue;
                    const internal = d.length === 0;          // the first line is the disk her home is on
                    d.push({ name: internal ? "Internal" : root.baseName(where).replace(/^./, (c) => c.toUpperCase()), path: internal ? root.home : where, size: size, used: used, internal: internal });
                }
                d.sort((a, b) => (b.internal ? 1 : 0) - (a.internal ? 1 : 0));
                h[root.trashDir] = true;
                root.have = h; root.drives = d;
            }
        }
    }
    Timer { interval: 30000; running: true; repeat: true; onTriggered: look.running = true }

    // ---------- the window ----------
    FloatingWindow {
        id: win
        title: root.title(root.dir) + " — Files"
        color: root.bg
        readonly property real maxW: (Quickshell.screens.length ? Quickshell.screens[0].width : 1920) * 0.9
        readonly property real maxH: (Quickshell.screens.length ? Quickshell.screens[0].height : 1080) * 0.9
        implicitWidth: Math.round(Math.min(maxW, 1180))
        implicitHeight: Math.round(Math.min(maxH, 720))
        visible: true
        onVisibleChanged: if (!visible) Qt.quit()

        Item {
            id: whole
            anchors.fill: parent

            // ---- left: places and drives ----
            Rectangle {
                id: sideBar
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: 218
                color: root.side
                Rectangle { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: 1; color: root.line }
                Flickable {
                    anchors { fill: parent; topMargin: 18; bottomMargin: 12 }
                    contentHeight: sideCol.implicitHeight
                    clip: true
                    Column {
                        id: sideCol
                        width: parent.width
                        spacing: 2
                        Text { text: "PLACES"; color: root.muted; font { family: root.sans; pixelSize: 11; letterSpacing: 1.4; weight: Font.DemiBold } leftPadding: 22; bottomPadding: 6 }
                        Repeater {
                            model: root.placeList.filter((p) => p.id !== "trash" && root.have[p.path])
                            delegate: SideItem { rt: root; required property var modelData; objectName: "place-" + modelData.id; label: modelData.name; icon: modelData.icon; target: modelData.path }
                        }
                        Item { width: 1; height: 14 }
                        Text { visible: root.drives.length > 0; text: "DRIVES"; color: root.muted; font { family: root.sans; pixelSize: 11; letterSpacing: 1.4; weight: Font.DemiBold } leftPadding: 22; bottomPadding: 6 }
                        Repeater {
                            model: root.drives
                            delegate: Item {
                                required property var modelData
                                objectName: "drive-" + modelData.name.toLowerCase()
                                width: sideCol.width; height: 58
                                readonly property bool here: root.dir === modelData.path
                                Rectangle { anchors { fill: parent; leftMargin: 10; rightMargin: 10 } radius: 9; color: parent.here ? root.selC : (dma.containsMouse ? root.chip : "transparent") }
                                Text { x: 22; y: 9; text: modelData.name; color: root.text; font { family: root.sans; pixelSize: 14; weight: Font.Medium } }
                                Row {
                                    x: 22; y: 31; spacing: 3
                                    readonly property int n: 16
                                    readonly property int on: Math.round(n * modelData.used / Math.max(1, modelData.size))
                                    Repeater { model: parent.n; delegate: Rectangle { required property int index; width: 5; height: 5; radius: 2.5; color: index < parent.on ? (parent.on / parent.n > 0.9 ? "#D9826B" : root.accent) : Qt.rgba(1, 1, 1, 0.14) } }
                                }
                                Text { x: 22; y: 40; text: root.gb(modelData.used) + " of " + root.gb(modelData.size) + " GB"; color: root.muted; font { family: root.sans; pixelSize: 11 } }
                                MouseArea { id: dma; anchors.fill: parent; hoverEnabled: true; onClicked: root.go(modelData.path) }
                            }
                        }
                        Item { width: 1; height: 14 }
                        SideItem { rt: root; objectName: "place-trash"; label: "Trash"; icon: "user-trash"; target: root.trashDir }
                    }
                }
            }

            // ---- top: back / forward, the path, search, grid or list ----
            Item {
                id: topBar
                anchors { left: sideBar.right; right: parent.right; top: parent.top }
                height: 58
                Row {
                    id: navs
                    x: 14; anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    NavButton { rt: root; objectName: "btn-back"; glyph: "back"; enabled: root.hi > 0; onHit: root.back() }
                    NavButton { rt: root; objectName: "btn-forward"; glyph: "forward"; enabled: root.hi < root.hist.length - 1; onHit: root.forward() }
                    NavButton { rt: root; objectName: "btn-up"; glyph: "up"; enabled: root.dir !== "/"; onHit: root.up() }
                }
                // the path: each part goes there
                Flickable {
                    id: crumbsF
                    anchors { left: navs.right; leftMargin: 12; right: searchWrap.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    height: 30
                    clip: true
                    contentWidth: crumbs.implicitWidth
                    contentX: Math.max(0, contentWidth - width)
                    interactive: contentWidth > width
                    Row {
                        id: crumbs
                        height: parent.height
                        readonly property var parts: {
                            const out = [];
                            let p = root.dir, base = "/";
                            if (root.dir === root.trashDir) return [{ name: "Trash", path: root.trashDir }];
                            if (p === root.home || p.indexOf(root.home + "/") === 0) { out.push({ name: "Home", path: root.home }); base = root.home; p = p.slice(root.home.length); }
                            else out.push({ name: "Computer", path: "/" });
                            let acc = base === "/" ? "" : base;
                            for (const s of p.split("/").filter((x) => x)) { acc += "/" + s; out.push({ name: s, path: acc }); }
                            return out;
                        }
                        Repeater {
                            model: crumbs.parts
                            delegate: Row {
                                required property var modelData
                                required property int index
                                height: crumbs.height
                                Text { visible: index > 0; text: "›"; color: root.muted; font { family: root.sans; pixelSize: 15 } anchors.verticalCenter: parent.verticalCenter; rightPadding: 4; leftPadding: 4 }
                                Rectangle {
                                    objectName: "crumb-" + index
                                    height: 28; width: ct.implicitWidth + 16; radius: 7
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: cma.containsMouse ? root.chip : "transparent"
                                    Text { id: ct; anchors.centerIn: parent; text: modelData.name; color: index === crumbs.parts.length - 1 ? root.text : root.text2; font { family: root.sans; pixelSize: 14; weight: index === crumbs.parts.length - 1 ? Font.DemiBold : Font.Normal } }
                                    MouseArea { id: cma; anchors.fill: parent; hoverEnabled: true; onClicked: root.go(modelData.path) }
                                }
                            }
                        }
                    }
                }
                // search the folder
                Rectangle {
                    id: searchWrap
                    objectName: "search"
                    anchors { right: viewSwitch.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    width: Math.min(300, Math.max(180, topBar.width * 0.28)); height: 32; radius: 9
                    color: root.chip
                    border.width: 1; border.color: searchBox.activeFocus ? Qt.rgba(79 / 255, 179 / 255, 134 / 255, 0.6) : root.line
                    Canvas {
                        x: 10; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14
                        onPaint: { const g = getContext("2d"); g.reset(); g.strokeStyle = String(root.muted); g.lineWidth = 1.6; g.beginPath(); g.arc(6, 6, 4.5, 0, Math.PI * 2); g.stroke(); g.beginPath(); g.moveTo(9.4, 9.4); g.lineTo(13, 13); g.stroke(); }
                    }
                    TextInput {
                        id: searchBox
                        anchors { left: parent.left; leftMargin: 32; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        color: root.text; selectionColor: root.accent; selectedTextColor: "#06140D"
                        font { family: root.sans; pixelSize: 14 }
                        clip: true
                        onTextChanged: root.search = text
                        Keys.onEscapePressed: { text = ""; content.forceActiveFocus(); }
                        Keys.onReturnPressed: { content.forceActiveFocus(); if (root.items.length) { const s = {}; s[root.items[0].name] = true; root.setSel(s); root.anchorName = root.items[0].name; } }
                        Keys.onDownPressed: content.forceActiveFocus()
                        Text { anchors.verticalCenter: parent.verticalCenter; visible: !parent.text; text: root.inTrash ? "Search the trash" : "Search " + root.title(root.dir); color: root.muted; font: parent.font; elide: Text.ElideRight; width: parent.width }
                    }
                }
                // Grid / List
                Rectangle {
                    id: viewSwitch
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    width: 132; height: 32; radius: 9; color: root.chip
                    Row {
                        anchors.fill: parent; anchors.margins: 3
                        Repeater {
                            model: [{ id: "grid", name: "Grid" }, { id: "list", name: "List" }]
                            delegate: Rectangle {
                                required property var modelData
                                objectName: "view-" + modelData.id
                                width: 63; height: 26; radius: 7
                                color: root.view === modelData.id ? root.selC : "transparent"
                                Text { anchors.centerIn: parent; text: modelData.name; color: root.view === modelData.id ? root.soft : root.text2; font { family: root.sans; pixelSize: 13; weight: Font.Medium } }
                                MouseArea { anchors.fill: parent; onClicked: { root.view = modelData.id; content.forceActiveFocus(); } }
                            }
                        }
                    }
                }
                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: root.line }
            }

            // ---- the files ----
            Item {
                id: content
                objectName: "content"
                anchors { left: sideBar.right; right: parent.right; top: topBar.bottom; bottom: foot.top }
                focus: true
                clip: true
                Component.onCompleted: forceActiveFocus()

                Keys.onPressed: (e) => {
                    const c = e.modifiers & Qt.ControlModifier, a = e.modifiers & Qt.AltModifier, sh = e.modifiers & Qt.ShiftModifier;
                    if (c && e.key === Qt.Key_C) root.copyPicked(false);
                    else if (c && e.key === Qt.Key_X) root.copyPicked(true);
                    else if (c && e.key === Qt.Key_V) root.paste();
                    else if (c && e.key === Qt.Key_A) root.pickAll();
                    else if (c && e.key === Qt.Key_H) { root.hidden = !root.hidden; root.flash(root.hidden ? "Showing hidden files" : "Hiding hidden files"); }
                    else if (c && e.key === Qt.Key_F) searchBox.forceActiveFocus();
                    else if (c && sh && e.key === Qt.Key_N) root.askName("folder");
                    else if (c && e.key === Qt.Key_L) root.copyPath();
                    else if (a && e.key === Qt.Key_Left) root.back();
                    else if (a && e.key === Qt.Key_Right) root.forward();
                    else if (a && e.key === Qt.Key_Up) root.up();
                    else if (e.key === Qt.Key_Backspace) root.up();
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (root.picked.length === 1) root.open(root.picked[0]); else for (const it of root.picked) if (!it.dir) root.open(it); }
                    else if (e.key === Qt.Key_Delete) root.trash();
                    else if (e.key === Qt.Key_F2) root.askName("rename");
                    else if (e.key === Qt.Key_Escape) { if (menu.visible) menu.visible = false; else if (root.search) { searchBox.text = ""; } else root.setSel({}); }
                    else if (e.key === Qt.Key_Right) root.step(1);
                    else if (e.key === Qt.Key_Left) root.step(-1);
                    else if (e.key === Qt.Key_Down) root.step(root.view === "grid" ? Math.max(1, Math.floor(grid.width / grid.cellWidth)) : 1);
                    else if (e.key === Qt.Key_Up) root.step(root.view === "grid" ? -Math.max(1, Math.floor(grid.width / grid.cellWidth)) : -1);
                    else if (!c && !a && e.text && e.text.length === 1 && e.text > " ") { searchBox.forceActiveFocus(); searchBox.text += e.text; }
                    else return;
                    e.accepted = true;
                }

                // a click on nothing clears the picks; a right click on nothing gives the folder's menu
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.BackButton | Qt.ForwardButton
                    onPressed: (m) => {
                        content.forceActiveFocus();
                        if (m.button === Qt.BackButton) { root.back(); return; }
                        if (m.button === Qt.ForwardButton) { root.forward(); return; }
                        if (!(m.modifiers & Qt.ControlModifier)) root.setSel({});
                        if (m.button === Qt.RightButton) menu.openAt(m.x + content.x, m.y + content.y, false);
                    }
                }

                // files dropped from another app (or another Files window) are copied here
                DropArea {
                    anchors.fill: parent
                    keys: ["text/uri-list"]
                    onDropped: (d) => {
                        if (d.source && d.source.fromHere) return;     // from this window: nothing to do
                        const ps = (d.urls || []).map((u) => String(u)).filter((u) => /^file:\/\//.test(u)).map((u) => decodeURIComponent(u.replace(/^file:\/\//, "")));
                        if (ps.length) root.putHere(ps, false);
                        d.accept(Qt.CopyAction);
                    }
                }

                GridView {
                    id: grid
                    visible: root.view === "grid"
                    anchors { fill: parent; leftMargin: 14; rightMargin: 6; topMargin: 12 }
                    cellWidth: 128; cellHeight: 132
                    model: root.items
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: Tile { rt: root; required property var modelData; required property int index; it: modelData; asList: false; width: grid.cellWidth - 8; height: grid.cellHeight - 8 }
                }
                ListView {
                    id: list
                    visible: root.view === "list"
                    anchors { fill: parent; topMargin: 34 }
                    model: root.items
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: Tile { rt: root; required property var modelData; required property int index; it: modelData; asList: true; width: list.width; height: 36 }
                }
                // the list's column names
                Item {
                    visible: root.view === "list"
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    height: 34
                    Text { x: 54; anchors.verticalCenter: parent.verticalCenter; text: "Name"; color: root.muted; font { family: root.sans; pixelSize: 12; weight: Font.DemiBold } }
                    Text { x: parent.width * 0.55; anchors.verticalCenter: parent.verticalCenter; text: "Kind"; color: root.muted; font { family: root.sans; pixelSize: 12; weight: Font.DemiBold } }
                    Text { x: parent.width * 0.7; anchors.verticalCenter: parent.verticalCenter; text: "Size"; color: root.muted; font { family: root.sans; pixelSize: 12; weight: Font.DemiBold } }
                    Text { x: parent.width * 0.8; anchors.verticalCenter: parent.verticalCenter; text: "Changed"; color: root.muted; font { family: root.sans; pixelSize: 12; weight: Font.DemiBold } }
                    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 14; rightMargin: 14 } height: 1; color: root.line }
                }
                Text {
                    anchors.centerIn: parent
                    visible: fm.status === FolderListModel.Ready && root.items.length === 0
                    text: root.search ? "Nothing here is called “" + root.search + "”" : (root.inTrash ? "The trash is empty" : "This folder is empty")
                    color: root.muted; font { family: root.sans; pixelSize: 15 }
                }
            }

            // ---- bottom: N items · size, or the name being asked for ----
            Item {
                id: foot
                anchors { left: sideBar.right; right: parent.right; bottom: parent.bottom }
                height: 40
                Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; color: root.line }
                Text {
                    objectName: "footer"
                    visible: !root.asking
                    x: 18; anchors.verticalCenter: parent.verticalCenter
                    text: {
                        const n = root.items.length, p = root.picked;
                        let t = (n === 1 ? "1 item" : n + " items") + (root.totalSize > 0 ? " · " + root.human(root.totalSize) : "");
                        if (p.length) { let s = 0; for (const it of p) s += it.size; t += "   —   " + p.length + " picked" + (s > 0 ? " · " + root.human(s) : ""); }
                        return t;
                    }
                    color: root.muted; font { family: root.sans; pixelSize: 13 }
                }
                Text {
                    visible: !!root.note && !root.asking
                    anchors { right: trashActs.visible ? trashActs.left : parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                    text: root.note; color: root.soft; font { family: root.sans; pixelSize: 13; weight: Font.Medium }
                }
                Row {
                    id: trashActs
                    visible: root.inTrash && !root.asking
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    spacing: 8
                    FootButton { rt: root; objectName: "btn-restore"; label: "Put back"; enabled: root.picked.length > 0; onHit: root.restore() }
                    FootButton { rt: root; objectName: "btn-empty"; label: "Empty the trash"; enabled: root.items.length > 0; onHit: root.emptyTrash() }
                }
                Row {
                    visible: !!root.asking
                    x: 18; anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Text { anchors.verticalCenter: parent.verticalCenter; text: root.asking === "rename" ? "New name" : "Folder name"; color: root.muted; font { family: root.sans; pixelSize: 13 } }
                    Rectangle {
                        width: 320; height: 28; radius: 7; color: root.chip; border.width: 1; border.color: Qt.rgba(79 / 255, 179 / 255, 134 / 255, 0.6)
                        TextInput {
                            id: nameBox
                            objectName: "namebox"
                            anchors { fill: parent; leftMargin: 9; rightMargin: 9 }
                            verticalAlignment: TextInput.AlignVCenter
                            color: root.text; selectionColor: root.accent; selectedTextColor: "#06140D"
                            font { family: root.sans; pixelSize: 13 }
                            clip: true
                            Keys.onReturnPressed: root.answer()
                            Keys.onEnterPressed: root.answer()
                            Keys.onEscapePressed: { root.asking = ""; content.forceActiveFocus(); }
                            onActiveFocusChanged: if (!activeFocus && root.asking) root.asking = ""
                        }
                    }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Enter to keep it, Esc to leave it"; color: root.muted; font { family: root.sans; pixelSize: 12 } }
                }
            }

            // ---- the right-click menu ----
            Rectangle {
                id: menu
                objectName: "menu"
                visible: false
                z: 10
                width: 220; height: menuCol.implicitHeight + 12; radius: 11
                color: "#171918"; border.width: 1; border.color: root.line
                property bool onItems: false
                function openAt(x, y, onItems) {
                    menu.onItems = onItems;
                    menu.x = Math.min(x, whole.width - width - 8);
                    menu.y = Math.min(y, whole.height - (menuCol.implicitHeight + 12) - 8);
                    menu.visible = true;
                }
                readonly property var entries: {
                    const one = root.picked.length === 1, any = root.picked.length > 0;
                    if (root.inTrash) return onItems ? [{ id: "restore", t: "Put back" }] : [{ id: "empty", t: "Empty the trash" }];
                    if (onItems) return [
                        { id: "open", t: one && root.picked[0].dir ? "Open" : "Open" + (one ? "" : " them") },
                        { id: "copy", t: "Copy" }, { id: "cut", t: "Cut" },
                        { id: "rename", t: "Rename", off: !one },
                        { id: "path", t: "Copy its address", off: !one },
                        { id: "trash", t: "Move to the trash", warn: true }
                    ];
                    return [
                        { id: "paste", t: "Paste" },
                        { id: "folder", t: "New folder" },
                        { id: "terminal", t: "Open a terminal here" },
                        { id: "path", t: "Copy this folder's address" },
                        { id: "hidden", t: root.hidden ? "Hide hidden files" : "Show hidden files" }
                    ];
                }
                function act(id) {
                    menu.visible = false; content.forceActiveFocus();
                    if (id === "open") { for (const it of root.picked) root.open(it); }
                    else if (id === "copy") root.copyPicked(false);
                    else if (id === "cut") root.copyPicked(true);
                    else if (id === "rename") root.askName("rename");
                    else if (id === "path") root.copyPath();
                    else if (id === "trash") root.trash();
                    else if (id === "paste") root.paste();
                    else if (id === "folder") root.askName("folder");
                    else if (id === "terminal") root.terminalHere();
                    else if (id === "hidden") root.hidden = !root.hidden;
                    else if (id === "restore") root.restore();
                    else if (id === "empty") root.emptyTrash();
                }
                Column {
                    id: menuCol
                    x: 6; y: 6; width: parent.width - 12
                    Repeater {
                        model: menu.entries
                        delegate: Rectangle {
                            required property var modelData
                            objectName: "menu-" + modelData.id
                            width: menuCol.width; height: 32; radius: 7
                            color: mma.containsMouse && !modelData.off ? root.chip : "transparent"
                            Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: modelData.off ? Qt.rgba(1, 1, 1, 0.3) : (modelData.warn ? "#E79C88" : root.text); font { family: root.sans; pixelSize: 13 } }
                            MouseArea { id: mma; anchors.fill: parent; hoverEnabled: true; onClicked: if (!modelData.off) menu.act(modelData.id) }
                        }
                    }
                }
            }
            // a click anywhere else closes the menu
            MouseArea {
                anchors.fill: parent
                visible: menu.visible
                z: 9
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: menu.visible = false
            }
        }
    }

    // ---------- pieces ----------
    component SideItem: Item {
        property var rt: null
        id: si
        property string label
        property string icon
        property string target
        readonly property bool here: rt.dir === target
        width: rt.sideW; height: 34
        Rectangle { anchors { fill: parent; leftMargin: 10; rightMargin: 10 } radius: 9; color: si.here ? rt.selC : (sma.containsMouse ? rt.chip : "transparent") }
        IconImage { x: 22; anchors.verticalCenter: parent.verticalCenter; implicitSize: 18; source: Quickshell.iconPath(si.icon, "folder"); opacity: si.here ? 1 : 0.85 }
        Text { x: 50; anchors.verticalCenter: parent.verticalCenter; text: si.label; color: si.here ? rt.soft : rt.text2; font { family: rt.sans; pixelSize: 14; weight: si.here ? Font.DemiBold : Font.Normal } }
        MouseArea { id: sma; anchors.fill: parent; hoverEnabled: true; onClicked: rt.go(si.target) }
        // files dropped on a place go there
        DropArea {
            anchors.fill: parent
            keys: ["text/uri-list"]
            onDropped: (d) => {
                const ps = (d.urls || []).map((u) => String(u)).filter((u) => /^file:\/\//.test(u)).map((u) => decodeURIComponent(u.replace(/^file:\/\//, "")));
                if (!ps.length || si.target === rt.trashDir) { if (ps.length) Quickshell.execDetached(["gio", "trash", "--"].concat(ps)); d.accept(Qt.MoveAction); return; }
                Quickshell.execDetached(["sh", "-c", rt.pasteScript, "sh", d.source && d.source.fromHere ? "move" : "copy", si.target].concat(ps));
                rt.flash((d.source && d.source.fromHere ? "Moved to " : "Copied to ") + si.label);
                d.accept(Qt.CopyAction);
            }
        }
    }

    component NavButton: Rectangle {
        property var rt: null
        id: nb
        property string glyph
        signal hit()
        width: 32; height: 32; radius: 8
        color: nma.containsMouse && enabled ? rt.chip : "transparent"
        opacity: enabled ? 1 : 0.35
        Canvas {
            anchors.centerIn: parent; width: 14; height: 14
            onPaint: {
                const g = getContext("2d"); g.reset(); g.strokeStyle = String(rt.text); g.lineWidth = 1.8; g.lineCap = "round"; g.lineJoin = "round"; g.beginPath();
                if (nb.glyph === "back") { g.moveTo(9, 2); g.lineTo(4, 7); g.lineTo(9, 12); }
                else if (nb.glyph === "forward") { g.moveTo(5, 2); g.lineTo(10, 7); g.lineTo(5, 12); }
                else { g.moveTo(2, 9); g.lineTo(7, 4); g.lineTo(12, 9); }
                g.stroke();
            }
        }
        MouseArea { id: nma; anchors.fill: parent; hoverEnabled: true; onClicked: if (nb.enabled) nb.hit() }
    }

    component FootButton: Rectangle {
        property var rt: null
        id: fb
        property string label
        signal hit()
        height: 28; width: ft.implicitWidth + 22; radius: 8
        color: fma.containsMouse && enabled ? Qt.rgba(1, 1, 1, 0.1) : rt.chip
        opacity: enabled ? 1 : 0.4
        Text { id: ft; anchors.centerIn: parent; text: fb.label; color: rt.text; font { family: rt.sans; pixelSize: 13; weight: Font.Medium } }
        MouseArea { id: fma; anchors.fill: parent; hoverEnabled: true; onClicked: if (fb.enabled) fb.hit() }
    }

    // a file or folder: a tile in the grid, a row in the list
    component Tile: Item {
        property var rt: null
        id: tile
        property var it
        property bool asList
        objectName: "item-" + (it ? it.name : "")
        readonly property bool picked: !!(it && rt.sel[it.name])
        readonly property bool pic: !!it && !it.dir && rt.kindOf(it.ext) === "picture" && it.size < 60e6
        property bool fromHere: true      // a drag that started here (the window's drop area ignores it)

        Rectangle {
            anchors.fill: parent
            anchors.margins: tile.asList ? 0 : 0
            anchors.leftMargin: tile.asList ? 10 : 0; anchors.rightMargin: tile.asList ? 10 : 0
            radius: 10
            color: tile.picked ? rt.selC : (tma.containsMouse ? rt.chip : "transparent")
            border.width: tile.picked ? 1 : 0; border.color: Qt.rgba(79 / 255, 179 / 255, 134 / 255, 0.45)
        }
        // the picture: a folder, a thumbnail, or a badge with the file's kind
        Item {
            id: art
            width: tile.asList ? 24 : 64; height: tile.asList ? 24 : 64
            x: tile.asList ? 22 : (tile.width - width) / 2
            y: tile.asList ? (tile.height - height) / 2 : 12
            // folder
            Item {
                visible: !!tile.it && tile.it.dir
                anchors.fill: parent
                Rectangle { x: parent.width * 0.06; y: parent.height * 0.14; width: parent.width * 0.42; height: parent.height * 0.2; radius: parent.width * 0.06; color: Qt.rgba(79 / 255, 179 / 255, 134 / 255, 0.75) }
                Rectangle { x: parent.width * 0.04; y: parent.height * 0.24; width: parent.width * 0.92; height: parent.height * 0.62; radius: parent.width * 0.08; color: rt.accent
                    Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: parent.height * 0.18; radius: parent.radius; color: Qt.rgba(1, 1, 1, 0.12) } }
            }
            // picture thumbnail
            ClippingRectangle {
                visible: tile.pic && thumb.status === Image.Ready
                anchors.fill: parent
                radius: tile.asList ? 4 : 8
                color: "transparent"
                Image { id: thumb; anchors.fill: parent; source: tile.pic ? "file://" + tile.it.path : ""; sourceSize.width: tile.asList ? 48 : 160; sourceSize.height: tile.asList ? 48 : 160; asynchronous: true; fillMode: Image.PreserveAspectCrop; cache: true; autoTransform: true }
            }
            // badge
            Rectangle {
                visible: !!tile.it && !tile.it.dir && !(tile.pic && thumb.status === Image.Ready)
                anchors { fill: parent; leftMargin: parent.width * 0.12; rightMargin: parent.width * 0.12 }
                radius: tile.asList ? 4 : 8
                color: Qt.rgba(1, 1, 1, 0.05)
                border.width: 1; border.color: tile.it ? rt.alpha(rt.kindColor(tile.it.ext), 0.55) : rt.line
                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: parent.height * 0.36; radius: parent.radius; color: tile.it ? rt.alpha(rt.kindColor(tile.it.ext), 0.22) : "transparent" }
                Text {
                    visible: !tile.asList
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: parent.height * 0.08 }
                    text: tile.it ? (tile.it.ext || "file").toUpperCase().slice(0, 4) : ""
                    color: tile.it ? rt.kindColor(tile.it.ext) : rt.muted
                    font { family: rt.sans; pixelSize: 11; weight: Font.Bold; letterSpacing: 0.6 }
                }
            }
        }
        Text {
            visible: !tile.asList
            anchors { top: art.bottom; topMargin: 8; horizontalCenter: parent.horizontalCenter }
            width: tile.width - 12
            horizontalAlignment: Text.AlignHCenter
            text: tile.it ? tile.it.name : ""
            color: tile.picked ? rt.text : rt.text2
            font { family: rt.sans; pixelSize: 13 }
            wrapMode: Text.WrapAnywhere; maximumLineCount: 2; elide: Text.ElideMiddle
        }
        Row {
            visible: tile.asList
            anchors.fill: parent
            Item { width: 54; height: 1 }
            Text { width: tile.width * 0.55 - 54 - 10; anchors.verticalCenter: parent.verticalCenter; text: tile.it ? tile.it.name : ""; color: rt.text; font { family: rt.sans; pixelSize: 13 } elide: Text.ElideMiddle }
        }
        Text { visible: tile.asList; x: tile.width * 0.55; anchors.verticalCenter: parent.verticalCenter; width: tile.width * 0.15 - 8; text: tile.it ? rt.kindWord(tile.it) : ""; color: rt.muted; font { family: rt.sans; pixelSize: 13 } elide: Text.ElideRight }
        Text { visible: tile.asList; x: tile.width * 0.7; anchors.verticalCenter: parent.verticalCenter; text: tile.it && !tile.it.dir ? rt.human(tile.it.size) : "—"; color: rt.muted; font { family: rt.sans; pixelSize: 13 } }
        Text { visible: tile.asList; x: tile.width * 0.8; anchors.verticalCenter: parent.verticalCenter; text: tile.it ? Qt.formatDateTime(tile.it.mod, "d MMM yyyy, h:mm ap") : ""; color: rt.muted; font { family: rt.sans; pixelSize: 13 } }

        // a drag carries the picked files (or this one) to another app, folder or place
        Item { id: dragDummy }
        Drag.active: tma.drag.active
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
        Drag.proposedAction: Qt.CopyAction
        Drag.mimeData: ({ "text/uri-list": (tile.picked ? rt.picked : (tile.it ? [tile.it] : [])).map((x) => "file://" + encodeURI(x.path)).join("\r\n") + "\r\n" })
        Drag.onDragStarted: console.info("taylor-files: drag started")

        MouseArea {
            id: tma
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            drag.target: dragDummy
            drag.threshold: 8
            onPressed: (m) => {
                rt.focusContent();
                if (m.button === Qt.RightButton) {
                    if (!tile.picked) rt.clickPick(tile.it, 0);
                    const p = tile.mapToItem(rt.wholeBox, m.x, m.y);
                    rt.menuBox.openAt(p.x, p.y, true);
                    return;
                }
                // one of several picked things: nothing changes until the button comes up without a drag. Pressing with Ctrl still held used to
                // unpick it right there, so dragging a Ctrl-picked group carried only the one file under the mouse (2026-12-27, her report)
                wasPicked = tile.picked;
                if (!wasPicked) rt.clickPick(tile.it, m.modifiers);
            }
            property bool wasPicked: false
            onClicked: (m) => { if (m.button === Qt.LeftButton && wasPicked && (rt.picked.length > 1 || (m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))) rt.clickPick(tile.it, m.modifiers); }
            onDoubleClicked: (m) => { if (m.button === Qt.LeftButton) rt.open(tile.it); }
        }
    }

    // ---------- for the tests ----------
    // quickshell ipc --pid <its pid> call files state | where NAME | place ID | go PATH
    IpcHandler {
        target: "files"
        function state(): string {
            return "dir=" + root.dir + " count=" + root.items.length + " picked=" + root.picked.map((x) => x.name).join("|") + " view=" + root.view +
                   " search=" + root.search + " hidden=" + root.hidden + " asking=" + root.asking + " menu=" + menu.visible + " note=" + root.note.replace(/ /g, "_") +
                   " drives=" + root.drives.map((d) => d.name + ":" + root.gb(d.used) + "/" + root.gb(d.size)).join(",") + " title=" + win.title.replace(/ /g, "_");
        }
        // the middle of a named item (a file, "place-…", "drive-…", "btn-…", "view-…", "crumb-N", "menu-…", "search") in the window
        function where(name: string): string {
            const want = name.indexOf("-") > 0 && /^(place|drive|btn|view|crumb|menu)-/.test(name) || name === "search" || name === "footer" ? name : "item-" + name;
            const found = root.findIn(whole, want);
            if (!found || !found.visible) return "none";
            const p = found.mapToItem(whole, found.width / 2, found.height / 2);
            return Math.round(p.x) + " " + Math.round(p.y);
        }
        function go(path: string): void { root.go(path); }
    }
    function findIn(item, name) {
        if (!item) return null;
        if (item.objectName === name && item.visible) return item;
        const kids = item.children || [];
        for (let i = 0; i < kids.length; i++) { const f = findIn(kids[i], name); if (f) return f; }
        // a GridView / ListView keeps its delegates in its contentItem
        if (item.contentItem && item.contentItem !== item) { const f = findIn(item.contentItem, name); if (f) return f; }
        return null;
    }
}
