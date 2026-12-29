#!/bin/bash
cd "$(dirname "$0")/.."; G=/c/Godot/Godot_v4.8-stable_win64_console.exe
if [ -n "$1" ]; then mkdir -p .godot; until mkdir .godot/imp 2>/dev/null; do [ -n "$(find .godot/imp -maxdepth 0 -mmin +3)" ] && rmdir .godot/imp; sleep 1; done; timeout 100 $G --headless --path . --import >/dev/null 2>&1; rmdir .godot/imp; fi
timeout 50 $G --headless --path . -- test syntax 2>&1 | grep -E "Parse Error|BROKEN|reload \(res" | awk '!s[$0]++'
