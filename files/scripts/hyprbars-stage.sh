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

# The plugin's recipe and source, each pinned (2026-12-01: the COPR moved its files to a new host and the 0.57.0 source
# package we pinned did not come along, so every image build failed at this step, build run 46574337049). The recipe is
# the COPR's own, from its public git at a fixed commit; the source is Hyprland's own release tarball. Same 0.57.0 as before.
SPEC_URL="https://raw.githubusercontent.com/sdegler/hyprlandRPM/c0b4b329925fde640365418c88d9bd4498698184/hyprland-plugins/hyprland-plugins.spec"
SPEC_SHA256="2e46b1752561798034ca1be7947c67bdbd6ea3a5d3758141eb7f5d73380a3af4"
TAR_URL="https://github.com/hyprwm/hyprland-plugins/archive/refs/tags/v0.57.0.tar.gz"
TAR_SHA256="5518cb008dcf7cbb7ab2c1292d1f9c7973f10014d15ca5e80fcac758a5c066ee"
TOP=/tmp/hyprbars-build
OUT=/out

mkdir -p "$TOP" "$OUT"
dnf5 -y install dnf5-plugins rpm-build python3 cpio
dnf5 -y copr enable sdegler/hyprland
# the same Hyprland family the image installs (recipe.yml), so dnf settles on the same Hyprland here as there: on 2026-12-06
# the COPR published hyprland 0.57.2-4 on a new hyprgraphics before rebuilding hyprlock, so the image (which needs hyprlock)
# kept 0.57.2-3 while this stage took -4 and the install check stopped the build (runs 47585208357, twice)
dnf5 -y install hyprland xdg-desktop-portal-hyprland hyprpolkitagent hypridle hyprpaper hyprsunset
# hyprlock (the backup that takes over if her lock screen dies, 2026-11-26) is fetched here and installed by
# hyprbars-install.sh. On 2026-12-06 the COPR moved its family to hyprgraphics 0.8 (libhyprgraphics.so.7) but its hyprlock
# 0.9.7 still needs .so.6, and 0.9.7's source does not build against 0.8 ("CImage is ambiguous"), so every image build
# failed from 2026-12-06 (runs 47585208357 on). While that lasts, the image keeps hyprlock 0.9.7-2 (the one on her PC) with
# the one library file it needs from hyprgraphics 0.7.0, beside the new one (different file names, no clash). Once the
# COPR's own hyprlock installs with the family again, this takes that instead and the compatibility file goes away.
mkdir -p "$OUT/hyprlock"
if dnf5 -y install hyprlock; then
  ( cd "$OUT/hyprlock" && dnf5 download --arch x86_64 "$(rpm -q hyprlock)" )
  echo "hyprlock: the COPR's own $(rpm -q hyprlock) fits this Hyprland"
else
  ( cd "$OUT/hyprlock" && dnf5 download --arch x86_64 hyprlock-0.9.7-2.fc45 hyprgraphics-0.7.0-1.fc45 \
    && rpm2cpio hyprgraphics-0.7.0-1.fc45.x86_64.rpm | cpio -idm './usr/lib64/libhyprgraphics.so.*' \
    && mv usr/lib64/libhyprgraphics.so.* . && rm -rf usr hyprgraphics-0.7.0-1.fc45.x86_64.rpm \
    && test -e libhyprgraphics.so.6 && test -e "$(readlink libhyprgraphics.so.6)" )
  echo "hyprlock: COPR hyprlock does not fit this Hyprland; keeping 0.9.7-2 with libhyprgraphics.so.6"
fi
ls -la "$OUT/hyprlock"
echo "hyprbars: building against $(rpm -q hyprland)"
mkdir -p "$TOP/SPECS" "$TOP/SOURCES"
curl -fsSL --retry 3 -o "$TOP/SPECS/hyprland-plugins.spec" "$SPEC_URL"
echo "$SPEC_SHA256  $TOP/SPECS/hyprland-plugins.spec" | sha256sum -c -
curl -fsSL --retry 3 -o "$TOP/SOURCES/v0.57.0.tar.gz" "$TAR_URL"
echo "$TAR_SHA256  $TOP/SOURCES/v0.57.0.tar.gz" | sha256sum -c -
# rpkg's %autorelease / %autochangelog, as the COPR's own source package had them (release 1, no changelog)
sed -i -e 's/^Release:.*%autorelease.*/Release:        1%{?dist}/' -e '/^%autochangelog/d' "$TOP/SPECS/hyprland-plugins.spec"
grep -q '^Release:        1%{?dist}' "$TOP/SPECS/hyprland-plugins.spec" || { echo "hyprbars: the recipe's release line changed"; exit 1; }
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
  # TAYLOR OS patch 2 (2026-12-01, her report "the minimize button doesn't always work"): an app that draws its own title bar
  # (Edge, Firefox, Chrome, Steam, Ghostty) asks to be minimised through the window protocol, and Hyprland 0.57 drops that
  # request: CWindow::onUpdateState passes on full screen and maximise only, so no window.minimize event ever fires (tested
  # 2026-12-01 in a nested Hyprland: a GTK 3 and a GTK 4 window each asked, no event, nothing on the event socket). Here the
  # plugin listens to each window's own state requests and, on a minimise request, fires the same window.minimize event a
  # taskbar's minimise fires (ForeignToplevelWlr.cpp), which windows.lua already answers by minimising the window.
  # Only listens and emits: no Hyprland function is replaced. The build stops if the patch no longer applies.
  python3 - hyprland-plugins-0.57.0/hyprbars/main.cpp <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
inc = '#include <hyprland/src/state/MonitorState.hpp>\n'
init = 'APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {\n'
lis = '    static auto P3 = Event::bus()->m_events.window.updateRules.listen([&](PHLWINDOW w) { onUpdateWindowRules(w); });\n'
for need in (inc, init, lis):
    if s.count(need) != 1:
        sys.exit("hyprbars: the TAYLOR OS minimise patch no longer applies")
s = s.replace(inc, inc + '#include <hyprland/src/desktop/view/window/WindowBackend.hpp>\n#include <unordered_map>\n')
s = s.replace(init, r"""// TAYLOR OS: an app's own minimise button (see hyprbars-stage.sh, patch 2)
struct STaylorMinWatch {
    PHLWINDOWREF        window;
    CHyprSignalListener listener;
};
static std::unordered_map<void*, STaylorMinWatch> g_taylorMin;

static void taylorWatchMinimize(PHLWINDOW w) {
    if (!w)
        return;
    const auto IT = g_taylorMin.find(w.get());
    if (IT != g_taylorMin.end() && IT->second.window.lock() == w)
        return;
    PHLWINDOWREF ref = w;
    g_taylorMin[w.get()] = {ref, w->backend().m_events.stateRequest.listen([ref](const Desktop::View::SBackendStateRequest& req) {
                                const auto W = ref.lock();
                                if (!W || !W->mapped() || !req.minimized.has_value() || !req.minimized.value())
                                    return;
                                Event::bus()->m_events.window.minimize.emit(W, true);
                            })};
}

static void taylorForgetGone() {
    std::erase_if(g_taylorMin, [](const auto& kv) { return kv.second.window.expired(); });
}

""" + init)
s = s.replace(lis, lis + """    static auto PTAYLOR1 = Event::bus()->m_events.window.open.listen([&](PHLWINDOW w) { taylorWatchMinimize(w); });
    static auto PTAYLOR2 = Event::bus()->m_events.window.destroy.listen([&](PHLWINDOWREF) { taylorForgetGone(); });
    for (auto& w : Desktop::windowState()->windows())
        taylorWatchMinimize(w);
""")
open(p, "w").write(s)
print("hyprbars: TAYLOR OS minimise patch applied")
PY
  # TAYLOR OS patch 3 (2026-12-27, her report: a small window's title bar "starts tripping out and fading in and out"): the
  # bar's fill is drawn through a stencil that keeps it off the window itself. Hyprland's blur ends with the stencil locked
  # against writing (glStencilMask(0x00), OpenGL.cpp renderTextureWithBlurInternal), and the plugin cleared the stencil
  # without unlocking it first, so the clear did nothing and the fill was skipped wherever the blur had left marks: what is
  # behind showed through the bar, with the title and buttons still drawn. Now it unlocks the stencil before clearing it.
  python3 - hyprland-plugins-0.57.0/hyprbars/barDeco.cpp <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
old = "        glClearStencil(0);\n        glClear(GL_STENCIL_BUFFER_BIT);\n\n        g_pHyprOpenGL->setCapStatus(GL_STENCIL_TEST, true);\n"
if s.count(old) != 1:
    sys.exit("hyprbars: the TAYLOR OS stencil patch no longer applies")
open(p, "w").write(s.replace(old, "        glStencilMask(0xFF); // TAYLOR OS: Hyprland's blur leaves it at 0, and a clear obeys it\n" + old))
print("hyprbars: TAYLOR OS stencil patch applied")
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
