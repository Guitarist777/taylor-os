# TAYLOR OS terminal (2026-12-03, her mockup): one line when a terminal window opens, and `help` says what works here.
# Only in kitty (the TaylorOS terminal), only in a shell someone types into, and only the first shell of a window
# (a shell started from inside it does not repeat the line). `help <word>` is still bash's own help.
if [ -n "${BASH_VERSION:-}" ] && [ -n "${KITTY_WINDOW_ID:-}" ] && [[ $- == *i* ]]; then
  if [ -z "${TAYLOR_TERM_HELLO:-}" ] && [ -t 1 ]; then
    export TAYLOR_TERM_HELLO=1
    printf '\033[32mTAYLOR OS\033[0m \033[90m·\033[0m type \033[92mhelp\033[0m to see what works here\n\n'
  fi
  help() {
    if [ $# -gt 0 ]; then builtin help "$@"; return; fi
    cat <<'TXT'

  Copy and paste
    Ctrl+C         copy what's selected (with nothing selected, it stops the running command)
    Ctrl+V         paste (right-click pastes too)
    Ctrl+A         copy everything in this window
    drag over text selects it (what you copied before stays until you press Ctrl+C)

  Handy
    open <thing>   open a file, folder or link in its own app   (open .  opens this folder)
    clear          a clean window
    ujust          TaylorOS's ready-made jobs (updates, fixes, set-ups)
    rpm-ostree status   which TaylorOS version is running

  help <command>   the shell's own help for one of its commands

TXT
  }
fi
