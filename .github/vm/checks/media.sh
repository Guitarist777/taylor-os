# The Spotify card, bottom right on the desktop (her mockup and picks 2026-12-01, MediaCard.qml): it follows Spotify only,
# shows the cover, the song and the artist, and back / play / next and the progress line work with the real mouse. A
# stand-in Spotify (media_helper.py) takes Spotify's own bus name and logs every control the card sends.
. .github/vm/checks/lib.sh
expect media 14
W=1280; HH=800
HELPER=$(gzip -9c .github/vm/checks/media_helper.py | base64 -w0)
BUS='export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus'
MS='$Q call media state'
MP='$Q call media places'
CALLS='cat /tmp/media-calls.log 2>/dev/null'
LAYER="hyprctl -j layers | python3 -c 'import json,sys
for m in json.load(sys.stdin).values():
    for lv in m.get(\"levels\", {}).values():
        for l in lv:
            if l.get(\"namespace\") == \"taylor-media\": print(\"ML\", l[\"x\"], l[\"y\"], l[\"w\"], l[\"h\"]); sys.exit(0)
sys.exit(1)'"
# (the first line of an answer can follow the shell prompt on the same line: the name is taken from anywhere after a space)
at() { tr -d '\r' < "out/$1.txt" | grep -oE "(^| )$2 [0-9]+ [0-9]+\$" | tail -1 | awk '{print $(NF-1), $NF}'; }

vm media-start \
  "$WH" \
  "echo $HELPER | base64 -d | gunzip > /tmp/m.py && echo helper-ok" \
  "$(ok 'the card is on the desktop, above the tray, in a bottom corner clear of the quote' "hyprctl -j layers | python3 -c 'import json,sys
L={}
for m in json.load(sys.stdin).values():
    for lv in m.get(\"levels\", {}).values():
        for l in lv: L[l[\"namespace\"]]=l
c=L[\"taylor-media\"]; q=L.get(\"taylor-quote\")
corner = abs(c[\"x\"] - 40) <= 2 or abs(c[\"x\"] + c[\"w\"] - ($W - 40)) <= 2
above = abs(c[\"y\"] + c[\"h\"] - ($HH - 130)) <= 2
clear = not q or c[\"x\"] >= q[\"x\"] + q[\"w\"] or c[\"x\"] + c[\"w\"] <= q[\"x\"] or c[\"y\"] >= q[\"y\"] + q[\"h\"] or c[\"y\"] + c[\"h\"] <= q[\"y\"]
print(\"CARD\", c[\"x\"], c[\"y\"], c[\"w\"], c[\"h\"], \"QUOTE\", q and (q[\"x\"], q[\"y\"], q[\"w\"], q[\"h\"]))
sys.exit(0 if c[\"w\"] == 420 and c[\"h\"] == 148 and corner and above and clear else 1)'")" \
  "$(ok 'with Spotify closed it says nothing is playing' "$MS | grep -q '^player=none title= '")" \
  "$BUS; rm -f /tmp/media-calls.log /tmp/media-other.log; setsid nohup python3 /tmp/m.py /tmp/media-other.log /tmp/mcover.png firefox Firefox >/dev/null 2>&1 & sleep 3; cat /tmp/media-other.log" \
  "$(ok 'a browser playing a video does not take the card (Spotify only)' "$MS | grep -q '^player=none '")" \
  "$BUS; setsid nohup python3 /tmp/m.py /tmp/media-calls.log /tmp/mcover.png >/dev/null 2>&1 & sleep 4; $CALLS" \
  "$(ok 'Spotify playing: the card shows its song, artist and cover' "$MS | grep -q '^player=Spotify title=First Light artist=The Test Band playing=true .* cover=ready'")" \
  "$MS" "$MP" "$LAYER"
s=$(screen media-start); [ -n "$s" ] && { W=${s% *}; HH=${s#* }; }
shot media-1-playing

read PX PY < <(at media-start play)
$V click "$PX" "$PY" $W $HH; sleep 1.5
vm media-paused \
  "$(ok 'the play button pauses Spotify' "$CALLS | grep -qxE 'PlayPause|Pause' && $MS | grep -q 'playing=false'")" \
  "$MS" "$CALLS"
shot media-2-paused

read NX NY < <(at media-start next)
$V click "$NX" "$NY" $W $HH; sleep 1.5
vm media-next \
  "$(ok 'next goes to the next song' "$CALLS | grep -qx Next && $MS | grep -q 'title=Second Wind '")" \
  "$(ok '...and its time starts again from 0:00' "$MS | grep -qE ' pos=[01] len=180 '")" \
  "$MS" "$CALLS" "$MP"

read SX SY < <(at media-next seek75)
$V click "$SX" "$SY" $W $HH; sleep 1.5
vm media-seek \
  "$(ok 'a click three quarters along the line jumps there in the song' "$CALLS | grep -E '^SetPosition ' | tail -1 | awk '{exit !(\$2 >= 128 && \$2 <= 142)}'")" \
  "$(ok '...and the card shows that time' "$MS | grep -oE 'pos=[0-9]+' | cut -d= -f2 | awk '{exit !(\$1 >= 128 && \$1 <= 142)}'")" \
  "$MS" "$CALLS"
shot media-3-seek

read BX BY < <(at media-start back)
$V click "$BX" "$BY" $W $HH; sleep 1.5
vm media-back \
  "$(ok 'back goes to the song before' "$CALLS | grep -qx Previous && $MS | grep -q 'title=First Light '")" \
  "$MS" "$CALLS"
$V click "$PX" "$PY" $W $HH; sleep 3
vm media-play \
  "$(ok 'play starts it again and the time moves' "$MS | grep -q 'playing=true' && $MS | grep -qE ' pos=[1-9][0-9]* '")" \
  "$MS"

vm media-closed \
  "pkill -f '[/]tmp/m.py /tmp/media-calls.log'; sleep 2" \
  "$(ok 'Spotify closing brings back nothing playing' "$MS | grep -q '^player=none '")" \
  "$(ok '...even with the browser still playing' "pgrep -f '[m].py /tmp/media-other.log' >/dev/null && $MS | grep -q '^player=none '")" \
  "pkill -f '[/]tmp/m.py /tmp/media-other.log'" \
  "$(ok 'nothing from the card in the error log' "! timeout 8 quickshell log --pid \$(pgrep -u tester -x quickshell | head -1) 2>&1 | grep -iE 'MediaCard.qml.*(error|TypeError|ReferenceError)'")" \
  "$MS"
shot media-4-closed
