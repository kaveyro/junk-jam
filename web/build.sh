#!/bin/bash
# Builds the page into web/build/site:  bash web/build.sh [windows]
# Works on a snapshot, so that nobody's half-written file gets in: cartridges that do not parse are left out, a broken core stops the build.
set -u; cd "$(dirname "$0")/.." || exit 1; ROOT=$(pwd -W); G=${GODOT:-/c/Godot/Godot_v4.8-stable_win64_console.exe}; B=web/build; mkdir -p $B/export $B/windows web/build/snap; touch web/build/.gdignore
python - <<'P' || exit 1
import shutil, os
S = 'web/build/snap'                                  # fresh copy, only the import cache stays
for d in ['core', 'kits', 'modules', 'boards', 'maps', 'editor', 'data', 'sound', 'assets', 'tests']:
    shutil.rmtree(f'{S}/{d}', ignore_errors=True)
    if os.path.isdir(d): shutil.copytree(d, f'{S}/{d}', ignore=shutil.ignore_patterns('gallery.gd', '__pycache__', '*.tmp'))
shutil.copytree('.godot', f'{S}/.godot', dirs_exist_ok=True, ignore=shutil.ignore_patterns('slot*', 'imp', 'editor', 'shader_cache'))
os.makedirs(f'{S}/web/page', exist_ok=True)
for f in ['main.tscn', 'project.godot', 'web/page/shell.html']: shutil.copy(f, f'{S}/{f}')
t = open('export_presets.cfg', encoding='utf-8').read().replace('"../allwaerts', '"' + os.path.abspath('../allwaerts').replace('\\', '/'))
open(f'{S}/export_presets.cfg', 'w', encoding='utf-8', newline='\n').write(t)
P
grep -rl 'valid=false' --include=*.import modules sound assets data 2>/dev/null | sed 's/^/IMPORT FAILED (delete the .import file, import again): /'
S=web/build/snap
for round in 1 2 3; do E=$(timeout 60 $G --headless --path $S -- test syntax 2>&1 | grep BROKEN | sed 's|.*res://||' | grep -v "^tests/" | sort -u); [ -z "$E" ] && break
	echo "$E" | grep "^core/" && exit 1
	for f in $E; do echo "left out: $f"; case $f in modules/*) rm -rf "web/build/snap/$(dirname "${f:?}")";; *) rm -f "web/build/snap/${f:?}";; esac; done; done
$G --headless --path $S --export-release Web "$ROOT/web/build/export/index.html" 2>&1 | grep -E "ERROR|rror:" | head; [ -s $B/export/index.pck ] || exit 1
mkdir -p web/build/site; rm -f web/build/site/*; N=web/build/site
cp $B/export/index.html $B/export/index.js web/page/{p.html,start.js,ps5.js,icon.svg,licenses.txt} assets/nunito.woff2 $N/; cp $B/export/index.audio*.js web/page/{title.jpg,shader.json} $N/ 2>/dev/null
gzip -9 -n -c $B/export/index.wasm | split -b 20000000 -d -a 1 --additional-suffix=.bin - $N/wasm & gzip -9 -n -c $B/export/index.pck | split -b 20000000 -d -a 1 --additional-suffix=.bin - $N/pck & wait
l() { (cd $N; stat -c %s $1?.bin | paste -sd,); }; V=$(cat $N/*.bin | sha256sum | head -c 10); echo $V > $B/version
sed -i "s|<script src=\"start.js\">|<script>window.PACKED = {wasm: [$(l wasm)], pck: [$(l pck)]}; window.BUILD = '$V';</script>\n&|; s|src=\"index.js\"|src=\"index.js?$V\"|; s|src=\"start.js\"|src=\"start.js?$V\"|; s|src=\"ps5.js\"|src=\"ps5.js?$V\"|" $N/index.html
printf '/*.bin\n  Cache-Control: public, max-age=31536000, immutable\n/*\n  X-Content-Type-Options: nosniff\n  Referrer-Policy: no-referrer\n' > $N/_headers
echo "$(ls $S/modules | wc -l) games, build $V, $(du -sh $N | cut -f1)"
if [ "${1:-}" = windows ]; then $G --headless --path $S --export-release Windows "$ROOT/web/build/windows/JunkJam.exe" 2>&1 | grep -E "ERROR|rror:" | head; ls -la $B/windows; fi
