#!/bin/bash
# Pictures from the hidden desktop.   bash tests/shots.sh mod=soccer,tanks n=6 at=6,20 [cross=ice] [intro]   or   phase=lobby    ->  shots/*.jpg
cd "$(dirname "$0")/.."; mkdir -p .godot; while :; do for l in 1 2 3; do mkdir .godot/slot$l 2>/dev/null && break 2; [ -n "$(find .godot/slot$l -maxdepth 0 -mmin +4 2>/dev/null)" ] && rmdir .godot/slot$l; done; sleep 1; done; trap "rmdir .godot/slot$l" EXIT      # three windows at a time
s=${SECS:-100}; k=shots; [[ "$*" == *phase=* ]] && k=
pwsh -NoProfile -File tests/abseits.ps1 $s C:/Godot/Godot_v4.8-stable_win64_console.exe --path . --audio-driver Dummy --resolution ${RES:-1280x720} --windowed -- test $k "$@" 2>&1 | grep -E "SCRIPT|ERROR|  at:" | grep -v "leaked\|~Utilities\|Lambda capture\|lambda_callable" | awk '!z[$0]++' | head -12
