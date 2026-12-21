#!/bin/bash
# lamp-warmup — verified in AppPlayer. Prerequisites: tools/appplayer.py header.
set -euo pipefail
cd "$(dirname "$0")"
echo "   [build] uv (C stand-in for the steriliser controller, lamp and valve)"
( cd uv && cc -O2 -o uv uv.c )
echo "   [1/2] uv_server (dart analyze)"
( cd uv_server && dart pub get >/dev/null && dart analyze | tail -1 )
echo "   [2/2] open in AppPlayer, drive it, capture"
rm -f captures/*.png
python3 verify.py
COUNT=$(ls captures/*.png | wc -l | tr -d ' ')
[ "$COUNT" -eq 2 ] || { echo "   expected 2 captures, got $COUNT"; exit 1; }
