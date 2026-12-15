# Her Viewer (her ask 2026-11-29: pictures and videos without Chrome): opened the way Files and the screenshot picture
# open things (xdg-open), it shows the picture, goes through the folder, plays a video, pauses, seeks, and closes.
. .github/vm/checks/lib.sh
expect viewer 13
W=1280; HH=800
VS='$(pgrep -n -f "quickshell -p /usr/share/taylor-os/viewer" >/dev/null && quickshell ipc --pid $(pgrep -n -f "quickshell -p /usr/share/taylor-os/viewer") call viewer state)'
WIN="hyprctl -j clients | python3 -c 'import json,sys; c=[c for c in json.load(sys.stdin) if c[\"title\"].endswith(\" — Viewer\")]; print(\"VWIN\", *([c[0][\"at\"][0], c[0][\"at\"][1], c[0][\"size\"][0], c[0][\"size\"][1], c[0][\"title\"]] if c else [\"none\"]))'"
vwin() { tr -d '\r' < "out/$1.txt" | grep -oE 'VWIN -?[0-9]+ -?[0-9]+ [0-9]+ [0-9]+' | tail -1 | cut -d' ' -f2-; }

vm viewer-start \
  "$WH" \
  "mkdir -p ~/Pictures/vtest && cd ~/Pictures/vtest && ffmpeg -v error -y -f lavfi -i testsrc2=s=1600x900 -frames:v 1 'one.png' && ffmpeg -v error -y -f lavfi -i smptebars=s=800x600 -frames:v 1 'two.jpg' && ffmpeg -v error -y -f lavfi -i testsrc2=s=1280x720:r=30 -f lavfi -i sine=f=440 -t 60 -pix_fmt yuv420p -c:a aac 'three.mp4' && ls" \
  "$(ok 'pictures open in her Viewer by default' "xdg-mime query default image/png | grep -qx taylor-viewer.desktop")" \
  "$(ok 'videos open in her Viewer by default' "xdg-mime query default video/mp4 | grep -qx taylor-viewer.desktop")" \
  "export WAYLAND_DISPLAY=\$(cd \"\$XDG_RUNTIME_DIR\" && ls wayland-? 2>/dev/null | head -1); (setsid xdg-open ~/Pictures/vtest/one.png >/dev/null 2>&1 &); sleep 5" \
  "$(ok 'a picture opens in the Viewer window, not the browser' "$WIN | grep -q 'one.png' && ! pgrep -f chrome >/dev/null")" \
  "$(ok '...and its window fits on the screen' "$WIN | python3 -c 'import sys; v=sys.stdin.read().split(); x,y,w,h=map(int,v[1:5]); sys.exit(0 if x>=0 and y>=0 and x+w<=$W and y+h<=$HH else 1)'")" \
  "$WIN" "echo $VS"
s=$(screen viewer-start); [ -n "$s" ] && { W=${s% *}; HH=${s#* }; }
shot viewer-1-picture
read X Y VW VH < <(vwin viewer-start)
$V move $((X + VW / 2)) $((Y + VH / 2)) $W $HH; sleep 0.5
$V click $((X + VW - 16 - 22)) $((Y + (VH - 52) / 2)) $W $HH; sleep 1.5
vm viewer-next "$(ok 'the arrow at the side goes to the next one in the folder' "echo $VS | grep -q 'file=three.mp4'")" "echo $VS"
sleep 2
shot viewer-2-video
vm viewer-play "$(ok 'a video plays by itself' "echo $VS | grep -q 'playing=true' && echo $VS | grep -qE 'pos=[1-9]'")" "echo $VS"
$V click $((X + VW / 2)) $((Y + (VH - 52) / 2)) $W $HH; sleep 1
vm viewer-pause "$(ok 'a click on the video pauses it' "echo $VS | grep -q 'playing=false'")" "echo $VS"
$V key spc; sleep 1.5
vm viewer-space "$(ok 'Space plays it again' "echo $VS | grep -q 'playing=true'")" "echo $VS"
$V key spc; sleep 1     # paused, so Right's 5 s is measured from a still position (the 60 s video of 714c73a)
vm viewer-pos0 "echo $VS | grep -oE 'pos=[0-9]+' | cut -d= -f2 > /tmp/vpos0; cat /tmp/vpos0"
$V key right; sleep 0.8
vm viewer-seek "$(ok 'Right goes 5 s on' "p1=\$(echo $VS | grep -oE 'pos=[0-9]+' | cut -d= -f2); d=\$((p1 - \$(cat /tmp/vpos0))); echo seek \$d; [ \$d -ge 4500 ] && [ \$d -le 5500 ]")" "echo $VS"
FS="hyprctl -j clients | python3 -c 'import json,sys; c=[c for c in json.load(sys.stdin) if c[\"title\"].endswith(\" — Viewer\")]; print(\"VFULL\", c[0][\"fullscreen\"] if c else \"none\")'"
$V key f; sleep 1.5
shot viewer-3-full
vm viewer-full "$(ok 'F puts the Viewer in full screen' "$FS | grep -q 'VFULL 2'")" "$FS"
$V key esc; sleep 1.5
vm viewer-unfull "$(ok 'Esc brings it out of full screen first' "$FS | grep -q 'VFULL 0'")" "$FS"
$V key esc; sleep 1.5
vm viewer-close "$(ok 'Esc closes the Viewer' "$WIN | grep -q 'VWIN none'")" \
  "$(ok 'the Viewer logged no QML errors' "! grep -rhsE 'viewer/shell.qml.*(Error|TypeError|ReferenceError)' /run/user/\$(id -u)/quickshell/ 2>/dev/null | grep -q .")" \
  "$WIN"
