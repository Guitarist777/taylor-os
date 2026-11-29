# Momentum's new-tab page on her desktop (her ask 2026-11-29): under TAYLOR's dial the day's quote (real, hand-picked;
# the author, a heart to keep it and a skip on hover) and today's focus (type it, tick it, clear it); a greeting on the
# clock card. Real mouse and keyboard throughout.
. .github/vm/checks/lib.sh
expect quote 10
W=1280; HH=800
QS='$Q call quote state'
PL='$Q call quote places'
STF='"${XDG_STATE_HOME:-$HOME/.local/state}/taylor-os/today.json"'
at() { tr -d '\r' < "out/$1.txt" | grep -E "^$2 [0-9]+ [0-9]+\$" | tail -1 | cut -d' ' -f2-; }

vm quote-start \
  "$WH" \
  "$(ok 'the quote list is on the PC (100+ real quotes, each with its author)' "python3 -c 'import json; q=json.load(open(\"/usr/share/taylor-os/quotes.json\"))[\"quotes\"]; assert len(q) >= 100 and all(x[\"author\"] and x[\"text\"] for x in q)'")" \
  "$(ok 'a quote shows under the dial' "$QS | grep -qE 'quote=[0-9]+'")" \
  "$(ok 'the quote sits below the status line and clear of the chips row at the bottom' "hyprctl -j layers | python3 -c 'import json,sys
for m in json.load(sys.stdin).values():
    for lv in m.get(\"levels\", {}).values():
        for l in lv:
            if l.get(\"namespace\") == \"taylor-quote\": print(\"QL\", l[\"y\"], l[\"h\"]); sys.exit(0 if l[\"y\"] + l[\"h\"] <= $HH - 66 else 1)
sys.exit(1)'")" \
  "$QS" "$PL"
s=$(screen quote-start); [ -n "$s" ] && { W=${s% *}; HH=${s#* }; }
shot quote-1-desktop
read QX QY < <(at quote-start quote)
$V move "$QX" "$QY" $W $HH; sleep 0.8
shot quote-2-hover
read KX KY < <(at quote-start keep)
$V click "$KX" "$KY" $W $HH; sleep 1.5
vm quote-kept "$(ok 'the heart keeps the quote' "$QS | grep -q 'kept=true' && grep -q '\"kept\": \[[0-9]' $STF")" "$QS; cat $STF"
OLD=$(tr -d '\r' < out/quote-kept.txt | grep -oE 'quote=[0-9]+' | tail -1)
read SX SY < <(at quote-start skip)
$V move "$QX" "$QY" $W $HH; sleep 0.4
$V click "$SX" "$SY" $W $HH; sleep 1.5
vm quote-skipped "$(ok 'skip shows another quote' "! $QS | grep -q '${OLD:-quote=none} '")" \
  "$(ok '...and the skipped one is remembered (it never comes back)' "grep -q '\"skipped\": \[${OLD#quote=}' $STF")" "$QS; cat $STF" "$PL"

# today's focus: click the question, type, Enter; tick it; clear it
read AX AY < <(at quote-skipped ask)
$V click "$AX" "$AY" $W $HH; sleep 1
$V type "Ship the update"; sleep 0.5
$V key ret; sleep 1.5
shot quote-3-focus
vm quote-focus "$(ok 'her typed focus shows under the quote' "$QS | grep -q 'focus=Ship the update done=false'")" "$QS" "$PL"
read CX CY < <(at quote-focus check)
$V click "$CX" "$CY" $W $HH; sleep 1.5
shot quote-4-done
vm quote-done "$(ok 'the checkbox ticks it off' "$QS | grep -q 'done=true'")" "$QS"
read XX XY < <(at quote-focus clear)
$V move "$CX" "$CY" $W $HH; sleep 0.4
$V click "$XX" "$XY" $W $HH; sleep 1.5
vm quote-cleared "$(ok 'the x clears it and the question comes back' "$QS | grep -q 'focus= done=false' && $PL | grep -q '^ask '")" "$QS" "$PL"

vm quote-greet "$(ok 'nothing from the quote or the clock card in the error log' "! timeout 8 quickshell log --pid \$(pgrep -u tester -x quickshell | head -1) 2>&1 | grep -iE '(Quote|ClockCard).qml.*(error|TypeError|ReferenceError)'")"
