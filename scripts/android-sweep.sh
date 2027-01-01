#!/bin/bash
# Takes pictures of AmritBani's main screens on the emulator, to look at.
# Usage: scripts/android-sweep.sh <en|pa|hi> <sattva|parchment|dusk|lotus> <text size: 1.0 to 2.0> <folder for the pictures>
set -euo pipefail
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
cd "$(dirname "$0")/../android/AmritBani"
ADB=("${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb" -s emulator-5576)
APP=com.omspark.amritbani.debug
BUILD=$(mktemp)
./gradlew -q assembleDebug assembleDebugAndroidTest > "$BUILD" 2>&1 || { grep -v "^w:" "$BUILD"; echo "The build failed. Nothing was run."; exit 1; }     # never the old app
"${ADB[@]}" install -r -g app/build/outputs/apk/debug/app-debug.apk > /dev/null
"${ADB[@]}" install -r app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk > /dev/null
"${ADB[@]}" shell "input keyevent WAKEUP; wm dismiss-keyguard; svc power stayon true"
trap '"${ADB[@]}" shell settings put system font_scale 1.0' EXIT
"${ADB[@]}" shell settings put system font_scale "$3"
"${ADB[@]}" shell am instrument -w -e class com.omspark.amritbani.SweepTest -e sweep "$1" -e theme "$2" "$APP.test/androidx.test.runner.AndroidJUnitRunner" | grep -E "OK|FAIL|Error|at com.omspark" || true
mkdir -p "$4"
"${ADB[@]}" pull "/sdcard/Android/data/$APP/files/sweep/." "$4" > /dev/null
ls "$4" | wc -l
