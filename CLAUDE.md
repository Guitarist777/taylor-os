# CLAUDE.md (taylor-os)

TaylorOS is the owner's Linux desktop: a bootc / BlueBuild image (`recipes/`, `files/`) with a Hyprland session and a Quickshell desktop (`files/system/usr/share/taylor-os/quickshell/`). Her assistant, TAYLOR, lives in a separate private repo; read its CLAUDE.md for the full working rules.

**This repo is public.** Nothing private goes in it: no personal details, no messages, no keys, nothing about job searching, nothing copied from TAYLOR's private files.

## Rules
- **Branches.** Work happens on the current update branch (`next-update-3` as of 2026-12-08), never straight on `main`. `main` builds the image her PC updates from, so a change reaches her desktop only when she says **"ship it"**; a reboot needs her OK. Markdown-only changes don't start a build.
- **Never force-push.** Plain fast-forward pushes, each item committed on its own.
- **Test before handing over.** VM checks live in `.github/vm/` (workflows `vm-phase.yml`, `vm-test.yml`); `tools/local-preview.sh` is a quick look. Her screen is 2560x1440 at 240 Hz: check how motion feels (frame cost, mid-animation frames), not only that it opens, and press controls with real mouse clicks.
- **Motion follows the clock** (a Timer reading `Date.now()`), not Qt's NumberAnimation/Behavior: those stall under her desktop's threaded render loop. Every animation honours `Theme.still` (reduced motion, or a game is running).
- **Overlays** never take the keyboard (`WlrKeyboardFocus.None`) and let clicks through (`mask: Region {}`) unless they are meant to be clicked.
- **Shaders** are compiled with `/usr/lib64/qt6/bin/qsb --glsl "300 es,330" --hlsl 50 --msl 12`; commit the `.frag` and the `.qsb` together.
- **Never pop a password prompt** and never weaken security to avoid one; take passwordless routes.
- **Where you are running decides what you may claim.** A cloud thread has only this git copy: it cannot run the VM or touch her PC. Say what still needs testing on the tower and never call an untested change done.
- Talk to her in plain words, no code in what she reads; she approves, she does not debug.
