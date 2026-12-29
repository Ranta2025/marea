#!/usr/bin/env bash
# Renders the launcher PNGs (Android 7) from assets/icon/icon.svg.
# Needs chromium and ffmpeg.
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
# Chromium does not render windows as small as an icon: draw big, then scale.
chromium --headless --disable-gpu --hide-scrollbars \
  --user-data-dir="$scratch/profile" --default-background-color=00000000 \
  --window-size=768,768 --screenshot="$scratch/icon.png" \
  "file://$PWD/assets/icon/icon.svg" >/dev/null 2>&1
for pair in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do
  ffmpeg -v error -y -i "$scratch/icon.png" -pix_fmt rgba \
    -vf "scale=${pair#*:}:${pair#*:}:flags=area" -frames:v 1 -update 1 \
    "android/app/src/main/res/mipmap-${pair%:*}/ic_launcher.png"
done
