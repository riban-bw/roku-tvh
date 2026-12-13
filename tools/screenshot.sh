#!/bin/sh
# Captures what the sideloaded app shows on the Roku as a store-sized
# screenshot: docs/screenshots/NAME.jpg, 1920x1080 JPEG. A Roku with a
# 720p interface captures 1280x720, which is scaled up.
#   ROKU_PASS=devpassword tools/screenshot.sh NAME
# ROKU_IP defaults to 192.168.1.151, ROKU_USER to rokudev.
set -e
name=$1
[ -n "$name" ] || { echo "usage: ROKU_PASS=... $0 NAME"; exit 1; }
[ -n "$ROKU_PASS" ] || { echo "Set ROKU_PASS=<developer mode password>"; exit 1; }
ip=${ROKU_IP:-192.168.1.151}
user=${ROKU_USER:-rokudev}
dir=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$dir/out"
code=$(curl -sS -o "$dir/out/screenshot.html" -w '%{http_code}' --digest --user "$user:$ROKU_PASS" \
	-F "mysubmit=Screenshot" "http://$ip/plugin_inspect")
[ "$code" = 200 ] || { echo "Screenshot failed: HTTP $code from http://$ip/plugin_inspect"; exit 1; }
path=$(grep -oE 'pkgs/dev\.(jpg|png)' "$dir/out/screenshot.html" | head -1)
[ -n "$path" ] || { echo "No screenshot in the Roku's reply (is the dev app running?)"; exit 1; }
raw="$dir/out/screenshot-raw.${path##*.}"
curl -sS -f -o "$raw" --digest --user "$user:$ROKU_PASS" "http://$ip/$path?time=$(date +%s)"
python3 - "$raw" "$dir/docs/screenshots/$name.jpg" <<'EOF'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
if im.size != (1920, 1080):
    im = im.resize((1920, 1080), Image.LANCZOS)
im.save(sys.argv[2], "JPEG", quality=92)
print(sys.argv[2], im.size)
EOF
