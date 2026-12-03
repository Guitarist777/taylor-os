# Her terminal (her mockup, 2026-12-03): kitty wears the desktop's colour scheme (taylor-term-colors, run by the desktop when the scheme
# changes), and a new terminal says "TAYLOR OS · type help to see what works here" instead of Bazzite's welcome screen.
. .github/vm/checks/lib.sh
expect term 9
CF='$HOME/.local/state/taylor-os/kitty-colors.conf'
KBG="kitty +runpy 'from kitty.config import load_config; o=load_config(\"/etc/xdg/kitty/kitty.conf\"); print(\"KBG\", o.background)'"
vm term-colors \
  "$(ok 'the desktop wrote the terminal colours for her scheme (TAYLOR)' "grep -q '^background #0B0D0C' $CF")" \
  "$(ok 'kitty reads them through its own settings' "$KBG | grep -q 'Color(11, 13, 12)'")" \
  "\$Q call theme scheme night; sleep 3" \
  "$(ok 'picking Quiet Night in Settings recolours the terminal too' "grep -q '^background #1C1C1A' $CF && $KBG | grep -q 'Color(28, 28, 26)'")" \
  "\$Q call theme scheme taylor; sleep 3" \
  "$(ok '...and back to TAYLOR' "grep -q '^background #0B0D0C' $CF")" \
  "$KBG"
vm term-hello \
  "KITTY_WINDOW_ID=1 python3 -c 'import pty; pty.spawn([\"bash\", \"-i\", \"-c\", \"true\"])' > /tmp/hello.txt 2>&1; cat -v /tmp/hello.txt | head -5; wc -c < /tmp/hello.txt" \
  "$(ok 'a new terminal says TAYLOR OS, type help' "grep -q 'TAYLOR OS' /tmp/hello.txt && grep -q 'type .*help.* to see what works here' /tmp/hello.txt")" \
  "$(ok '...and not the Bazzite welcome screen' "! grep -q 'Welcome to Bazzite' /tmp/hello.txt")" \
  "$(ok 'help says what works here' "KITTY_WINDOW_ID=1 bash -ic 'help' 2>/dev/null | grep -q 'Copy and paste'")" \
  "$(ok 'help <command> is still the shell s own help' "KITTY_WINDOW_ID=1 bash -ic 'help cd' 2>/dev/null | grep -q '^cd: cd'")" \
  "$(ok 'outside kitty nothing changes (no TaylorOS line)' "env -u KITTY_WINDOW_ID python3 -c 'import pty; pty.spawn([\"bash\", \"-i\", \"-c\", \"true\"])' > /tmp/plain.txt 2>&1; [ -s /tmp/plain.txt ] && ! grep -q 'TAYLOR OS' /tmp/plain.txt")"
vm term-open "hyprctl dispatch exec 'kitty --class termlook' >/dev/null; sleep 4; hyprctl clients | grep -c termlook"
shot term-1-window
vm term-end "pkill -u tester -f '[k]itty --class termlook'; true"
