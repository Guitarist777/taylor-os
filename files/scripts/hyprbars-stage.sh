#!/usr/bin/env bash
# Her window buttons' plugin (hyprbars: minimise, full screen, close; her pick 2026-11-23), built in its own plain Fedora
# 45 stage of the image build (2026-11-26), against the same Hyprland the image installs. hyprbars-install.sh then puts
# the finished package into the image, only if it was built for the Hyprland there.
#
# Why: Hyprland only loads a plugin built against itself. On 2026-11-25 the sdegler/hyprland COPR rebuilt Hyprland and its
# family on a new hyprgraphics but not the plugin (no title bars in the virtual PC, run 45709330733), and pinning the old
# set broke that night when the COPR deleted the old libraries (build run 45752251318). Why a separate stage: Hyprland's
# developer files need Fedora's mesa developer package, which Bazzite's own mesa blocks (build run 45754308614); the
# plugin itself does not use mesa (it needs Hyprland, hyprutils and GLES only). Nothing of the build reaches her image
# but the one package.
set -euo pipefail

SRC_URL="https://download.copr.fedorainfracloud.org/results/sdegler/hyprland/srpm-builds/11336655/hyprland-plugins-0.57.0-1.src.rpm"
SRC_SHA256="0548c9d18485c8c46280f11eb0c7c58184a93244c6340cd536c9d57a9ab32b99"
TOP=/tmp/hyprbars-build
OUT=/out

mkdir -p "$TOP" "$OUT"
dnf5 -y install dnf5-plugins rpm-build python3
dnf5 -y copr enable sdegler/hyprland
dnf5 -y install hyprland
echo "hyprbars: building against $(rpm -q hyprland)"
curl -fsSL --retry 3 -o "$TOP/src.rpm" "$SRC_URL"
echo "$SRC_SHA256  $TOP/src.rpm" | sha256sum -c -
rpm -i --define "_topdir $TOP" "$TOP/src.rpm"
# TAYLOR OS patch (2026-11-29, her ask "drag a window to the top ... it should fill the whole screen"): the plugin swallowed
# every press on a title bar and the release after it, so Hyprland's binds never saw a title-bar drag and the desktop's drag
# watcher (windows.lua) never snapped one (VM runs 46322262285 and 46325724604: the drag and its zone were seen, never the
# drop; Hyprland fires a release bind only for a press it saw). Now only a press on one of the bar's buttons (minimise,
# full screen, close) is swallowed, with its release; a press that starts a drag goes on to Hyprland like any other, so
# the drag watcher sees the press and the release. The build stops if the patch no longer applies.
( cd "$TOP/SOURCES"
  tar xzf v0.57.0.tar.gz
  f=hyprland-plugins-0.57.0/hyprbars/barDeco.cpp
  python3 - "$f" <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
old = ("    info.cancelled   = true;\n    m_bCancelledDown = true;\n\n"
       "    if (doButtonPress(BARPADDING, BARBUTTONPADDING, HEIGHT, COORDS, BUTTONSRIGHT))\n        return;\n")
new = ("    // TAYLOR OS: only a press on one of the bar's buttons is swallowed (with its release); a press that starts a drag goes on\n"
       "    // to Hyprland, so the desktop's drag watcher sees it and the release, and snaps the window where she lets go\n"
       "    if (doButtonPress(BARPADDING, BARBUTTONPADDING, HEIGHT, COORDS, BUTTONSRIGHT)) {\n"
       "        info.cancelled   = true;\n        m_bCancelledDown = true;\n        return;\n    }\n")
if s.count(old) != 1:
    sys.exit("hyprbars: the TAYLOR OS press patch no longer applies")
open(p, "w").write(s.replace(old, new))
print("hyprbars: TAYLOR OS press patch applied")
PY
  tar czf v0.57.0.tar.gz hyprland-plugins-0.57.0
  rm -rf hyprland-plugins-0.57.0 )
dnf5 -y builddep "$TOP/SPECS/hyprland-plugins.spec"
[ "$(rpm -q --qf '%{VERSION}-%{RELEASE}' hyprland-devel)" = "$(rpm -q --qf '%{VERSION}-%{RELEASE}' hyprland)" ] \
  || { echo "hyprbars: hyprland-devel $(rpm -q hyprland-devel) does not match $(rpm -q hyprland)"; exit 1; }
rpmbuild --define "_topdir $TOP" --define "dist .fc45.taylor" -bb "$TOP/SPECS/hyprland-plugins.spec"
cp "$TOP"/RPMS/x86_64/hyprland-plugin-hyprbars-[0-9]*.taylor.x86_64.rpm "$OUT/"
rpm -q --qf '%{VERSION}-%{RELEASE}\n' hyprland > "$OUT/built-against.txt"
ls -la "$OUT"
echo "hyprbars: built for $(cat "$OUT/built-against.txt")"
