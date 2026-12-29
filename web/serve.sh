#!/bin/bash
# (Re)starts the local page server on port 8787 in the background.  bash web/serve.sh
cd "$(dirname "$0")/.."; [ -f web/build/serve.pid ] && taskkill //F //T //PID $(cat web/build/serve.pid) >/dev/null 2>&1; : > web/build/serve.log; node web/serve.mjs 8787 > web/build/serve.log 2>&1 & for i in $(seq 40); do grep -q ready web/build/serve.log && break; sleep .25; done; cat web/build/serve.log
