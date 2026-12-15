# The away cover's safety net (2026-12-13, her report: after she unlocked, the cover stayed up, sky moving, no dock,
# keys taken, until a reboot). The cover is only a picture over her desktop; the lock screen is the lock. So when no lock
# screen is running at all (no taylor-lock.pid, no hyprlock, two looks in a row, not in the first 8 s), the cover comes
# down by itself. Here: (a) the timeout, her lock, her password, her arrival, as before; (c) while a lock screen runs
# (hers, then hyprlock) the cover stays up; (b) her lock screen ends without telling the desktop (hers killed, the
# backup hyprlock unlocked with taylor-lock gone, so no word reaches the desktop): the cover comes down within 15 s,
# the dock is back and her typing reaches her window.
. .github/vm/checks/lib.sh
expect awaycover 12

LH='s=$(loginctl list-sessions --no-legend | awk '"'"'$3=="tester"{print $1}'"'"' | while read s; do [ "$(loginctl show-session $s -p Seat --value)" = seat0 ] && echo $s; done | head -1); loginctl show-session $s -p LockedHint --value'
LQS="pgrep -u tester -f 'quickshell -p /usr/share/taylor-os/lock'"
LLOG='/run/user/1000/taylor-lock.log'
DLOG='timeout 8 quickshell log --pid $(pgrep -u tester -x quickshell | head -1) 2>&1'
SET='~/.config/taylor-os/settings.json'
WAITSHORT="sed -i -E 's/\"waitMinutes\": *[0-9.]+/\"waitMinutes\": 0.05/' $SET; grep -E 'idle|wait' $SET"
WAITBACK="sed -i -E 's/\"waitMinutes\": *[0-9.]+/\"waitMinutes\": 2/' $SET"
UNTIL_LOCKING="for i in \$(seq 1 120); do \$Q call lock state | grep -qE '^(locking|locked)' && break; sleep 0.25; done; \$Q call lock state"
KITTY="WAYLAND_DISPLAY=\$(ls /run/user/1000 | grep -E '^wayland-[0-9]+\$' | head -1) setsid -f kitty >/dev/null 2>&1; sleep 4"

vm awaycover-0 "$WH" "$KITTY" "$WAITSHORT" "rm -f /tmp/awaycover-typed; \$Q call lock state"
read SW SH < <(screen awaycover-0); SW=${SW:-1280}; SH=${SH:-800}

# ---- (a) the usual way: the cover, her lock, her password, her arrival ----
vm awaycover-1 "\$Q call lock away" "$UNTIL_LOCKING"
sleep 6
shot awaycover-1-locked
# (c) her lock screen is up: the cover stays (no false lift) for 25 s
vm awaycover-2 "sleep 25" \
  "$(ok 'with her lock screen up, the cover stays (25 s)' "$LQS >/dev/null && \$Q call lock state | grep -qE '^(locking|locked)' && ! $DLOG | grep -q 'no lock screen is running'")"
$V type 'taylortest'; sleep 0.5; $V type '\n'
sleep 10
shot awaycover-3-arrived
vm awaycover-3 \
  "$(ok 'her password unlocks after the cover' "[ \"\$($LH)\" = no ] && ! $LQS >/dev/null")" \
  "$(ok 'the cover came down with her arrival, as before' "\$Q call lock state | grep -q '^off' && $DLOG | grep -q 'unlocked (lock screen); her arrival'")" \
  "$(ok 'the usual unlock did not need the safety net' "! $DLOG | grep -q 'no lock screen is running'")"

# ---- (b) her lock screen ends and the desktop is never told ----
vm awaycover-4 "\$Q call lock away" "$UNTIL_LOCKING"
sleep 6
shot awaycover-4-locked
# her lock screen dies: taylor-lock starts the backup hyprlock; then taylor-lock itself goes, so nothing tells the desktop
vm awaycover-5 \
  "pkill -KILL -u tester -f 'quickshell -p /usr/share/taylor-os/lock'; sleep 5" \
  "pgrep -u tester -x hyprlock >/dev/null && echo HYPRLOCK_UP || echo NO_HYPRLOCK" \
  "pkill -KILL -u tester -f 'libexec/[t]aylor-lock'; sleep 1; pgrep -u tester -af '[t]aylor-lock|[h]yprlock'; cat /run/user/1000/taylor-lock.state; ls /run/user/1000/taylor-lock.pid 2>&1" \
  "sleep 22" \
  "$(ok 'with hyprlock up, the cover stays (over 20 s)' "pgrep -u tester -x hyprlock >/dev/null && \$Q call lock state | grep -qE '^(locking|locked)' && ! $DLOG | grep -q 'no lock screen is running'")"
shot awaycover-5-hyprlock
# her password into hyprlock: the session unlocks, and with taylor-lock gone no word reaches the desktop
$V type 'taylortest'; sleep 0.5; $V type '\n'
vm awaycover-6 \
  "for i in \$(seq 1 30); do pgrep -u tester -x hyprlock >/dev/null || break; sleep 0.5; done; date +%s > /tmp/awaycover-t0; pgrep -u tester -x hyprlock || echo NO_HYPRLOCK; cat /run/user/1000/taylor-lock.state" \
  "for i in \$(seq 1 30); do \$Q call lock state | grep -q '^off' && break; sleep 0.5; done; echo \$(( \$(date +%s) - \$(cat /tmp/awaycover-t0) )) > /tmp/awaycover-down; echo COVER_DOWN_AFTER \$(cat /tmp/awaycover-down) s; \$Q call lock state"
sleep 5
shot awaycover-6-down
$V type 'touch /tmp/awaycover-typed'; sleep 0.3; $V type '\n'; sleep 2
shot awaycover-7-typed
vm awaycover-7 \
  "$(ok 'with no lock screen running, the cover came down within 15 s' "\$Q call lock state | grep -q '^off' && [ \$(cat /tmp/awaycover-down) -le 15 ]")" \
  "$(ok 'the desktop logged why: no lock screen is running' "$DLOG | grep -q 'taylor-away: no lock screen is running; the cover comes down' && $DLOG | grep -q 'unlocked (no lock screen running); her arrival'")" \
  "$(ok 'the cover is gone and the dock is back' "! hyprctl layers | grep -q 'namespace: taylor-away,' && hyprctl layers | grep -q 'namespace: taylor-dock,'")" \
  "$(ok 'her typing reaches her window' "test -f /tmp/awaycover-typed")" \
  "hyprctl activewindow | grep -E 'class|title'; $DLOG | grep 'taylor-away' | tail -12"

# ---- (d) no script errors anywhere ----
vm awaycover-8 \
  "$(ok 'the desktop logged no script errors' "! $DLOG | grep -qE 'ReferenceError|TypeError|SyntaxError|is not defined|Cannot assign'")" \
  "$(ok 'the lock screen logged no script errors' "! grep -v qmlscanner $LLOG | grep -qiE 'ReferenceError|TypeError|is not defined'")" \
  "$(ok 'nothing of the lock is left running' "! pgrep -u tester -x hyprlock >/dev/null && ! $LQS >/dev/null")" \
  "env -u XDG_SESSION_ID /usr/libexec/taylor-lock hint false; $WAITBACK; $CLOSEALL"
