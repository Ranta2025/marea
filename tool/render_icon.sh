#!/usr/bin/env bash
# Renders the launcher PNGs (Android 7) and the pictures of the notifications
# from assets/icon.
# Needs chromium and ffmpeg.
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
# Chromium does not render windows as small as an icon: draw big, then scale.
render() { # name, size, target
  [[ -f "$scratch/$1.png" ]] || chromium --headless --disable-gpu \
    --hide-scrollbars --user-data-dir="$scratch/profile" \
    --default-background-color=00000000 --window-size=768,768 \
    --screenshot="$scratch/$1.png" "file://$PWD/assets/icon/$1.svg" >/dev/null 2>&1
  ffmpeg -v error -y -i "$scratch/$1.png" -pix_fmt rgba \
    -vf "scale=$2:$2:flags=area" -frames:v 1 -update 1 "$3"
}
res=android/app/src/main/res
for pair in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do
  render icon "${pair#*:}" "$res/mipmap-${pair%:*}/ic_launcher.png"
done
mkdir -p "$res/drawable-nodpi"
for name in notice_cycle notice_dose; do
  render "$name" 192 "$res/drawable-nodpi/$name.png"
done
