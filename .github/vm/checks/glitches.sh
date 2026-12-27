# Two window glitches (her report 2026-12-27): with a small window over one that fills the screen, the small one's title
# bar flickered; and after Alt + Tab back to the big one, sometimes it took no clicks until the small one was closed.
# gBig fills the screen and never stops moving; gSmall sits over it. Clicks are real pointer clicks, and each app writes
# down the clicks it was given, so a click that went elsewhere shows.
. .github/vm/checks/lib.sh
expect glitches 8
python3 -c 'import PIL' 2>/dev/null || pip install -q pillow 2>/dev/null || sudo apt-get install -y -q python3-pil >/dev/null
APP=$(gzip -9c .github/vm/checks/glitch_app.py | base64 -w0)
CL='hyprctl -j clients | python3 -c "import json,sys; [print(\"WIN\", c[\"class\"], c[\"at\"][0], c[\"at\"][1], c[\"size\"][0], c[\"size\"][1], \"ws\", c[\"workspace\"][\"name\"], \"focus\", c[\"focusHistoryID\"]) for c in json.load(sys.stdin)]"'
win() { tr -d '\r' < "out/$1.txt" | grep -oE "WIN $2 .*" | tail -1 | awk '{print $3, $4, $5, $6}'; }
put() { echo "hyprctl eval 'for _, w in ipairs(hl.get_windows()) do if w.class == \"gSmall\" then hl.dispatch(hl.dsp.window.move({ window = w, x = $1, y = $2 })) end end'"; }
small() { echo "hyprctl eval 'hl.exec_cmd(\"python3 /tmp/glitch.py gSmall 0,90,200 520 330 $1\")'; sleep 5"; }

vm glitches-0 "$WH" "echo $APP | base64 -d | gunzip > /tmp/glitch.py && echo app-ok" \
  "hyprctl eval 'hl.exec_cmd(\"python3 /tmp/glitch.py gBig 200,0,120 700 500\")'; sleep 6; hyprctl eval 'return taylor.squareActive()'; sleep 2" "$CL"
read SW SH <<< "$(screen glitches-0)"; SW=${SW:-1280}; SH=${SH:-800}

# ---- 1. the title bar stays whole ----
bars() {   # bars NAME: 40 pictures of the small window's bar
  local n=$1 i; read -r X Y WW WHT <<< "$(win "$n" gSmall)"
  for i in $(seq 40); do $V shot "$PWD/out/$n-f$i.png" >/dev/null; sleep 0.13; done
  python3 .github/vm/checks/glitch_bar.py "$X" "$Y" "$WW" out/$n-f*.png | tee "out/$n-bars.txt"
  # keep three pictures, not forty
  ls out/$n-f*.png | tail -n +4 | xargs rm -f
  if grep -q 'BARS bad 0 of 40' "out/$n-bars.txt"; then echo "PASS $2" >> "out/$n-bars.txt"; else echo "FAIL $2" >> "out/$n-bars.txt"; fi
}
$V move $((SW / 2)) $((SH - 200)) "$SW" "$SH"
vm glitches-1 "$(small)" "$(put 380 260)" "sleep 1; $CL"
bars glitches-1 'a small window over a moving big one keeps its whole title bar'
vm glitches-2 "pkill -f 'glitch.py gSmall'; sleep 1; $(small clear)" "$(put 380 260)" "sleep 1; $CL"
bars glitches-2 'a see-through app like TAYLOR keeps its whole title bar too'
# under the dock (glass, so blurred): the pointer at the top edge brings the dock in, then it leaves
vm glitches-3 "$(put 380 50)" "sleep 1; $CL"
$V move $((SW / 2)) 0 "$SW" "$SH"; sleep 1.5; $V move $((SW / 2)) $((SH - 200)) "$SW" "$SH"; sleep 1.5
bars glitches-3 'the title bar is whole after the dock came and went over it'

# ---- 2. after Alt + Tab back to the big window, it takes the clicks ----
# round NAME HELD X Y: she is in the small one (a click on it), Alt + Tab to the big one, then three clicks at X Y
round() {
  local n=$1 held=$2 x=$3 y=$4 i
  $V move 200 $((SH - 150)) "$SW" "$SH"; sleep 0.2; $V click 640 400 "$SW" "$SH"; sleep 0.6
  [ -n "${5:-}" ] && { $V move ${5/,/ } "$SW" "$SH"; sleep 0.3; }
  $V hold alt tab "$held"; sleep 0.8
  for i in 1 2 3; do $V click $((x + i * 6)) "$y" "$SW" "$SH"; sleep 0.3; done
}
count() { echo "echo COUNT $1 big \$(grep -c down /tmp/gBig.log) up \$(grep -c up /tmp/gBig.log) small \$(grep -c down /tmp/gSmall.log)"; }
got() {   # got NAME WHAT: 4 rounds of 3 clicks each must all be in gBig's log, pressed and let go
  vm "$1" "$(count "$1")" "$CL" "$(ok "$2" "[ \$(grep -c down /tmp/gBig.log) -ge 12 ] && [ \$(grep -c up /tmp/gBig.log) -ge 12 ]")"
}
# before each set: the small one in front in the middle, both logs empty
fresh() { vm "$1-0" "pkill -f 'glitch.py gSmall'; sleep 1; $(small clear)" "$(put 380 260)" "sleep 0.5; truncate -s 0 /tmp/gBig.log /tmp/gSmall.log; $CL"; }
back() { $V hold alt tab 0.15; sleep 0.8; }     # to the small one again

fresh glitches-4; for r in 1 2 3 4; do round q 0.15 600 420; back; done
shot glitches-4; got glitches-4 'quick Alt + Tab: every click where the small window was reaches the big one'
fresh glitches-5; for r in 1 2 3 4; do round h 1.2 600 420; back; done
shot glitches-5; got glitches-5 'held Alt + Tab: every click where the small window was reaches the big one'
fresh glitches-6; for r in 1 2 3 4; do round b 1.2 200 640 600,246; back; done
shot glitches-6; got glitches-6 'Alt + Tab with the pointer on the small title bar: the big one takes the clicks'
# the small one minimised with its own title-bar button and brought back, then the same again
fresh glitches-7
read -r X Y WW WHT <<< "$(win glitches-7-0 gSmall)"
for r in 1 2 3 4; do
  $V move 200 $((SH - 150)) "$SW" "$SH"; sleep 0.2; $V click $((X + WW - 74)) $((Y - 15)) "$SW" "$SH"; sleep 0.8
  back; round m 0.15 600 420; back
done
shot glitches-7; got glitches-7 'after the small one was minimised and brought back, the big one takes the clicks'
# ---- 3. what happens with an app's own modal box open (only written down, not judged) ----
MOD=$(gzip -9c .github/vm/checks/glitch_modal.py | base64 -w0)
vm glitches-9 "pkill -f glitch.py; sleep 1; echo $MOD | base64 -d | gunzip > /tmp/gmodal.py; rm -f /tmp/gM*.log" \
  "hyprctl eval 'hl.exec_cmd(\"python3 /tmp/gmodal.py\")'; sleep 8; $CL" \
  "hyprctl -j clients | grep -E 'acceptsInput|class'"
shot glitches-9-open
$V click 300 650 "$SW" "$SH"; sleep 1; $V hold alt tab 1.2; sleep 1; shot glitches-9-switched
$V click 640 420 "$SW" "$SH"; sleep 0.5; $V click 300 650 "$SW" "$SH"; sleep 1; shot glitches-9-clicked
vm glitches-9b "echo MODAL parent \$(grep -c down /tmp/gMparent.log) box \$(grep -c down /tmp/gMbox.log)" "$CL" "pkill -f gmodal.py; true"
vm glitches-8 "$(ok 'nothing went wrong in the window code' "! hyprctl -j configerrors | grep -q '[a-z]'")" "pkill -f glitch.py; true"
