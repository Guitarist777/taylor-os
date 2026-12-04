# Her dream brief, step 1 (2026-12-03): the dock gains Scriptorium, Edge Board and Key Vault (after Messages, before the
# Mixer); the clock card has a line of sky and weather under the greeting, and the mixer sits below the taller card; the
# music card says NOW PLAYING. The three new slots' launchers refuse anything but their own pages.
. .github/vm/checks/lib.sh
expect dream 9
QL='timeout 8 quickshell log --pid $(pgrep -u tester -x quickshell | head -1) 2>&1'
LAYER="hyprctl -j layers | python3 -c 'import json,sys; d=json.load(sys.stdin); L={l[\"namespace\"]:l for m in d.values() for v in m[\"levels\"].values() for l in v}; c=L.get(\"taylor-clock\"); x=L.get(\"taylor-mixer\"); print(\"CLOCK\", c and (c[\"y\"], c[\"h\"]), \"MIXER\", x and x[\"y\"]); sys.exit(0 if c and x and x[\"y\"] >= c[\"y\"] + c[\"h\"] else 1)'"

vm dream-1 \
  "sleep 20" \
  "$(ok 'the dock has Scriptorium, Edge Board and Key Vault after Messages' "$QL | grep -oE 'slots at y=[0-9]+ x=[0-9,]+ \(dial, [a-z, ]+\)' | tail -1 | grep -q 'messages, scriptorium, edgeboard, keyvault, mixer, settings, power)'")" \
  "$(ok 'the dock with her three new apps loaded with no QML errors' "! $QL | grep -iE 'Dock.qml' | grep -qiE 'error|TypeError|ReferenceError|not defined|Unable'")" \
  "$(ok 'the clock card reads the weather into its line' "$QL | grep -E 'taylor-clock: weather ' | tail -1 | grep -qE 'weather [A-Za-z0-9]'")" \
  "$(ok 'the clock card and the music card loaded with no QML errors' "! $QL | grep -iE 'ClockCard.qml|MediaCard.qml|Mixer.qml' | grep -qiE 'error|TypeError|ReferenceError|not defined|Unable'")" \
  "$(ok 'the mixer sits below the taller clock card' "$LAYER")" \
  "$(ok 'the music card is labelled NOW PLAYING' "grep -q 'text: \"NOW PLAYING\"' /usr/share/taylor-os/quickshell/MediaCard.qml")" \
  "$(ok 'the TAYLOR page opener refuses any page but her two' "/usr/libexec/taylor-open-app --page settings; [ \$? = 2 ]")" \
  "$(ok 'Key Vault says plainly when it is not installed' "/usr/libexec/taylor-open-keyvault | grep -q 'not installed'; [ \${PIPESTATUS[0]} = 1 ]")" \
  "$(ok 'the dock knows what is on the PC (taylor-dock-apps still runs)' "/usr/libexec/taylor-dock-apps >/dev/null")" \
  "$QL | grep -E 'taylor-clock|slots at' | tail -4" "$LAYER"
shot dream-1-desktop
