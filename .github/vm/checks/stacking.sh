# A window drawn on top must take the click (her report 2026-12-08, with a screenshot: Edge drawn over her maximised
# terminal, and clicks on Edge went to the terminal). Hyprland sends clicks to a maximised ("full screen 1") window first,
# so a window drawn over one could be seen and not clicked. Here: a terminal (stA) maximised, then a second window (stB)
# appears; every click is a real pointer click at the middle of what is drawn on top, and the screenshots show it.
. .github/vm/checks/lib.sh
expect stacking 4
CL='hyprctl -j clients | python3 -c "import json,sys; [print(\"WIN\", c[\"class\"], c[\"at\"][0], c[\"at\"][1], c[\"size\"][0], c[\"size\"][1], \"fs\", c[\"fullscreen\"], \"focus\", c[\"focusHistoryID\"]) for c in json.load(sys.stdin) if c[\"class\"].startswith(\"st\")]"'
ACT='hyprctl -j activewindow | python3 -c "import json,sys; print(\"ACTIVE\", json.load(sys.stdin).get(\"class\",\"none\"))"'
mid() { tr -d '\r' < "out/$1.txt" | grep -oE "WIN $2 .*" | tail -1 | awk '{print int($3 + $5/2), int($4 + $6/2)}'; }

vm stacking-0 "$WH" \
  "hyprctl eval 'hl.exec_cmd(\"kitty --class stA\")'; sleep 5; hyprctl eval 'return taylor.squareActive()'; sleep 2" \
  "$CL; $ACT"
read SW SH <<< "$(screen stacking-0)"; SW=${SW:-1280}; SH=${SH:-800}

# ---- 1. a window pops up without being given the keys (as Edge did) ----
vm stacking-1 \
  "hyprctl eval 'hl.exec_cmd(\"kitty --class stB\", { no_initial_focus = true })'; sleep 5" \
  "$CL; $ACT"
shot stacking-1-popped
read BX BY <<< "$(mid stacking-1 stB)"
$V move $((BX + 30)) $((BY + 30)) "$SW" "$SH"; sleep 0.3; $V click "$BX" "$BY" "$SW" "$SH"; sleep 1.5
shot stacking-2-clicked
vm stacking-2 "$CL; $ACT" \
  "$(ok 'a window that popped up over a maximised one takes a click on it' "$ACT | grep -q 'ACTIVE stB'")"

# ---- 2. back to the maximised one, then a click on the other again ----
read AX AY <<< "$(mid stacking-0 stA)"
$V move 40 120 "$SW" "$SH"; sleep 0.3; $V click 30 110 "$SW" "$SH"; sleep 1.5       # a corner of stA, away from stB
shot stacking-3-back
# (2026-12-08: the maximised one is a plain window now, so clicking it brings it in front and covers stB, as on
# Windows; Alt + Tab brings stB in front again, and then it is drawn on top of the big one)
$V hold alt tab 1.2; sleep 1.5
shot stacking-3b-alt-tab
vm stacking-3 "$CL; $ACT"
read BX BY <<< "$(mid stacking-3 stB)"
$V move $((BX + 30)) $((BY + 30)) "$SW" "$SH"; sleep 0.3; $V click "$BX" "$BY" "$SW" "$SH"; sleep 1.5
shot stacking-4-clicked-again
vm stacking-4 "$CL; $ACT" \
  "$(ok 'after going back to the maximised one and Alt + Tab to the other, a click on it reaches it' "$ACT | grep -q 'ACTIVE stB'")"

# ---- 3. a window opened the usual way (given the keys) over a maximised one ----
vm stacking-6 \
  "pkill -f 'kitty --class st'; sleep 1; hyprctl eval 'hl.exec_cmd(\"kitty --class stA\")'; sleep 5; hyprctl eval 'return taylor.squareActive()'; sleep 2" \
  "hyprctl eval 'hl.exec_cmd(\"kitty --class stC\")'; sleep 5" \
  "$CL; $ACT"
shot stacking-5-opened
read CX CY <<< "$(mid stacking-6 stC)"
$V move $((CX + 30)) $((CY + 30)) "$SW" "$SH"; sleep 0.3; $V click "$CX" "$CY" "$SW" "$SH"; sleep 1.5
vm stacking-7 "$CL; $ACT" \
  "$(ok 'a window opened over a maximised one has the keys and takes clicks' "$ACT | grep -q 'ACTIVE stC'")"
# whatever is drawn on top at the middle of the screen is what Hyprland sends a click to
$V move 10 10 "$SW" "$SH"; sleep 0.3; $V click $((SW / 2)) $((SH / 2)) "$SW" "$SH"; sleep 1.5
shot stacking-6-middle
vm stacking-8 "$CL; $ACT" \
  "$(ok 'nothing went wrong in the window code' "! hyprctl -j configerrors | grep -q '[a-z]'")" \
  "pkill -f 'kitty --class st'; true"
