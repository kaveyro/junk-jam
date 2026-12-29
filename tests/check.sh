#!/bin/bash
# Every cartridge with bots, four at a time.   bash tests/check.sh [n=2,3,5,8] [quick] [mod=a,b]
cd "$(dirname "$0")/.."; G=/c/Godot/Godot_v4.8-stable_win64_console.exe; T=$(mktemp -d); mods=$(ls modules)
for x in "$@"; do [[ $x == mod=* ]] && mods=$(echo "${x#mod=}" | tr , ' '); done
rest=(); for x in "$@"; do [[ $x == mod=* ]] || rest+=("$x"); done
echo $mods | tr ' ' '\n' | xargs -P ${P:-4} -I{} bash -c 'timeout 170 '"$G"' --headless --path . -- test contract mod={} '"${rest[*]}"' > '"$T"'/{}.txt 2>&1 || echo "FAIL {} exit $?" >> '"$T"'/{}.txt'
for m in $mods; do grep -E "^$m|FAIL" $T/$m.txt; grep -E "SCRIPT ERROR|ERROR:|^   at:" $T/$m.txt | grep -v "resources still\|ObjectDB" | awk '!s[$0]++' | head -${LINES_MAX:-8}; done
