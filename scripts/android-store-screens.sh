#!/bin/bash
# Takes the Google Play pictures on the emulator scripts/android-emulator.sh started, with a clean status bar.
# Usage: scripts/android-store-screens.sh <phone|tablet-10inch|tablet-7inch>
# The two tablet sets use the ab-api37-tablet emulator. Look at every picture before it goes in.
set -euo pipefail
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
cd "$(dirname "$0")/../android/AmritBani"
ADB=("${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb" -s emulator-5576)
APP=com.omspark.amritbani.debug
OUT=../../playstore/screenshots/$1
BUILD=$(mktemp)
./gradlew -q assembleDebug assembleDebugAndroidTest > "$BUILD" 2>&1 || { grep -v "^w:" "$BUILD"; echo "The build failed. Nothing was run."; exit 1; }     # never the old app
"${ADB[@]}" install -r -g app/build/outputs/apk/debug/app-debug.apk > /dev/null
"${ADB[@]}" install -r app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk > /dev/null
FILES=/sdcard/Android/data/$APP/files/test
"${ADB[@]}" shell mkdir -p "$FILES"
ffmpeg -v error -y -i ../../data/raw/kirtan-youtube/iPmq5zZn4g8.wav -t 125 -ac 1 -ar 16000 -f s16le "${TMPDIR:-/tmp}/kirtan.pcm"
"${ADB[@]}" push "${TMPDIR:-/tmp}/kirtan.pcm" "$FILES/kirtan.pcm" > /dev/null

demo() { "${ADB[@]}" shell am broadcast -a com.android.systemui.demo -e command "$@" > /dev/null; }
restore() {
  demo exit
  "${ADB[@]}" shell "wm size reset; wm density reset; settings put global sysui_demo_allowed 0"
}
trap restore EXIT
"${ADB[@]}" shell "input keyevent WAKEUP; wm dismiss-keyguard; svc power stayon true; settings put global sysui_demo_allowed 1" > /dev/null
# Demo mode leaves notification icons in the status bar on Android 17, so each one is put off for an hour.
"${ADB[@]}" shell cmd notification list | tr -d '\r' | while read -r key; do
  [[ -n $key ]] && "${ADB[@]}" shell "cmd notification snooze --for 3600000 '$key'" < /dev/null > /dev/null 2>&1 || true
done
[[ $1 == tablet-7inch ]] && "${ADB[@]}" shell "wm size 1200x1920; wm density 320" && sleep 3
demo enter
demo clock -e hhmm 0941
demo battery -e level 100 -e plugged false
demo network -e wifi show -e level 4 -e fully true
demo network -e mobile hide
demo notifications -e visible false
"${ADB[@]}" shell am instrument -w -e class com.omspark.amritbani.StoreScreensTest -e store yes "$APP.test/androidx.test.runner.AndroidJUnitRunner" | grep -E "OK|FAIL|Error|Exception|at com.omspark" || true
mkdir -p "$OUT"
"${ADB[@]}" pull "/sdcard/Android/data/$APP/files/store/." "$OUT" > /dev/null
ls "$OUT"
