# Her Files (her mockup, 2026-12-01 "this is what i envision"): folders open in it, and the everyday things work with the
# mouse and keys: open a folder, the path, back, Grid / List, search, copy and paste, rename, a new folder, the trash and
# putting back, a picture opening in her Viewer, the right-click menu, and the dock's Files.
. .github/vm/checks/lib.sh
expect files 25
W=1280; HH=800
FS='$(quickshell ipc --pid $(pgrep -n -f "quickshell -p /usr/share/taylor-os/files") call files state)'
FWIN="hyprctl -j clients | python3 -c 'import json,sys; c=[c for c in json.load(sys.stdin) if c[\"title\"].endswith(\" — Files\")]; print(\"FWIN\", *([c[0][\"at\"][0], c[0][\"at\"][1], c[0][\"size\"][0], c[0][\"size\"][1]] if c else [\"none\"]))'"
fwin() { tr -d '\r' < "out/$1.txt" | grep -oE 'FWIN -?[0-9]+ -?[0-9]+ [0-9]+ [0-9]+' | tail -1 | cut -d' ' -f2-; }
# where NAME is on the screen: the window's corner plus the app's own answer
pos() {
  vm "files-pos" "echo XY \$(quickshell ipc --pid \$(pgrep -n -f 'quickshell -p /usr/share/taylor-os/files') call files where '$1')" "$FWIN" >/dev/null
  local wx wy; read wx wy _ _ < <(fwin files-pos)
  local xy; xy=$(tr -d '\r' < out/files-pos.txt | grep -oE 'XY -?[0-9]+ -?[0-9]+' | tail -1 | cut -d' ' -f2-)
  [ -n "$xy" ] && [ -n "$wx" ] && echo "$((wx + ${xy% *})) $((wy + ${xy#* }))"
}
click() { local p; p=$(pos "$1"); [ -n "$p" ] && $V click ${p% *} ${p#* } $W $HH; sleep "${2:-1.2}"; }
dclick() { local p; p=$(pos "$1"); [ -n "$p" ] && $V dclick ${p% *} ${p#* } $W $HH; sleep "${2:-2}"; }

vm files-start \
  "$WH" \
  "rm -rf ~/ftest; mkdir -p ~/ftest/Docs ~/ftest/Pics && cd ~/ftest && printf hello > notes.txt && printf '%%PDF-1.4' > report.pdf && ffmpeg -v error -y -f lavfi -i testsrc2=s=640x400 -frames:v 1 one.png && gio trash --empty; ls" \
  "$(ok 'folders open in her Files by default' "xdg-mime query default inode/directory | grep -qx taylor-files.desktop")" \
  "export WAYLAND_DISPLAY=\$(cd \"\$XDG_RUNTIME_DIR\" && ls wayland-? 2>/dev/null | head -1); (setsid xdg-open ~/ftest >/dev/null 2>&1 &); sleep 5" \
  "$(ok 'a folder opens in the Files window (not a terminal)' "$FWIN | grep -q 'FWIN [0-9]' && ! pgrep -u tester -x kitty >/dev/null")" \
  "$(ok '...showing that folder, its 5 things, and the drives' "echo $FS | grep -q 'dir=/home/tester/ftest ' && echo $FS | grep -q 'count=5 ' && echo $FS | grep -q 'drives=Internal:' && ! echo $FS | grep -q 'drives=.*,Var:'")" \
  "$FWIN" "echo $FS"
s=$(screen files-start); [ -n "$s" ] && { W=${s% *}; HH=${s#* }; }
vm files-tray "$(ok 'the clock and tray step away from its corner (it is maximised)' "sleep 1; hyprctl layers | grep -q 'namespace: taylor-dock' && ! hyprctl layers | grep -q 'namespace: taylor-tray'")" "hyprctl layers | grep -o 'namespace: [a-z-]*'"
shot files-1-grid

dclick Docs
vm files-into "$(ok 'a double click on a folder opens it' "echo $FS | grep -q 'dir=/home/tester/ftest/Docs '")" "echo $FS"
click crumb-0
vm files-crumb "$(ok 'the first part of the path goes home' "echo $FS | grep -q 'dir=/home/tester '")" "echo $FS"
click btn-back; click btn-back
vm files-back "$(ok 'back goes back' "echo $FS | grep -q 'dir=/home/tester/ftest '")" "echo $FS"
click view-list
vm files-list "$(ok 'List shows them as a list' "echo $FS | grep -q 'view=list'")" "echo $FS"
shot files-2-list
click view-grid
click footer
$V type rep; sleep 1.2
vm files-search "$(ok 'typing searches the folder' "echo $FS | grep -q 'search=rep ' && echo $FS | grep -q 'count=1 '")" "echo $FS"
$V key esc; sleep 1
vm files-search-off "$(ok 'Esc clears the search' "echo $FS | grep -q 'search= ' && echo $FS | grep -q 'count=5 '")" "echo $FS"

click notes.txt
$V key ctrl-c; sleep 0.8; $V key ctrl-v; sleep 2
vm files-paste "$(ok 'Ctrl+C then Ctrl+V makes a copy beside it' "[ -f ~/ftest/'notes (copy).txt' ] && [ \"\$(cat ~/ftest/'notes (copy).txt')\" = hello ]")" "ls ~/ftest"
click notes.txt
$V key f2; sleep 1; $V type renamed; $V key ret; sleep 2
vm files-rename "$(ok 'F2 renames it (the name, not its .txt)' "[ -f ~/ftest/renamed.txt ] && [ ! -e ~/ftest/notes.txt ]")" "ls ~/ftest; echo $FS"
$V key ctrl-shift-n; sleep 1; $V key ret; sleep 2
vm files-folder "$(ok 'Ctrl+Shift+N makes a new folder' "[ -d ~/ftest/'New folder' ]")" "ls ~/ftest"
click report.pdf
$V key delete; sleep 2
vm files-trash "$(ok 'Delete moves it to the trash' "[ ! -e ~/ftest/report.pdf ] && gio trash --list | grep -q report.pdf")" "gio trash --list; ls ~/ftest"
click place-trash
vm files-in-trash "$(ok 'the Trash place shows it' "echo $FS | grep -q 'dir=/home/tester/.local/share/Trash/files ' && echo $FS | grep -q 'count=1 '")" "echo $FS"
shot files-3-trash
click report.pdf
click btn-restore 2.5
vm files-restore "$(ok 'Put back brings it back where it was' "[ -f ~/ftest/report.pdf ] && ! gio trash --list | grep -q report.pdf")" "ls ~/ftest; gio trash --list"
vm files-go "quickshell ipc --pid \$(pgrep -n -f 'quickshell -p /usr/share/taylor-os/files') call files go /home/tester/ftest; sleep 1"
dclick one.png 4
vm files-viewer "$(ok 'a double click on a picture opens it in her Viewer' "hyprctl clients | grep -q 'one.png — Viewer'")" "hyprctl clients | grep -E 'title:' | head"
vm files-viewer-close "pkill -f '[q]uickshell -p /usr/share/taylor-os/viewer'; sleep 1"
# a right click on a file: its menu; "Copy its address" copies the file's address
click footer 0.6
p=$(pos renamed.txt); [ -n "$p" ] && $V rclick ${p% *} ${p#* } $W $HH; sleep 1
vm files-menu "$(ok 'a right click on a file gives its menu' "echo $FS | grep -q 'menu=true' && echo $FS | grep -q 'picked=renamed.txt '")" "echo $FS"
click menu-path 1.2
vm files-menu-act "$(ok '...and Copy its address copies the file s address' "export WAYLAND_DISPLAY=\$(cd \"\$XDG_RUNTIME_DIR\" && ls wayland-? | head -1); [ \"\$(wl-paste --no-newline 2>/dev/null)\" = /home/tester/ftest/renamed.txt ] && echo $FS | grep -q 'menu=false'")" "wl-paste --no-newline; echo; echo $FS"
# several picked things travel together (her report 2026-12-27), into another program: with Ctrl let go, and with Ctrl still held as the drag starts
DROPQML=$(printf '%s' 'import Quickshell
import Quickshell.Wayland
import QtQuick
PanelWindow {
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "filesdrop"
    anchors { right: true; bottom: true }
    implicitWidth: 260; implicitHeight: 220
    color: "#203040"
    DropArea { anchors.fill: parent; onDropped: (d) => { d.acceptProposedAction(); Quickshell.execDetached(["sh", "-c", "printf %s \"$1\" > /tmp/fdrop.txt", "sh", d.urls.length + " " + d.urls.join(" ")]); } }
}' | base64 -w0)
# (the test's own shell is not inside her desktop: without WAYLAND_DISPLAY the target never opened, 2026-12-29)
vm files-drop-target "export WAYLAND_DISPLAY=\$(cd \"\$XDG_RUNTIME_DIR\" && ls wayland-? 2>/dev/null | head -1); mkdir -p /tmp/fdrop; echo $DROPQML | base64 -d > /tmp/fdrop/shell.qml; rm -f /tmp/fdrop.txt; (setsid quickshell -p /tmp/fdrop >/tmp/fdrop.log 2>&1 &); sleep 4" "$(ok 'the program the files are dropped on is open' "hyprctl layers | grep -q filesdrop")"
ctrlclick() { local p; p=$(pos "$1"); [ -n "$p" ] && $V drag $p $p $W $HH ctrl; sleep 0.8; }
dropit() { local p; p=$(pos "$1"); [ -n "$p" ] && $V drag $p $((W - 130)) $((HH - 110)) $W $HH $2; sleep 1.5; }
BOTH='grep -q "^2 " /tmp/fdrop.txt && grep -q renamed.txt /tmp/fdrop.txt && grep -q report.pdf /tmp/fdrop.txt'
click renamed.txt; ctrlclick report.pdf
vm files-pick2 "$(ok 'Ctrl + click picks a second file' "echo $FS | grep -qE 'picked=(renamed.txt.report.pdf|report.pdf.renamed.txt) '")" "echo $FS"
dropit report.pdf
vm files-drag2 "$(ok 'dragging two picked files into another program carries both' "$BOTH")" "cat /tmp/fdrop.txt; tail -3 /tmp/fdrop.log; echo $FS; rm -f /tmp/fdrop.txt"
shot files-5-drag
dropit report.pdf ctrl
vm files-drag2ctrl "$(ok '...and both again with Ctrl still held when the drag starts' "$BOTH")" "cat /tmp/fdrop.txt; echo $FS"
ctrlclick report.pdf
vm files-unpick "$(ok 'Ctrl + click on a picked file still unpicks it' "echo $FS | grep -q 'picked=renamed.txt '")" "echo $FS; pkill -f '[q]uickshell -p /tmp/fdrop'"
vm files-close "$(ok 'Files logged no QML errors' "! grep -rhsE 'files/shell.qml.*(Error|TypeError|ReferenceError)' /run/user/\$(id -u)/quickshell/ 2>/dev/null | grep -q .")" \
  "grep -rhsE 'files/shell.qml' /run/user/\$(id -u)/quickshell/ 2>/dev/null | tail -5; pkill -f '[q]uickshell -p /usr/share/taylor-os/files'; sleep 1"
