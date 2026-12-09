# Her Windows-style taskbar (Taskbar.qml, her ask 2026-12-08; Settings > Appearance > Taskbar). Every click is a real
# pointer click at the button's place on the screen (the taskbar says where its buttons are: ipc call taskbar places).
# Turned on from Settings' own choice, it replaces the dock, its dots and the floating tray; windows stay above it; a click
# opens, minimises and brings back an app; right-click unpins and pins; search, TAYLOR, the sound icon and power all
# answer a click; the name shows on hover; turned off, the dock comes back.
. .github/vm/checks/lib.sh
expect winbar 19
QL='timeout 8 quickshell log --pid $(pgrep -u tester -x quickshell | head -1) 2>&1'
PL='$Q call taskbar places'
# the desktop's layers by name, one line (hyprctl's text form puts more after the name, so match whole names here)
LAY="hyprctl -j layers | python3 -c 'import json,sys; print(\"LAYERS\", \" \".join(sorted({l[\"namespace\"] for m in json.load(sys.stdin).values() for v in m[\"levels\"].values() for l in v})))'"
has() { printf "%s | grep -qE ' %s( |\$)'" "$LAY" "$1"; }
SET='python3 -c "import json,os,sys; p=os.path.expanduser(\"~/.config/taylor-os/settings.json\"); d=json.load(open(p)); d[\"taskbarStyle\"]=sys.argv[1]; json.dump(d,open(p,\"w\"),indent=4)"'

vm winbar-1 \
  "$WH" \
  "$SET taskbar; sleep 7" \
  "$(ok 'the taskbar is on her screen' "$(has taylor-taskbar)")" \
  "$(ok 'the floating dock and tray stepped away' "! $(has taylor-dock) && ! $(has taylor-tray)")" \
  "$(ok 'windows stay above it (the bottom of the screen is kept for it)' "hyprctl -j monitors | python3 -c 'import json,sys; r=json.load(sys.stdin)[0][\"reserved\"]; sys.exit(0 if r[3] >= 40 else 1)'")" \
  "$(ok 'the taskbar loaded with no QML errors' "! $QL | grep -iE 'Taskbar.qml|TbButton.qml|TrayRow.qml|Tray.qml' | grep -qiE 'error|TypeError|ReferenceError|not defined|Unable'")" \
  "echo PLACES \$($PL)" \
  "$LAY; hyprctl -j monitors | grep -E 'reserved' -A5 | tr -d ' \n'; echo"
read SW SH <<< "$(screen winbar-1)"; SW=${SW:-1280}; SH=${SH:-800}
P=$(tr -d '\r' < out/winbar-1.txt | grep -oE 'PLACES .*' | tail -1)
at() { echo "$P" | grep -oE "(^| )$1=[0-9]+,[0-9]+" | head -1 | sed -E 's/.*=//; s/,/ /'; }
echo "screen ${SW}x${SH}; $P"
shot winbar-1-bar

read TX TY <<< "$(at terminal)"
$V move "$TX" "$TY" "$SW" "$SH"; sleep 1.5
shot winbar-2-hover
vm winbar-hover "$(ok 'the name shows over a button on hover' "$(has taylor-taskbar-tip)")"
$V move "$TX" $((TY - 400)) "$SW" "$SH"; sleep 0.5

# Terminal: open, minimise, bring back (the dock's own behaviour)
$V click "$TX" "$TY" "$SW" "$SH"; sleep 8
shot winbar-3-terminal
KWS="hyprctl -j clients | python3 -c 'import json,sys; c=[c for c in json.load(sys.stdin) if c[\"class\"]==\"kitty\"]; print(\"KWS\", c[-1][\"workspace\"][\"name\"] if c else \"none\")'"
vm winbar-open \
  "$(ok 'a click on Terminal opens kitty' "pgrep -u tester -x kitty >/dev/null")" \
  "$(ok 'the taskbar marks it as the app she is in' "\$Q call taskbar list | grep -q 'terminal\*'")" \
  "$QL | grep 'taylor-taskbar' | tail -3"
$V click "$TX" "$TY" "$SW" "$SH"; sleep 2
vm winbar-min "$(ok 'a click on the app she is in minimises it' "$KWS | grep -q 'special:taylor-minimized'")" "$KWS"
$V click "$TX" "$TY" "$SW" "$SH"; sleep 2
vm winbar-back "$(ok '...and the next click brings it back' "$KWS | grep -qE 'KWS [0-9]+\$'")" "$KWS"

# (Hyprland moves the pointer into a window brought back, and the test PC's tablet sends nothing when told the same
# place twice: so the pointer goes somewhere else first, then to the button, and every click below really lands there)
# right-click: unpin (it stays while open), then pin again
$V move $((TX + 40)) $((TY - 200)) "$SW" "$SH"; sleep 0.3; $V rclick "$TX" "$TY" "$SW" "$SH"; sleep 1
shot winbar-4-menu
vm winbar-menu "$(ok 'a right-click opens its menu' "$(has taylor-taskbar-menu)")"
# the menu's rows: "Close window" then "Unpin from taskbar", 36 px each from the menu's top (at this screen's size)
S=$(python3 -c "print(max(1, $SH / 1440))")
MY=$(python3 -c "print(round($SH - 48*$S - 8*$S - 6*$S - 36*$S/2))")      # the last row: Unpin
$V move $((TX + 40)) $((MY - 100)) "$SW" "$SH"; sleep 0.3; $V click "$TX" "$MY" "$SW" "$SH"; sleep 1.5
vm winbar-unpin \
  "$(ok 'Unpin from taskbar takes it off the pins (and it stays while open)' "grep -q '\"taskbarPins\"' ~/.config/taylor-os/settings.json && ! grep -E '\"taskbarPins\"' ~/.config/taylor-os/settings.json | grep -q terminal && \$Q call taskbar list | grep -q 'terminal(open)'")" \
  "grep taskbarPins ~/.config/taylor-os/settings.json; \$Q call taskbar list"
P2=$(vm winbar-p2 "echo PLACES \$($PL)" | grep -oE 'PLACES .*' | tail -1); [ -n "$P2" ] && P="$P2"
read TX TY <<< "$(at terminal)"
$V move $((TX + 40)) $((TY - 200)) "$SW" "$SH"; sleep 0.3; $V rclick "$TX" "$TY" "$SW" "$SH"; sleep 1
$V move $((TX + 40)) $((MY - 100)) "$SW" "$SH"; sleep 0.3; $V click "$TX" "$MY" "$SW" "$SH"; sleep 1.5
vm winbar-pin "$(ok 'Pin to taskbar puts it back' "grep -E '\"taskbarPins\"' ~/.config/taylor-os/settings.json | grep -q terminal")" "grep taskbarPins ~/.config/taylor-os/settings.json"

# search, TAYLOR, sound, power
P2=$(vm winbar-p3 "echo PLACES \$($PL)" | grep -oE 'PLACES .*' | tail -1); [ -n "$P2" ] && P="$P2"
read X Y <<< "$(at search)"; $V click "$X" "$Y" "$SW" "$SH"; sleep 1.5
shot winbar-5-search
vm winbar-search "$(ok 'search opens her launcher' "$QL | grep -q 'taylor-taskbar: search opens the launcher'")"
$V key esc; sleep 1
read X Y <<< "$(at dial)"; $V click "$X" "$Y" "$SW" "$SH"; sleep 2
vm winbar-dial "$(ok 'the dial opens TAYLOR' "$QL | grep -q 'taylor-taskbar: the dial opens TAYLOR'")"
read X Y <<< "$(at tray2)"
M0="pactl get-sink-mute @DEFAULT_SINK@"
vm winbar-m0 "$M0"
$V click "$X" "$Y" "$SW" "$SH"; sleep 1
vm winbar-sound "$(ok 'the sound icon mutes and unmutes with one click' "[ \"\$($M0)\" != \"$(tr -d '\r' < out/winbar-m0.txt | grep -oE 'Mute: (yes|no)' | tail -1)\" ]")" "$M0"
$V click "$X" "$Y" "$SW" "$SH"; sleep 0.5
read X Y <<< "$(at power)"; $V click "$X" "$Y" "$SW" "$SH"; sleep 1
shot winbar-6-power
vm winbar-power "$(ok 'power opens Lock, Sleep, Restart, Shut down' "$(has taylor-taskbar-menu) && $QL | grep -q 'taylor-taskbar: power menu'")"
$V click $((SW / 2)) $((SH / 3)) "$SW" "$SH"; sleep 1
vm winbar-closed "$(ok 'a click anywhere else closes the menu' "! $(has taylor-taskbar-menu)")"

# a maximised window stops at the taskbar, as on Windows (the title bar's square, on the terminal)
BOT="hyprctl -j clients | python3 -c 'import json,sys; c=[c for c in json.load(sys.stdin) if c[\"class\"]==\"kitty\"][-1]; print(\"BOTTOM\", c[\"at\"][1] + c[\"size\"][1], \"TOP\", c[\"at\"][1], \"FS\", c[\"fullscreen\"])'"
vm winbar-max \
  "hyprctl dispatch focuswindow class:kitty >/dev/null 2>&1; hyprctl eval 'return taylor.squareActive()'; sleep 1.5; $BOT" \
  "$(ok 'a maximised window stops at the taskbar and is a plain window' "$BOT | awk '{exit !(\$2 <= $SH - 40 && \$2 >= $SH - 120 && \$6 == 0)}'")"
shot winbar-6b-maximised
vm winbar-unmax "hyprctl eval 'return taylor.squareActive()'; sleep 1; $BOT"

# back to the dock
vm winbar-off \
  "$SET dock; sleep 7" \
  "$(ok 'turned back to Dock, the dock and tray return and the taskbar goes' "$(has taylor-dock) && $(has taylor-tray) && ! $(has taylor-taskbar)")" \
  "$(ok 'no QML errors from the taskbar or the tray' "! $QL | grep -iE 'Taskbar.qml|TbButton.qml|TrayRow.qml|Tray.qml' | grep -qiE 'error|TypeError|ReferenceError|not defined'")" \
  "$LAY"
shot winbar-7-dock-again
