#!/bin/bash
# Plays every game once in the browser (8 bots), reports errors and slow ones, writes web/page/shader.json.   bash web/shaders.sh [part/of, e.g. 1/3]   then:  bash web/shaders.sh join
cd "$(dirname "$0")/.."; if [ "$1" = join ]; then echo '[]' > web/build/raw_all.json; node web/shader.mjs http://127.0.0.1:8787 none; exit; fi
i=${1%/*}; n=${1#*/}; TAG=p$i P=4 MAX=115 node web/shader.mjs http://127.0.0.1:8787 $(ls web/build/snap/modules | awk -v i=$i -v n=$n 'NR%n==i%n' | paste -sd,)
