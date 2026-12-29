#!/bin/bash
# Rubbish messages against every game, eight at a time.   bash tests/fuzz.sh [ids]
cd "$(dirname "$0")/.."; O=$(mktemp -d); G=/c/Godot/Godot_v4.8-stable_win64_console.exe
echo ${@:-$(ls modules)} | tr ' ' '\n' | awk '{a[NR%8]=a[NR%8] "," $0} END {for (i in a) print substr(a[i],2)}' | xargs -P 8 -I{} bash -c 'timeout 105 '$G' --headless --path . -- test fuzz mod={} > $(mktemp -p '$O') 2>&1'
grep -h "^ok" $O/* | wc -l; grep -h "FAIL\|FUZZ" $O/* | sort | uniq -c; grep -h -A1 "SCRIPT ERROR" $O/* | grep -v "^--" | paste - - | sort | uniq -c | sort -rn | cut -c1-240 | head -${MAX:-40}
