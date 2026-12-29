# Two window glitches (her report 2026-12-27): with a small window over one that fills the screen, the small one's title
# bar flickered; and after Alt + Tab back to the big one, sometimes it took no clicks until the small one was closed.
# The big one is called google-chrome, as a browser draws no TAYLOR title bar (one drawn first
# would hide the fault); it fills the screen and keeps moving. gSmall sits over it. Clicks are real pointer clicks, and
# each app writes down the clicks it was given, so a click that went elsewhere shows.
. .github/vm/checks/lib.sh
expect glitches 9
python3 -c 'import PIL' 2>/dev/null || pip install -q pillow 2>/dev/null || sudo apt-get install -y -q python3-pil >/dev/null
APP=$(gzip -9c .github/vm/checks/glitch_app.py | base64 -w0)
CL='hyprctl -j clients | python3 -c "import json,sys; [print(\"WIN\", c[\"class\"], c[\"at\"][0], c[\"at\"][1], c[\"size\"][0], c[\"size\"][1], \"ws\", c[\"workspace\"][\"name\"], \"focus\", c[\"focusHistoryID\"]) for c in json.load(sys.stdin)]"'
win() { tr -d '\r' < "out/$1.txt" | grep -oE "WIN $2 .*" | tail -1 | awk '{print $3, $4, $5, $6}'; }
put() { echo "hyprctl eval 'for _, w in ipairs(hl.get_windows()) do if w.class == \"gSmall\" then hl.dispatch(hl.dsp.window.move({ window = w, x = $1, y = $2 })) end end'"; }
small() { echo "hyprctl eval 'hl.exec_cmd(\"python3 /tmp/glitch.py gSmall 0,90,200 520 330 $1\")'; sleep 5"; }

# the big window: open it, wait until it is there and in front (a slow test PC took longer than the fixed 5 seconds and the
# window then never filled the screen, 2026-12-29), fill the screen with it once, and say so loudly if it does not fill
FULL='hyprctl -j clients | python3 -c "import json,sys; sys.exit(not any(c[\"class\"]==\"google-chrome\" and c[\"size\"][0]>=1200 for c in json.load(sys.stdin)))"'
big() {
  echo "hyprctl eval 'hl.exec_cmd(\"python3 /tmp/glitch.py google-chrome 200,0,120 700 500$1\")'; for i in \$(seq 40); do hyprctl -j activewindow | grep -q '\"class\": \"google-chrome\"' && break; sleep 0.5; done; echo WAITED \$i; sleep 1.5; hyprctl -j activewindow | grep -A1 '\"size\"'; $FULL && echo ALREADY-BIG; hyprctl eval 'return taylor.squareActive()'; sleep 2; if $FULL; then echo BIGFILLS; else echo 'FAIL the big window fills the screen'; hyprctl -j activewindow | grep -E 'class|size'; journalctl --user --no-pager -o cat -n 400 | grep -a taylor-windows | tail -8; fi"
}

vm glitches-0 "$WH" "echo $APP | base64 -d | gunzip > /tmp/glitch.py && echo app-ok" \
  "$(big "")" "$CL"
read SW SH <<< "$(screen glitches-0)"; SW=${SW:-1280}; SH=${SH:-800}

# ---- 1. the title bar stays whole ----
judge() {   # judge NAME WHAT: every picture out/NAME-f*.png must show the whole bar of the small window
  local n=$1; read -r X Y WW WHT <<< "$(win "$n" gSmall)"
  python3 .github/vm/checks/glitch_bar.py "$X" "$Y" "$WW" out/$n-f*.png | tee "out/$n-bars.txt"
  # keep the bad pictures (six at most) and one more
  ls out/$n-f*.png | grep -vFf <(grep '^bad' "out/$n-bars.txt" | awk '{print $2}' | head -6; echo "$n-f1.png") | xargs -r rm -f
  if grep -q 'BARS bad 0 of [1-9]' "out/$n-bars.txt"; then echo "PASS $2" >> "out/$n-bars.txt"; else echo "FAIL $2" >> "out/$n-bars.txt"; fi
}
bars() { local i; for i in $(seq 40); do $V shot "$PWD/out/$1-f$i.png" >/dev/null; sleep 0.13; done; judge "$1" "$2"; }
$V move $((SW / 2)) $((SH - 100)) "$SW" "$SH"
vm glitches-1 "$(small)" "$(put 380 260)" "sleep 1; $CL"
bars glitches-1 'a small window over a moving big one keeps its whole title bar'
# a see-through window (blurred behind, as Electron apps are) lies over the bar, then is minimised, eight times. The big
# window stands still here, so whatever the bar looks like when the other one goes is what stays on the screen.
vm glitches-2 "pkill -f 'glitch.py google-chrome'; pkill -f 'glitch.py gSmall'; sleep 1" \
  "$(big " still")" \
  "hyprctl eval 'hl.exec_cmd(\"python3 /tmp/glitch.py gSmall 0,90,200 520 330 still\")'; sleep 4; $(put 380 260)" \
  "hyprctl eval 'hl.exec_cmd(\"python3 /tmp/glitch.py gGlass 90,90,90 260 200 clear\")'; sleep 4; hyprctl eval 'for _, w in ipairs(hl.get_windows()) do if w.class == \"gGlass\" then hl.dispatch(hl.dsp.window.move({ window = w, x = 520, y = 180 })) end end'; sleep 1; $CL"
shot glitches-2-over
for i in $(seq 8); do
  vm glitches-2x "hyprctl eval 'for _, w in ipairs(hl.get_windows()) do if w.class == \"gGlass\" then taylor.minimize(w) end end'; sleep 1" >/dev/null
  $V shot "$PWD/out/glitches-2-f$i.png" >/dev/null
  vm glitches-2x "hyprctl eval 'taylor.unminimize(\"gGlass\")'; sleep 1" >/dev/null
done
judge glitches-2 'the title bar is whole after a see-through window over it goes away'
# under the dock (glass, so blurred): the pointer at the top edge brings the dock in, then it leaves
vm glitches-3 "pkill -f 'glitch.py gGlass'; sleep 1; $(put 380 50)" "sleep 1; $CL"
for i in $(seq 5); do
  $V move $((SW / 2)) 0 "$SW" "$SH"; sleep 1.5; $V move $((SW / 2)) $((SH - 100)) "$SW" "$SH"; sleep 1.5
  $V shot "$PWD/out/glitches-3-f$i.png" >/dev/null
done
judge glitches-3 'the title bar is whole after the dock came and went over it'
vm glitches-3b "pkill -f glitch.py; sleep 1; $(big "")"

# over the clock card (glass too, on the desktop underneath): its blur marked the bar and the bar had a hole of its shape
vm glitches-10 "$(small)" "$(put 60 110)" "sleep 1; $CL"
bars glitches-10 'the title bar is whole where the clock card lies under it, while the big window moves'

# ---- 2. after Alt + Tab back to the big window, it takes the clicks ----
SWS='echo STRIP $($Q call switcher state)'
# round X Y [PX,PY]: she clicks the small one, holds Alt + Tab to the big one (the pointer at PX,PY meanwhile), then clicks
# three times at X Y; then holds Alt + Tab to the small one again
round() {
  local x=$1 y=$2 i
  $V move 200 $((SH - 150)) "$SW" "$SH"; sleep 0.2; $V click 640 400 "$SW" "$SH"; sleep 0.6
  [ -n "${3:-}" ] && { $V move ${3/,/ } "$SW" "$SH"; sleep 0.3; }
  $V hold alt tab 1.2; sleep 1.2
  for i in 1 2 3; do $V click $((x + i * 6)) "$y" "$SW" "$SH"; sleep 0.3; done
  back
}
back() { $V hold alt tab 1.2; sleep 1.2; }
got() {   # got NAME WHAT: 4 rounds of 3 clicks: all in the big one's log, pressed and let go
  vm "$1" "echo COUNT big \$(grep -c down /tmp/google-chrome.log) up \$(grep -c up /tmp/google-chrome.log) small \$(grep -c down /tmp/gSmall.log)" "$CL" "$SWS" \
    "$(ok "$2" "[ \$(grep -c down /tmp/google-chrome.log) -ge 12 ] && [ \$(grep -c up /tmp/google-chrome.log) -ge 12 ]")"
}
fresh() { vm "$1-0" "pkill -f 'glitch.py gSmall'; sleep 1; $(small clear)" "$(put 380 260)" "sleep 0.5; truncate -s 0 /tmp/google-chrome.log /tmp/gSmall.log; $CL"; }

fresh glitches-5; for r in 1 2 3 4; do round 600 420; done
shot glitches-5; got glitches-5 'Alt + Tab: every click where the small window was reaches the big one'
fresh glitches-6; for r in 1 2 3 4; do round 200 640 600,246; done
shot glitches-6; got glitches-6 'Alt + Tab with the pointer on the small title bar: the big one takes the clicks'
# the small one minimised with its own title-bar button and brought back, then the same again
fresh glitches-7
read -r X Y WW WHT <<< "$(win glitches-7-0 gSmall)"
for r in 1 2 3 4; do
  $V move 200 $((SH - 150)) "$SW" "$SH"; sleep 0.2; $V click $((X + WW - 74)) $((Y - 15)) "$SW" "$SH"; sleep 0.8
  back; round 600 420
done
shot glitches-7; got glitches-7 'after the small one was minimised and brought back, the big one takes the clicks'
# a quick tap of Alt + Tab (Alt let go before the strip had time to appear) must not leave the strip over her screen
fresh glitches-4
for r in 1 2 3 4 5 6; do
  $V hold alt tab 0.05; sleep 1.5
  vm "glitches-4-$r" "echo TAP $r \$(\$Q call switcher state)" | grep -a '^TAP'
  shot glitches-4-$r; $V key esc; sleep 1
done
cat out/glitches-4-[1-6].txt | tr -d '\r' | grep -aoE 'TAP [0-9] [a-z]+' > out/glitches-4-taps.txt; cat out/glitches-4-taps.txt
if [ "$(grep -c closed out/glitches-4-taps.txt)" = 6 ]; then R=PASS; else R=FAIL; fi
echo "$R a quick tap of Alt + Tab never leaves the strip on her screen" | tee out/glitches-4-tapped.txt
vm glitches-4-log "timeout 8 quickshell log --pid \$(pgrep -u tester -x quickshell | head -1) 2>&1 | grep -aE 'taylor-(switcher|bring)' | tail -40"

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
