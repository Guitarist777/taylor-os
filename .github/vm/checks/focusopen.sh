# An app she opens takes her typing (2026-12-14, her report: "I click to open an application and I start typing and
# it doesn't work"; her PC right after signing in: the terminal opened from the taskbar and only became hers 6 s later,
# at her click). Here, each way from a fresh desktop with no windows: a real click on the dock's Terminal, then typing
# with no other click. First the old way (TAYLOR_FOCUS_OLDWAY=1: left to Hyprland) for the record, then as it ships,
# where the typing must reach the terminal. Also: a window she is not in is drawn solid (her "translucent top bar").
. .github/vm/checks/lib.sh
expect focusopen 8
QL='timeout 8 quickshell log --pid $(pgrep -u tester -x quickshell | head -1) 2>&1'
START='export WAYLAND_DISPLAY=$(basename $(ls /run/user/1000/wayland-* | grep -v lock | head -1)); pkill -u tester -x quickshell; sleep 2; setsid -f env QSG_RENDER_LOOP=threaded '

vm focusopen-0 "$WH"
read SW SH <<< "$(screen focusopen-0)"; SW=${SW:-1280}; SH=${SH:-800}
one() {   # $1 name, $2 extra env
  vm focusopen-$1-a "rm -f /tmp/focus-typed-$1; $START $2 quickshell >/dev/null 2>&1 </dev/null; sleep 14" \
    "$QL | grep -oE 'slots at y=[0-9]+ x=[0-9,]+' | tail -1 | sed 's/^/DOCK/'"
  local D=$(tr -d '\r' < out/focusopen-$1-a.txt | grep -oE 'DOCKslots at y=[0-9]+ x=[0-9,]+' | tail -1)
  local DY=$(echo "$D" | sed -E 's/.*y=([0-9]+).*/\1/'); local XS=($(echo "$D" | sed -E 's/.*x=//' | tr ',' ' '))
  echo "$1: dock y=$DY terminal x=${XS[3]}"
  # the pointer goes over the desktop first, as hers would, then the click on Terminal
  $V move $((SW / 2)) $((SH / 2)) "$SW" "$SH"; sleep 1
  $V click "${XS[3]}" "$DY" "$SW" "$SH"; sleep 6
  $V type "touch /tmp/focus-typed-$1"; sleep 0.3; $V type '\n'; sleep 2
  shot focusopen-$1-typed
  vm focusopen-$1-b "hyprctl activewindow | grep -E 'class|title'" "ls /tmp/focus-typed-$1 2>/dev/null && echo TYPED_ARRIVED || echo TYPED_LOST" \
    "$QL | grep -E 'gets the keyboard|launch terminal' | tail -3" "$CLOSEALL"
}
one old "TAYLOR_FOCUS_OLDWAY=1"
echo "OLD WAY: $(tr -d '\r' < out/focusopen-old-b.txt | grep -oE '[$] TYPED_(ARRIVED|LOST)' | head -1)" | tee out/focusopen-old-summary.txt
one new ""
# opened some other way than the dock (Windows + Enter, TAYLOR) while the desktop's quote holds the keyboard and no window
# is open (2026-12-29): first a click on the quote, then the terminal by itself, then typing with no other click
at() { tr -d '\r' < "out/$1.txt" | grep -E "^$2 [0-9]+ [0-9]+\$" | tail -1 | cut -d' ' -f2-; }
vm focusopen-other-0 "rm -f /tmp/focus-typed-other; \$Q call quote places"
read QX QY < <(at focusopen-other-0 quote); read AX AY < <(at focusopen-other-0 ask)
$V click "$QX" "$QY" "$SW" "$SH"; sleep 1
vm focusopen-other-1 "$(ok 'no window has the keyboard: the quote was clicked' "! hyprctl -j activewindow | grep -q '\"class\"'")" \
  "hyprctl eval 'hl.exec_cmd(\"kitty\")'; sleep 5"
$V type "touch /tmp/focus-typed-other"; sleep 0.3; $V type '\n'; sleep 2
shot focusopen-other
vm focusopen-other-2 "$(ok 'an app opened some other way takes her typing too' "test -f /tmp/focus-typed-other")" "hyprctl activewindow | grep -E 'class|title'" "$CLOSEALL"
# ...but never while she is typing her focus on the desktop
$V click "$AX" "$AY" "$SW" "$SH"; sleep 1
vm focusopen-other-3 "\$Q call quote state" "hyprctl eval 'hl.exec_cmd(\"kitty\")'; sleep 5" \
  "$(ok 'a window that opens while she types her focus leaves her typing alone' "\$Q call quote state | grep -q 'editing=true' && ! hyprctl -j activewindow | grep -q '\"class\": \"kitty\"'")" "hyprctl activewindow | grep -E 'class|title'"
$V key esc; sleep 0.5
vm focusopen-other-4 "$CLOSEALL"
vm focusopen-verdict \
  "$(ok 'a click on Terminal opened the terminal' "$QL | grep -q 'launch terminal'")" \
  "$(ok 'the desktop gave the terminal she opened the keyboard' "$QL | grep -q 'the app she opened gets the keyboard'")" \
  "$(ok 'her typing reached the terminal with no other click' "test -f /tmp/focus-typed-new")" \
  "$(ok 'a window she is not in is drawn solid (no see-through)' "hyprctl getoption decoration:inactive_opacity | grep -q 'float: 1.0'")" \
  "$(ok 'the desktop logged no script errors' "! $QL | grep -qE 'ReferenceError|SyntaxError|is not defined|Cannot assign'")"
