# Minimised windows at the bottom middle, like Windows (her pick 2026-11-29, Minimized.qml): one chip per minimised window
# with its icon and title; a click on a chip brings that window back where it was. Minimise and the chips are clicked
# with the real mouse, as she would.
. .github/vm/checks/lib.sh
expect minimize 9
W=1280; HH=800
BTNOF() { echo "hyprctl -j clients | python3 -c 'import json,sys; c=[c for c in json.load(sys.stdin) if c[\"class\"]==\"$1\"]; x,y=c[0][\"at\"]; w,h=c[0][\"size\"]; print(\"BTN\", x+w-10-32-16-8, y-15)' 2>/dev/null"; }
WSOF="hyprctl -j clients | python3 -c 'import json,sys; d={c[\"class\"]: c[\"workspace\"][\"name\"] for c in json.load(sys.stdin)}; print(\"WS\", d.get(\"mintest1\"), d.get(\"mintest2\"))'"
CHIPS="hyprctl -j layers | python3 -c 'import json,sys
found=None
for mon in json.load(sys.stdin).values():
    for lv in mon.get(\"levels\", {}).values():
        for l in lv:
            if l.get(\"namespace\") == \"taylor-minimized\": found = l
print(\"CHIPS\", *([found[k] for k in (\"x\", \"y\", \"w\", \"h\")] if found else [\"none\"]))'"
btn() { tr -d '\r' < "out/$1.txt" | grep -oE 'BTN [0-9]+ [0-9]+' | tail -1 | cut -d' ' -f2-; }
chips() { tr -d '\r' < "out/$1.txt" | grep -oE 'CHIPS [0-9]+ [0-9]+ [0-9]+ [0-9]+' | tail -1 | cut -d' ' -f2-; }

vm minimize-start \
  "$WH" \
  "$(ok 'no chips while nothing is minimised' "$CHIPS | grep -q none")" \
  "hyprctl eval 'hl.exec_cmd(\"kitty --class mintest1 --title First\")'; sleep 3; hyprctl eval 'hl.exec_cmd(\"kitty --class mintest2 --title Second\")'; sleep 3" \
  "$(BTNOF mintest1)"
s=$(screen minimize-start); [ -n "$s" ] && { W=${s% *}; HH=${s#* }; }
read X Y < <(btn minimize-start)
$V click "$X" "$Y" "$W" "$HH"; sleep 2
# (the second terminal may open over the first, so the click can land on either one's minimise button)
vm minimize-one \
  "$(ok 'the minimise button hides the window' "$WSOF | grep -qE '^WS (special:taylor-minimized 1|1 special:taylor-minimized)\$'")" \
  "$(ok '...and its chip shows at the bottom middle' "$CHIPS | python3 -c 'import sys; v=sys.stdin.read().split(); x,y,w,h=map(int,v[1:5]); sys.exit(0 if abs(x + w/2 - $W/2) <= 2 and y + h >= $HH - 20 else 1)'")" \
  "$WSOF" "$CHIPS" "$(BTNOF mintest2)"
shot minimize-1-one-chip
read OW _ < <(chips minimize-one | awk '{print $3}')
read X Y < <(btn minimize-one)
$V click "$X" "$Y" "$W" "$HH"; sleep 2
shot minimize-2-two-chips
vm minimize-two \
  "$(ok 'a second minimised window gets its own chip (the row grows)' "$WSOF | grep -q '^WS special:taylor-minimized special:taylor-minimized' && [ \$($CHIPS | awk '{print \$4}') -gt $(( ${OW:-0} + 40 )) ]")" \
  "$WSOF" "$CHIPS"
read CX CY CW CH < <(chips minimize-two)
$V move $((CX + 30)) $((CY + CH / 2)) $W $HH; sleep 0.6
shot minimize-3-hover
$V click $((CX + 30)) $((CY + CH / 2)) $W $HH; sleep 2
vm minimize-back-one \
  "$(ok 'a click on a chip brings that one window back' "$WSOF | grep -qE '^WS (1 special:taylor-minimized|special:taylor-minimized 1)\$'")" \
  "$(ok '...and the other chip stays' "$CHIPS | grep -qv none")" \
  "$WSOF" "$CHIPS"
read CX CY CW CH < <(chips minimize-back-one)
$V click $((CX + CW / 2)) $((CY + CH / 2)) $W $HH; sleep 2
shot minimize-4-all-back
vm minimize-back-all \
  "$(ok 'the last chip brings the other window back' "$WSOF | grep -qx 'WS 1 1'")" \
  "$(ok '...and the chips are gone' "$CHIPS | grep -q none")" \
  "$(ok 'the desktop shell logged no errors from the chips' "! timeout 8 quickshell log --pid \$(pgrep -u tester -x quickshell | head -1) 2>&1 | grep -iE 'Minimized.qml.*(error|TypeError|ReferenceError)'")" \
  "$WSOF" "timeout 8 quickshell log --pid \$(pgrep -u tester -x quickshell | head -1) 2>&1 | grep -iE 'minimized|Minimized.qml' | tail -8"
vm minimize-end "pkill -f 'kitty --class mintest'; true"
