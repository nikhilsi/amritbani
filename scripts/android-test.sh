#!/bin/bash
# Runs the Android walk-through tests on the emulator scripts/android-emulator.sh started (it needs the internet).
# Usage: scripts/android-test.sh [Class[#test] ...]   for example: scripts/android-test.sh PlayingTest ReadingTest#aSwipeTurnsTheAng
# With nothing named, it runs them all. It prints each test, and for a failure what went wrong.
set -euo pipefail

export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
cd "$(dirname "$0")/../android/AmritBani"
ADB=("${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb" -s emulator-5576)
APP=com.omspark.amritbani.debug

BUILD=$(mktemp)
./gradlew -q assembleDebug assembleDebugAndroidTest > "$BUILD" 2>&1 || { grep -v "^w:" "$BUILD"; echo "The build failed. Nothing was run."; exit 1; }     # never the old app
"${ADB[@]}" install -r -g app/build/outputs/apk/debug/app-debug.apk > /dev/null
"${ADB[@]}" install -r app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk > /dev/null

# The kirtan SpeechTest listens for, when it's on this Mac (CLAUDE.md, The test kirtans): 16 kHz mono sound.
KIRTAN=../../data/raw/kirtan-youtube/iPmq5zZn4g8.wav
if [[ -f $KIRTAN ]]; then
  FILES=/sdcard/Android/data/$APP/files/test
  "${ADB[@]}" shell mkdir -p "$FILES"
  "${ADB[@]}" shell "[ -f $FILES/kirtan.pcm ]" || {
    ffmpeg -v error -y -i "$KIRTAN" -t 125 -ac 1 -ar 16000 -f s16le "${TMPDIR:-/tmp}/kirtan.pcm"
    "${ADB[@]}" push "${TMPDIR:-/tmp}/kirtan.pcm" "$FILES/kirtan.pcm" > /dev/null
  }
fi

"${ADB[@]}" shell "input keyevent WAKEUP; wm dismiss-keyguard; svc power stayon true"     # nothing shows on a locked screen
args=()
if (( $# )); then
  names=$(printf ",com.omspark.amritbani.%s" "$@")
  args=(-e class "${names:1}")
fi
out=$("${ADB[@]}" shell am instrument -w -r ${args[@]+"${args[@]}"} "$APP.test/androidx.test.runner.AndroidJUnitRunner")
printf '%s\n' "$out" | python3 -c '
import re, sys
test, failed, ran = "", 0, 0
stack = []
for line in sys.stdin.read().split("INSTRUMENTATION_STATUS_CODE: "):
    code = line.split("\n", 1)[0].strip()
    if ran_code := (code in ("0", "-2", "-3", "-4")) and test:
        ran += 1
        print({"0": "ok      ", "-2": "FAILED  "}.get(code, "skipped ") + test)
        if code == "-2":
            failed += 1
            print("        " + "\n        ".join(stack[:12]))
    m = re.search(r"INSTRUMENTATION_STATUS: test=(.*)", line); c = re.search(r"INSTRUMENTATION_STATUS: class=(.*)", line)
    if m and c: test = c.group(1).split(".")[-1] + "#" + m.group(1)
    s = re.search(r"INSTRUMENTATION_STATUS: stack=(.*?)(?=\nINSTRUMENTATION_STATUS)", line, re.S)
    stack = [l for l in s.group(1).split("\n") if "omspark" in l or not l.startswith("\tat")] if s else []
    crash = re.search(r"(shortMsg|longMsg)=(.*)", line)
    if crash and "Process crashed" in line: print("The app crashed in " + test + ": " + crash.group(2)); failed += 1
print(f"{ran} tests, {failed} failed")
sys.exit(1 if failed or not ran else 0)'
