#!/usr/bin/env bash
# Takes the six Play Store screenshots from the `og` emulator (Pixel-class, 1080x2400).
# Run from the repo root on the Mac with the emulator booted and the debug APK installed:
#   bash store/android/screenshots.sh
# ponytail: coordinates are for 1080x2400; adjust TAB_Y etc. if the layout moves.
set -e
ADB=${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb
OUT=store/android/screenshots; mkdir -p "$OUT"
PKG=app.oneglove.android
shot() { sleep "${2:-3}"; $ADB exec-out screencap -p > "$OUT/$1.png"; echo "$1"; }
tab() { $ADB shell input tap "$1" 2232; }
back() { $ADB shell input keyevent 4; sleep 1; }
start() { $ADB shell am force-stop $PKG; $ADB shell am start -n $PKG/.MainActivity >/dev/null; sleep 7; }

$ADB emu geo fix -122.9532 50.1155 >/dev/null 2>&1 || true
start
shot 01-home 1
tab 402;  shot 02-map 6
tab 678;  shot 03-gloves 3
$ADB shell input tap 300 1300; shot 04-detail 4; back
start
$ADB shell input tap 804 2010; sleep 3; back          # FAB opens the camera first; back returns to the form
shot 05-found 2
start
tab 952;  shot 06-lost 3
echo "done → $OUT"
