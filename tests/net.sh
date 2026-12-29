#!/bin/bash
# Host and two guests over a room service:  bash tests/net.sh [mod=a,b] [lag=.05] [cut] [server=https://…]   default: node web/serve.mjs 8787 has to run
cd "$(dirname "$0")/.."; G=/c/Godot/Godot_v4.8-stable_win64_console.exe; S=server=http://127.0.0.1:8787; for x in "$@"; do [[ $x == server=* ]] && S=$x; done
R=$(tr -dc 'ABCDEFGHJKLMNPQRSTUVWXYZ' </dev/urandom | head -c 4); run() { timeout 105 $G --headless --path . -- test net=$1 room=$R $S "${@:2}" 2>&1 | grep -E "^(ok|FAIL)|ERROR|at:" | grep -v "leaked\|BUG: Unref\|string_name\|PagedAll\|~Thread\|Pages in use" | head -20 | sed "s/^/$1 /"; }
run host "$@" & run guest "$@" & run guest "$@" & wait
