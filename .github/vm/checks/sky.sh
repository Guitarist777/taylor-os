# The sky behind her desktop (her ask 2026-12-24): the new rain, snow and clouds load without a complaint, rain moves, and
# it holds still while a game is open even in a window; it moves again when the game is closed.
. .github/vm/checks/lib.sh
expect sky 9
SK='journalctl --user -u taylor-gamewatch --no-pager -o cat'
again() { echo "pkill -x quickshell; sleep 1; hyprctl eval 'hl.exec_cmd(\"env TAYLOR_SKY_WX=$1 TAYLOR_SKY_HOUR=$2 quickshell\")'; sleep 9; Q=\"quickshell ipc --pid \$(pgrep -u tester -x quickshell | head -1)\""; }
# four pictures of an empty strip at the bottom (nothing of hers sits there), 0.7 s apart: how many are different. A picture that can't be taken stops it.
SEE='export WAYLAND_DISPLAY=$(cd /run/user/1000 && ls wayland-? | head -1)'
SAME='import subprocess,time,hashlib; f=lambda: hashlib.sha1(subprocess.run(["grim","-g","450,690 500x100","-t","ppm","-"],capture_output=True,check=True).stdout).hexdigest(); s=[(f(),time.sleep(0.7))[0] for _ in range(4)]; print("SKYSHOTS", len(set(s)))'
vm sky-rain "$SEE" "$CLOSEALL" "$(again rain 23)" \
  "$(ok 'the desktop is up with the new sky' "\$Q call gaming skystate | grep -qx moving")" \
  "$(ok 'the rain moves' "python3 -c '$SAME' | tee /dev/stderr | grep -qE 'SKYSHOTS [2-4]'")" \
  "$(ok 'the sky files draw without a complaint' "! tail -n 400 \"\$XDG_RUNTIME_DIR\"/quickshell/by-pid/\$(pgrep -x quickshell | head -1)/log.log 2>/dev/null | grep -iE 'Sky.qml.*(error|undefined)|frag.qsb|failed to (build|link)'")"
shot sky-1-rain
vm sky-game "$SEE" \
  "hyprctl eval 'hl.exec_cmd(\"kitty --class steam_app_123 sleep 60\")'; sleep 7; hyprctl clients | grep -E 'class:|fullscreen:|at:|size:' | tail -5" \
  "$(ok 'a game in a window holds the sky still' "\$Q call gaming skystate | grep -qx still && \$Q call gaming state | grep -qx off")" \
  "$(ok 'the rain has stopped moving' "python3 -c '$SAME' | tee /dev/stderr | grep -q 'SKYSHOTS 1'")" \
  "$SK | tail -3"
shot sky-2-game
vm sky-back "$SEE" "pkill -f 'kitty --class steam_app_123'; sleep 6" \
  "$(ok 'closing the game lets it rain again' "\$Q call gaming skystate | grep -qx moving && python3 -c '$SAME' | grep -qE 'SKYSHOTS [2-4]'")" "$SK | tail -2"
vm sky-snow "$(again snow 12)" "$(ok 'snow by day is up' "\$Q call gaming skystate | grep -qx moving")"
shot sky-3-snow
vm sky-cloud "$(again cloudy 15)"
shot sky-4-cloudy
# workspace 2 (her screenshot 2027-01-02): the clouds must reach the right edge. The old picture ended 46/680 of the width short of it in
# a straight line from top to bottom: look for a column where many rows jump at once (that screenshot measures 0.29, a whole sky 0.03).
SEAM='import subprocess; d=subprocess.run(["grim","-t","ppm","-"],capture_output=True,check=True).stdout; w,h=map(int,d[:40].split()[1:3]); px=d[-w*h*3:]; g=lambda x,y: sum(px[(y*w+x)*3:(y*w+x)*3+3]); rows=range(int(h*.12),int(h*.45),4); worst=max((sum(abs(g(x,y)-g(x-2,y))>6 for y in rows)/len(rows),x) for x in range(int(w*.85),w-2)); right=len({g(w-20,y) for y in rows}); print("SEAM %.2f at %d of %d, shades at the right edge %d" % (worst[0],worst[1],w,right)); raise SystemExit(worst[0]>0.15)'
vm sky-ws2 "$SEE" "pkill -x quickshell; sleep 1; hyprctl eval 'hl.exec_cmd(\"env TAYLOR_SKY_WS=2 TAYLOR_SKY_WX=cloudy TAYLOR_SKY_HOUR=11.5 quickshell\")'; sleep 9" \
  "$(ok 'on workspace 2 the clouds reach the right edge' "python3 -c '$SEAM'")" \
  "$(ok 'workspace 2 draws without a complaint' "! tail -n 400 \"\$XDG_RUNTIME_DIR\"/quickshell/by-pid/\$(pgrep -x quickshell | head -1)/log.log 2>/dev/null | grep -E 'Sky.qml.*([Ee]rror|undefined)'")"
shot sky-5-workspace2
