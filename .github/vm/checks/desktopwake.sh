# Her desktop after her monitor sleeps (2026-12-14, her report "my desktop is gone again": after the monitor's deep
# sleep only the sky was back, no dock, dial, clock or tray). Her monitor leaving and coming back is done here by
# turning the test PC's monitor off and on in Hyprland. First the old way (TAYLOR_DESKTOP_OLDWAY=1: nothing is made
# again) for the record, then her desktop as it ships, which must have all its pieces back, with JavaScript as quick
# as before the sleep.
. .github/vm/checks/lib.sh
expect desktopwake 11
QPID='$(pgrep -u tester -x quickshell | head -1)'
QLOG="timeout 8 quickshell log --pid $QPID 2>&1"
PROBE="quickshell ipc --pid $QPID call screens probe"
MON='$(hyprctl -j monitors all | python3 -c "import json,sys; print([m[\"name\"] for m in json.load(sys.stdin) if \"FALLBACK\" not in m[\"name\"]][0])")'
OFF="M=$MON; echo monitor \$M; hyprctl eval \"hl.monitor({output=\\\"\$M\\\", disabled=true})\"; sleep 1; hyprctl -j monitors | grep -c '\"name\"'"
ON="M=$MON; hyprctl eval \"hl.monitor({output=\\\"\$M\\\", disabled=false, mode=\\\"highrr\\\", position=\\\"auto\\\", scale=\\\"auto\\\"})\"; sleep 2; hyprctl -j monitors | grep -q \"\\\"\$M\\\"\" || { echo 'monitor still off: reloading Hyprland settings'; hyprctl reload; sleep 3; }; echo MONITORS \$(hyprctl monitors | grep -oE '^Monitor [^ ]+' | cut -d' ' -f2)"
START='export WAYLAND_DISPLAY=$(basename $(ls /run/user/1000/wayland-* | grep -v lock | head -1)); pkill -u tester -x quickshell; sleep 2; setsid -f env -u XDG_SESSION_ID QSG_RENDER_LOOP=threaded '
PIECES="for n in taylor-dock taylor-dial taylor-clock taylor-tray taylor-sky; do hyprctl layers | grep -q \"namespace: \$n,\" && echo HAS \$n || echo MISSING \$n; done"

vm desktopwake-0 "$WH"
one() {   # $1 name, $2 extra env
  vm desktopwake-$1-a "$START $2 quickshell >/dev/null 2>&1 </dev/null; sleep 12" "$PIECES" "echo PROBE_BEFORE \$($PROBE)"
  shot desktopwake-$1-1-before
  vm desktopwake-$1-off "$OFF" "sleep 6"
  vm desktopwake-$1-on "$ON" "sleep 10" "$PIECES" "echo PROBE_AFTER \$($PROBE)" "$QLOG | grep -E 'taylor-desktop: (screens|her monitor|probe)' | tail -8"
  shot desktopwake-$1-2-after
}
num() { tr -d '\r' < "out/$1.txt" | grep -oE "$2 js [0-9]+ ms" | tail -1 | grep -oE '[0-9]+'; }
missing() { tr -d '\r' < "out/$1.txt" | grep -c '^MISSING' ; }

# ---- the old way, for the record (no pass or fail) ----
one old "TAYLOR_DESKTOP_OLDWAY=1"
echo "OLD WAY: pieces missing before $(missing desktopwake-old-a), after the wake $(missing desktopwake-old-on)" | tee out/desktopwake-old-summary.txt

# ---- her desktop as it ships ----
one new ""
B_JS=$(num desktopwake-new-a PROBE_BEFORE); A_JS=$(num desktopwake-new-on PROBE_AFTER)
echo "NEW WAY: js before $B_JS ms, after the wake $A_JS ms; pieces missing after $(missing desktopwake-new-on)" | tee out/desktopwake-new-summary.txt
vm desktopwake-verdict \
  "$(ok 'before the sleep the dock, dial, clock, tray and sky are on screen' "[ $(missing desktopwake-new-a) -eq 0 ] && [ -n '$B_JS' ]")" \
  "$(ok 'the monitor really left (the desktop saw no real screen)' "$QLOG | grep -q 'real none'")" \
  "$(ok 'the desktop saw her monitor come back and was made again' "$QLOG | grep -q 'her monitor is back after leaving'")" \
  "$(ok 'after the wake the dock is back' "hyprctl layers | grep -q 'namespace: taylor-dock,'")" \
  "$(ok 'after the wake the dial is back' "hyprctl layers | grep -q 'namespace: taylor-dial,'")" \
  "$(ok 'after the wake the clock and tray are back' "hyprctl layers | grep -q 'namespace: taylor-clock,' && hyprctl layers | grep -q 'namespace: taylor-tray,'")" \
  "$(ok 'each piece is there once (nothing doubled)' "[ \$(hyprctl layers | grep -c 'namespace: taylor-dial,') -eq 1 ] && [ \$(hyprctl layers | grep -c 'namespace: taylor-dock,') -eq 1 ]")" \
  "$(ok 'after the wake JavaScript is as quick as before (under 30 ms for 2,000 objects)' "[ -n '$A_JS' ] && [ '${A_JS:-999}' -lt 30 ]")" \
  "$(ok 'the desktop logged no script errors after the wake' "! $QLOG | grep -A200 'her monitor is back' | grep -qE 'ReferenceError|SyntaxError|is not defined|Cannot assign'")" \
  "$QLOG | grep -E 'taylor-desktop: (screens|her monitor|probe)' | tail -12"

# ---- she stays on the workspace she was on (her screenshot 2027-01-02: woke on an empty workspace 2, her windows on 1) ----
NOWWS="hyprctl monitors | grep -oE 'active workspace: [0-9]+' | grep -oE '[0-9]+$' | head -1"
for n in 1 2; do
  vm desktopwake-ws$n-a "hyprctl eval 'hl.dispatch(hl.dsp.focus({ workspace = $n }))'; sleep 1; hyprctl eval 'hl.exec_cmd(\"kitty sleep 300\")'; sleep 5; echo WS_BEFORE \$($NOWWS)"
  vm desktopwake-ws$n-off "$OFF" "sleep 4"
  vm desktopwake-ws$n-on "$ON" "sleep 6" "$(ok "after the wake she is still on workspace $n" "[ \"\$($NOWWS)\" = $n ]")"
done
