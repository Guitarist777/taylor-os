# The desktop in general (the foundation, 2026-11-21): her pieces are on the main screen, her settings file is made,
# Hyprland has no settings errors, and a colour scheme picked in her settings recolours the desktop at once.
. .github/vm/checks/lib.sh
expect desktop 19
QSLOG='timeout 8 quickshell log --pid $(pgrep -u tester -x quickshell | head -1) 2>&1'
vm desktop \
  "$(ok 'Hyprland reports no settings errors' "hyprctl -j configerrors | tr -d ' \t\n' | grep -qxE '\[(\"\")?\]'")" \
  "$(ok 'the dock, dial and clock are on her screen' "hyprctl layers | grep -q taylor-dock && hyprctl layers | grep -q taylor-dial && hyprctl layers | grep -q taylor-clock")" \
  "$(ok 'her settings file is made with the defaults' "grep -q '\"scheme\": *\"taylor\"' ~/.config/taylor-os/settings.json")" \
  "$(ok 'the desktop shell loaded with no script errors' "! $QSLOG | grep -qE 'ReferenceError|TypeError|SyntaxError|is not defined|Cannot assign|Type error'")" \
  "$QSLOG | grep -iE 'error|is not defined|cannot' | sort | uniq -c | sort -rn | head -30" \
  "$(ok 'her fonts Manrope and Share Tech Mono are installed' "fc-list | grep -q Manrope && fc-list | grep -q 'Share Tech Mono'")"   "fc-list | grep -i -E 'manrope|share tech' ; fc-match Manrope"
shot desktop-taylor
vm desktop-scheme \
  "\$Q call theme scheme night; sleep 3" \
  "$(ok 'a scheme picked is written to her settings file' "grep -q '\"scheme\": *\"night\"' ~/.config/taylor-os/settings.json")" \
  "$(ok 'the desktop recolours to Quiet Night' "$QSLOG | grep -q 'taylor-theme: night'")" \
  "$(ok 'the shell is still running after a scheme change' "pgrep -u tester -x quickshell >/dev/null")"
shot desktop-night
vm desktop-scheme-back "\$Q call theme scheme taylor; sleep 2" \
  "$(ok 'the scheme goes back to TAYLOR' "grep -q '\"scheme\": *\"taylor\"' ~/.config/taylor-os/settings.json && $QSLOG | grep 'taylor-theme:' | tail -1 | grep -q 'taylor-theme: taylor'")"

# the gap after her password (2026-11-21): her PC had 5 s of black between the login scene finishing and her desktop
# starting. The login screen now closes its Hyprland the moment greetd has her desktop's start in hand, and writes the
# times to /tmp/taylor-greeter-times.log (seconds since boot). Her desktop's start is logind's: the wayland session's
# TimestampMonotonic (greetd ends the login screen's script before it could log that itself). Measured from the LAST
# "asking greetd to start" (2026-11-25: "launched" can be missing after a fresh login scene, and an older one was used).
GAP='a=$(awk "/asking greetd to start/ {a=\$1} END {print a}" /tmp/taylor-greeter-times.log); b=$(for s in $(loginctl show-user tester -p Sessions --value); do [ "$(loginctl show-session $s -p Type --value)" = wayland ] && loginctl show-session $s -p TimestampMonotonic --value; done | sort -n | head -1); echo "LAUNCHED $a SESSION $b"; awk -v a="$a" -v b="$b" "BEGIN {g = b/1000000 - a; print \"GAP\", g; exit !(a > 0 && b > 0 && g < 2 && g > -1)}"'
vm desktop-login-gap \
  "cat /tmp/taylor-greeter-times.log" \
  "$(ok 'the login screen logs where the time after her password goes' "grep -q 'password accepted' /tmp/taylor-greeter-times.log && grep -q 'launched; closing the login screen' /tmp/taylor-greeter-times.log")" \
  "$(ok 'her desktop starts within 2 s of greetd taking it' "$GAP")"

# the screen's highest refresh rate (2026-11-21: "preferred" ran her 240 Hz monitor at 60 Hz, desktop and opening alike). The virtual
# screen has one mode, so this checks what is asked for; "Hyprland reports no settings errors" above checks Hyprland takes it.
vm desktop-refresh \
  "$(ok 'her desktop and login screen ask for the highest refresh rate' "grep -qE 'mode *= *.highrr.' ~/.config/hypr/hyprland.lua && grep -qE 'mode *= *.highrr.' /usr/share/taylor-os/greeter/hyprland.lua")" \
  "hyprctl monitors | grep -E 'Monitor|@'"

# ---- the walkthrough of 2026-11-30 ("is there a Windows or Mac feature missing?") ----
# what she copied stays copied after the app closes (a test copy from a stand-in app that then quits)
W='export WAYLAND_DISPLAY=$(cd /run/user/1000 && ls wayland-? 2>/dev/null | head -1)'
vm desktop-clip \
  "$(ok 'the clipboard keeper is running (once)' "[ \$(pgrep -u tester -fc '^wl-paste --type text --watch /usr/libexec/taylor-clip-keep seen') -eq 1 ]")" \
  "$W; (wl-copy --foreground 'made-up copied text' & echo \$! > /tmp/cp.pid); sleep 1.5; wl-paste -n; kill \$(cat /tmp/cp.pid); sleep 2; echo \"after: \$(wl-paste -n)\"" \
  "$(ok 'copied text stays copied after the app it came from closes' "$W; [ \"\$(wl-paste -n)\" = 'made-up copied text' ]")"
# ...and never puts an OLD copy on top of a new one (an app lets go of the old text and offers the new one right after, as Chromium does)
vm desktop-clip-new \
  "$W; n=0; for i in 1 2 3 4 5 6 7 8 9 10; do wl-copy --foreground \"old \$i\" & p=\$!; sleep 0.2; kill \$p; wl-copy \"new \$i\"; sleep 0.8; [ \"\$(wl-paste -n)\" = \"new \$i\" ] && n=\$((n+1)); done; echo \$n > /tmp/clipnew; echo \"right \$n of 10\"" \
  "$(ok 'the newest copy is the one that pastes, 10 of 10' "[ \"\$(cat /tmp/clipnew)\" = 10 ]")"
# Ctrl + Shift + Esc: the Task Manager, as on Windows
$V key ctrl-shift-esc; sleep 6
vm desktop-taskman \
  "$(ok 'Ctrl + Shift + Esc opens the Task Manager' "hyprctl -j clients | grep -qiE 'systemmonitor|System Monitor'")" \
  "hyprctl -j clients | grep -E '\"(class|title)\"' | head -6; pkill -u tester -f plasma-systemmonitor; sleep 1"
# Windows' everyday keys: Alt + F4 closes the window she is in; Windows key + S searches, + I Settings, + . emoji
vm desktop-f4 "hyprctl eval 'hl.exec_cmd(\"kitty --class f4test\")'; sleep 4; hyprctl -j clients | python3 -c 'import json,sys; c=[c for c in json.load(sys.stdin) if c[\"class\"]==\"f4test\"]; print(\"F4AT\", c[0][\"at\"][0]+c[0][\"size\"][0]//2, c[0][\"at\"][1]+c[0][\"size\"][1]//2) if c else print(\"none\")'"
read FX FY < <(tr -d '\r' < out/desktop-f4.txt | grep -oE 'F4AT [0-9]+ [0-9]+' | tail -1 | cut -d' ' -f2-)
read DW DH <<< "$(screen desktop)"
[ -n "$FX" ] && $V click "$FX" "$FY" "${DW:-1280}" "${DH:-800}"; sleep 1      # she is in it (a click), as she would be
$V key alt-f4; sleep 2
vm desktop-f4-gone "$(ok 'Alt + F4 closes the window she is in' "! hyprctl -j clients | grep -q f4test")"
$V key meta_l-s; sleep 1.5
vm desktop-win-s "$(ok 'Windows key + S opens her search (the launcher)' "hyprctl layers | grep -q taylor-launcher")"
$V key esc; sleep 1
$V key meta_l-i; sleep 3
vm desktop-win-i "$(ok 'Windows key + I opens Settings' "hyprctl clients | grep -q 'title: Settings'")" "\$Q call settings close; sleep 1"
$V key meta_l-dot; sleep 2
vm desktop-emoji "$(ok 'Windows key + . opens the emoji picker' "pgrep -u tester -x fuzzel >/dev/null && hyprctl layers | grep -q 'namespace: launcher'")" "hyprctl layers | grep -i namespace | head -12"
$V key esc; sleep 1
