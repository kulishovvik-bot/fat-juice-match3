#!/usr/bin/env bash
set -euo pipefail
APK=build/FAT_JUICE_MATCH3.apk
SDK="${ANDROID_HOME:-/usr/local/lib/android/sdk}"
PKG=$("$SDK/build-tools/35.0.0/aapt" dump badging "$APK" | awk -F "'" '/^package: name=/{if (!found) {print $2; found=1}}')
echo "Detected Android package: $PKG"
test -n "$PKG"
adb wait-for-device
adb install -r "$APK"
adb shell pm path "$PKG"
adb logcat -c
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1
sleep 12
adb shell pidof "$PKG"
adb logcat -d -v brief > build/emulator-logcat.txt
if grep -Ei "FATAL EXCEPTION|Fatal signal|SCRIPT ERROR|Parse Error|Failed to load script|GDScript.*error" build/emulator-logcat.txt; then
  echo "Android crash found in logcat"
  exit 1
fi
adb shell input swipe 380 520 520 520 280
sleep 3
adb shell pidof "$PKG"
adb shell screencap -p /sdcard/game-screen.png
adb pull /sdcard/game-screen.png build/game-screen.png
echo "Android install, launch, swipe and screenshot checks passed"
