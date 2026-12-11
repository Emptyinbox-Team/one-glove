#!/bin/bash
# Retake the App Store screenshots on the 6.9" simulator. Run from the repo root after a simulator Debug build:
#   cd ios && xcodebuild -project OneGlove.xcodeproj -scheme OneGlove -sdk iphonesimulator -derivedDataPath build/dd build
# The -ogTab / -ogOpen launch arguments are read in RootView.debugLaunch (Debug builds only).
set -e
S="${1:-iPhone 18 Pro Max}"
OUT="store/ios/screenshots"; mkdir -p "$OUT"
xcrun simctl boot "$S" 2>/dev/null || true
xcrun simctl bootstatus "$S" >/dev/null
xcrun simctl install "$S" ios/build/dd/Build/Products/Debug-iphonesimulator/OneGlove.app
xcrun simctl privacy "$S" grant location app.oneglove.ios
xcrun simctl location "$S" set 51.5145,-0.1300
xcrun simctl status_bar "$S" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
shot() { xcrun simctl terminate "$S" app.oneglove.ios 2>/dev/null || true; xcrun simctl launch "$S" app.oneglove.ios -ogShots YES $2 >/dev/null; sleep 20; xcrun simctl io "$S" screenshot "$OUT/$1.png"; }
shot 01-home ''
shot 02-map '-ogTab map'
shot 03-gloves '-ogTab gloves'
shot 04-detail '-ogOpen detail'
shot 05-found '-ogOpen found'
shot 06-lost '-ogTab lost'
