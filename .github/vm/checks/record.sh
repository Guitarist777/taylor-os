# Screen recording (her ask 2026-11-29): Windows key + Shift + R, then drag over a part or click the screen; the red pill
# above the clock (or the keys again) stops it; then the same little picture as a screenshot: left alone it is saved to
# Videos/Screen Recordings. Real keys and the real mouse throughout. (The virtual PC has no NVIDIA card: x264 here.)
. .github/vm/checks/lib.sh
expect record 13
W=1280; HH=800
HELPER=$(gzip -9c .github/vm/checks/shots_helper.py | base64 -w0)
V_DIR='"$(/usr/libexec/taylor-screenshot where-videos)"'
C_DIR='"$(/usr/libexec/taylor-screenshot where-temp)"'
KEPT="ls $V_DIR/*.mp4 2>/dev/null | wc -l"
NEWV="ls -t $V_DIR/*.mp4 2>/dev/null | head -1"
DIMS="ffprobe -v error -select_streams v:0 -show_entries stream=width,height:format=duration -of csv=p=0 \"\$($NEWV)\" | tr '\n' ' '"
PILL="hyprctl -j layers | python3 -c 'import json,sys
f=None
for m in json.load(sys.stdin).values():
    for lv in m.get(\"levels\", {}).values():
        for l in lv:
            if l.get(\"namespace\") == \"taylor-record\": f = l
print(\"PILL\", *([f[k] for k in (\"x\", \"y\", \"w\", \"h\")] if f else [\"none\"]))'"
QSLOG='timeout 8 quickshell log --pid $(pgrep -u tester -x quickshell | head -1) 2>&1 | grep -E "taylor-(record|shot)" | tail -6'

vm record-start \
  "echo $HELPER | base64 -d | gunzip > /tmp/s.py && echo helper-ok" "$WH" \
  "$(ok 'wf-recorder, ffmpeg and the recorder are on the PC' "command -v wf-recorder && command -v ffprobe && [ -x /usr/libexec/taylor-record ]")" \
  "$(ok 'Windows key + Shift + R is bound' "hyprctl -j binds | grep -q taylor-record || hyprctl binds | grep -B4 -A5 'key: R\$' | grep -q 'modmask: 65'")" \
  "rm -rf $V_DIR $C_DIR; /usr/libexec/taylor-screenshot where-videos"
s=$(screen record-start); [ -n "$s" ] && { W=${s% *}; HH=${s#* }; }

# Esc on the choose screen: nothing records
$V key meta_l-shift-r; sleep 2
shot record-0-choose
$V key esc; sleep 2
vm record-cancel "$(ok 'Esc on the choose screen records nothing' "! pgrep -x wf-recorder && $PILL | grep -q none")" "pgrep -a wf-recorder; $PILL"

# drag over a part: it records, the pill shows; a click on the pill stops it
$V key meta_l-shift-r; sleep 2
$V drag 200 150 840 510 $W $HH; sleep 4
shot record-1-pill
vm record-on \
  "$(ok 'a drag starts recording that part' "pgrep -x wf-recorder")" \
  "$(ok '...and the red pill shows above the clock' "$PILL | grep -qv none")" \
  "$PILL" "pgrep -a wf-recorder; cat \$XDG_RUNTIME_DIR/taylor-record.log | tail -3" "$QSLOG"
read PX PY PW PH < <(tr -d '\r' < out/record-on.txt | grep -oE 'PILL [0-9]+ [0-9]+ [0-9]+ [0-9]+' | tail -1 | cut -d' ' -f2-)
$V click $((${PX:-0} + ${PW:-0} / 2)) $((${PY:-0} + ${PH:-0} / 2)) $W $HH; sleep 2.5
# (the little picture comes up where the pill was, under the pointer, and stays while it is pointed at: move away, as she would)
# It stays 6 s once the pointer leaves, so it is looked at straight away (2026-11-30: a slow test PC took the picture
# first and the check then came after the 6 s, though the little picture had shown).
$V move 400 300 $W $HH; sleep 0.3
vm record-off \
  "$(ok 'a click on the pill stops it' "! pgrep -x wf-recorder && $PILL | grep -q none")" \
  "$(ok '...and its little picture shows, not saved yet' "python3 /tmp/s.py layer | grep -qv none && [ \$($KEPT) = 0 ]")" \
  "python3 /tmp/s.py layer; ls -l $C_DIR" "$QSLOG"
shot record-2-stopped
sleep 8
vm record-kept \
  "$(ok 'left alone, the recording is saved to Videos/Screen Recordings' "[ \$($KEPT) = 1 ]")" \
  "$(ok '...a real video of the part she dragged over, about 4 s long' "$DIMS | awk -F'[ ,]+' 'NF>=3 {ok=(\$1>=620 && \$1<=660 && \$2>=340 && \$2<=380 && \$3>=2)} END {exit !ok}'")" \
  "$(ok '...and its first-frame picture is cleared away' "! ls $C_DIR/*.png 2>/dev/null | grep -q .")" \
  "$DIMS; ls -l $V_DIR $C_DIR"

# click the screen (no drag): all of it; the keys again stop it
$V key meta_l-shift-r; sleep 2
$V click 640 400 $W $HH; sleep 3
vm record-full-on "$(ok 'a click on the screen records all of it' "pgrep -x wf-recorder")" "pgrep -a wf-recorder"
$V key meta_l-shift-r; sleep 4
vm record-full-off \
  "$(ok 'Windows key + Shift + R again stops it' "! pgrep -x wf-recorder && python3 /tmp/s.py layer | grep -qv none")" "python3 /tmp/s.py layer"
sleep 8
vm record-full-kept \
  "$(ok '...saved, the size of the whole screen' "[ \$($KEPT) = 2 ] && $DIMS | grep -qE '^$W,$HH '")" \
  "$DIMS" "$QSLOG"
