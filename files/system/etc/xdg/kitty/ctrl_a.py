# Ctrl+A in the TaylorOS terminal (her ask, 2026-12-22).
# Claude Code in front: erase the message box. It has no select all, its clearInput action does nothing in 2.1.355, and
# Esc Esc would interrupt a reply, so: delete back to the start, then forward to the end. Ctrl+Y brings the text back.
# Anything else: copy everything in the window, as before.
import os

from kittens.tui.handler import result_handler

COPY_ALL = (
    "launch --type=background --stdin-source=@screen_scrollback sh -c "
    "'wl-copy && notify-send -a Terminal -t 1500 \"Copied everything in the window\"'"
)

LINES = 200     # each press takes one line and the next its line break; extra presses on an empty box do nothing


def main(args):
    pass


def claude_in_front(window):
    for p in window.child.foreground_processes:
        cmd = p.get('cmdline') or []
        if cmd and os.path.basename(cmd[0]) == 'claude':
            return True
    return False


@result_handler(no_ui=True)
def handle_result(args, answer, target_window_id, boss):
    w = boss.window_id_map.get(target_window_id)
    if w is None:
        return
    if claude_in_front(w):
        for key in ('ctrl+u', 'ctrl+k'):
            for _ in range(LINES):
                w.send_key(key)
    else:
        boss.combine(COPY_ALL, w)
