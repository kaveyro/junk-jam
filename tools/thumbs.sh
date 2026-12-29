#!/bin/bash
# Small pictures for the shelf:  bash tools/thumbs.sh [ids...]   -> assets/thumbs/<id>.jpg (400x225, from a round played by bots; AT=second)
cd "$(dirname "$0")/.."; mkdir -p assets/thumbs; L=${@:-$(ls modules)}; A=${AT:-16}
echo $L | tr ' ' '\n' | xargs -P 3 -n 6 bash -c 'RES=960x540 bash tests/shots.sh mod=$(echo "$@" | tr " " ,) n=5 at='$A' name=_t nohud' _ 
for m in $L; do [ -s shots/${m}_${A}_t.jpg ] && ffmpeg -y -loglevel error -i shots/${m}_${A}_t.jpg -vf "crop=iw*.8:ih*.8,scale=400:225:flags=lanczos,eq=saturation=1.08" -q:v 4 assets/thumbs/$m.jpg || echo "no picture: $m"; done; ls assets/thumbs/*.jpg | wc -l
sed -i "s/^compress\/mode=0/compress\/mode=1/; s/^compress\/lossy_quality=.*/compress\/lossy_quality=0.8/" assets/thumbs/*.import 2>/dev/null; bash tests/syntax.sh import | tail -3; sed -i "s/^compress\/mode=0/compress\/mode=1/; s/^compress\/lossy_quality=.*/compress\/lossy_quality=0.8/" assets/thumbs/*.import      # small pictures, a little loss is fine
