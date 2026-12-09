# Her lock screen after her monitor sleeps (2026-12-08, her report: the lock "at 5 frames per second"; her PC's log: the
# monitor left while locked, came back, and "Welcome back did not finish in 7 s"). Her monitor leaving and coming back is
# done here by turning the test PC's monitor off and on in Hyprland while locked. The lock's probe ("ipc call lock probe")
# times 2,000 small JavaScript objects (healthy: a few ms) and counts the main scene's frames in the last second.
# First the old way (TAYLOR_LOCK_OLDWAY=1: a new scene per surface) for the record, then her lock as it ships, which must
# stay as fast after the wake as before it, and let her in with "Welcome back" played out (no 7 s fallback).
. .github/vm/checks/lib.sh
expect lockwake 10
LLOG='/run/user/1000/taylor-lock.log'
LPID='$(pgrep -u tester -f "quickshell -p /usr/share/taylor-os/lock" | head -1)'
PROBE="quickshell ipc --pid $LPID call lock probe"
MON='$(hyprctl -j monitors all | python3 -c "import json,sys; print([m[\"name\"] for m in json.load(sys.stdin) if \"FALLBACK\" not in m[\"name\"]][0])")'
OFF="M=$MON; echo monitor \$M; hyprctl eval \"hl.monitor({output=\\\"\$M\\\", disabled=true})\"; sleep 1; hyprctl -j monitors | grep -c '\"name\"'"
ON="M=$MON; hyprctl eval \"hl.monitor({output=\\\"\$M\\\", disabled=false, mode=\\\"highrr\\\", position=\\\"auto\\\", scale=\\\"auto\\\"})\"; sleep 2; hyprctl -j monitors | grep -q \"\\\"\$M\\\"\" || { echo 'monitor still off: reloading Hyprland settings'; hyprctl reload; sleep 3; }; echo MONITORS \$(hyprctl monitors | grep -oE '^Monitor [^ ]+' | cut -d' ' -f2)"
START='export WAYLAND_DISPLAY=$(basename $(ls /run/user/1000/wayland-* | grep -v lock | head -1)); setsid -f env '

vm lockwake-0 "$WH"
read SW SH <<< "$(screen lockwake-0)"; SW=${SW:-1280}; SH=${SH:-800}

# As on her PC, the lock has gone to its rest (her held word) before the monitor leaves: rest after 8 s here
# (settings.json "lockRestSeconds", which taylor-lock reads), and the monitor leaves 25 s in.
REST="python3 -c \"import json,os; p=os.path.expanduser('~/.config/taylor-os/settings.json'); d=json.load(open(p)); d['lockRestSeconds']=8; json.dump(d,open(p,'w'),indent=4)\""
one() {   # $1 name, $2 extra env
  vm lockwake-$1-a \
    "$REST; $START $2 /usr/libexec/taylor-lock now >/dev/null 2>&1 </dev/null; sleep 9" \
    "echo PROBE_BEFORE \$($PROBE)" "sleep 16; grep -c 'resting' $LLOG"
  shot lockwake-$1-1-locked
  vm lockwake-$1-off "$OFF" "sleep 6; grep -E 'no outputs|scene waits' $LLOG | tail -2"
  vm lockwake-$1-on "$ON" "sleep 6; quickshell ipc --pid $LPID call lock wake; sleep 3" \
    "echo PROBE_AFTER \$($PROBE)" "sleep 2; echo PROBE_AFTER2 \$($PROBE)"
  shot lockwake-$1-2-woken
  $V type 'taylortest'; sleep 0.5; $V type '\n'; sleep 10
  shot lockwake-$1-3-in
  vm lockwake-$1-check "pgrep -u tester -f 'quickshell -p /usr/share/taylor-os/lock' >/dev/null && echo STILL_LOCKED || echo UNLOCKED"
  if tr -d '\r' < out/lockwake-$1-check.txt | grep -q STILL_LOCKED; then     # the monitor back for sure, then her password again
    vm lockwake-$1-again "$ON" "sleep 4"
    $V move 100 100 "$SW" "$SH"; sleep 1; $V type 'taylortest'; sleep 0.5; $V type '\n'; sleep 10
  fi
  vm lockwake-$1-in "grep -v qmlscanner $LLOG | grep -E 'taylor-lock|no outputs|invalid context' | tail -14" \
    "pgrep -u tester -f 'quickshell -p /usr/share/taylor-os/lock' >/dev/null && echo STILL_LOCKED || echo UNLOCKED"
}
num() { tr -d '\r' < "out/$1.txt" | grep -oE "$2 js [0-9]+ ms, -?[0-9]+ fps" | tail -1 | sed -E "s/.*js ([0-9]+) ms, (-?[0-9]+) fps/\\$3/"; }

# ---- the old way, for the record (no pass or fail) ----
one old "TAYLOR_LOCK_OLDWAY=1"
echo "OLD WAY: before js $(num lockwake-old-a PROBE_BEFORE 1) ms $(num lockwake-old-a PROBE_BEFORE 2) fps; after the wake js $(num lockwake-old-on PROBE_AFTER2 1) ms $(num lockwake-old-on PROBE_AFTER2 2) fps" | tee out/lockwake-old-summary.txt

# ---- her lock as it ships ----
vm lockwake-between "for i in \$(seq 1 20); do pgrep -u tester -f 'taylor-lock|quickshell -p /usr/share/taylor-os/lock|hyprlock' >/dev/null || break; sleep 1; done; pgrep -u tester -af 'taylor-lock|hyprlock|share/taylor-os/lock' || echo NO_LOCK_RUNNING"
one new ""
B_JS=$(num lockwake-new-a PROBE_BEFORE 1); B_FPS=$(num lockwake-new-a PROBE_BEFORE 2)
A_JS=$(num lockwake-new-on PROBE_AFTER2 1); A_FPS=$(num lockwake-new-on PROBE_AFTER2 2)
echo "NEW WAY: before js $B_JS ms $B_FPS fps; after the wake js $A_JS ms $A_FPS fps" | tee out/lockwake-new-summary.txt
vm lockwake-verdict \
  "$(ok 'the lock probe answered before the monitor left' "[ -n '$B_JS' ] && [ '${B_FPS:--1}' -gt 0 ]")" \
  "$(ok 'the lock had gone to its rest before the monitor left (as on her PC)' "grep -q 'resting (left alone' $LLOG")" \
  "$(ok 'the monitor really left (the lock saw no screens)' "grep -qE 'There are no outputs|scene waits' $LLOG")" \
  "$(ok 'her monitor got the same scene back (no new scene made)' "[ \$(grep -c 'a scene for ' $LLOG) -eq 1 ] && [ \$(grep -c 'shows its scene' $LLOG) -ge 2 ]")" \
  "$(ok 'after the wake JavaScript is as quick as before (under 30 ms for 2,000 objects)' "[ -n '$A_JS' ] && [ '${A_JS:-999}' -lt 30 ]")" \
  "$(ok 'after the wake the scene draws at least half as many frames as before' "[ -n '$A_FPS' ] && [ \$(( ${A_FPS:-0} * 2 )) -ge ${B_FPS:-1} ]")" \
  "$(ok 'her password lets her in' "! pgrep -u tester -f 'quickshell -p /usr/share/taylor-os/lock' >/dev/null && grep -q 'taylor-lock: unlocked' $LLOG")" \
  "$(ok 'Welcome back played out (no 7 s fallback)' "! grep -q 'did not finish in 7 s' $LLOG")" \
  "$(ok 'the lock logged no QML errors' "! grep -v qmlscanner $LLOG | grep -qiE 'ReferenceError|TypeError|is not defined'")" \
  "$(ok 'her desktop has its monitor back' "hyprctl -j monitors | grep -q '\"name\"'")" \
  "cat $LLOG | grep -v qmlscanner | grep -E 'taylor-lock' | tail -20"
# her lock's rest back to its usual time for the checks after this one
vm lockwake-done "python3 -c \"import json,os; p=os.path.expanduser('~/.config/taylor-os/settings.json'); d=json.load(open(p)); d.pop('lockRestSeconds',None); json.dump(d,open(p,'w'),indent=4)\"; grep -c lockRestSeconds ~/.config/taylor-os/settings.json"
