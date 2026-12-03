# TAYLOR OS: Bazzite's own user-motd.sh, except in the TaylorOS terminal (kitty), where TaylorOS's one line replaces Bazzite's
# welcome screen (her mockup, 2026-12-03: "TAYLOR OS · type help to see what works here"; taylor-term.sh). Other terminals
# (Konsole in the KDE backup session) still show it. `ujust toggle-user-motd` still turns it off everywhere.
# Prevent doublesourcing
if [ -z "$USERMOTDSOURCED" ]; then
  USERMOTDSOURCED="Y"
  if test -d "$HOME" && test -z "${KITTY_WINDOW_ID:-}"; then
    if test ! -e "$HOME"/.config/no-show-user-motd; then
      if test -x "/usr/libexec/ublue-motd"; then
        /usr/libexec/ublue-motd
      elif test -s "/etc/user-motd"; then
        cat /etc/user-motd
      fi
    fi
  fi
fi
