#!/bin/bash
# Recording a shabad on a real Android phone (#804): plays a kirtan from the Mac's speakers, runs PhoneRecordingTest on the
# phone lying beside it, and copies the recordings back to compare with the kirtan that was played.
#
# The phone: unlocked, with Stay awake on, plugged in, USB debugging on. Ask Nikhil before a run. It installs only the test
# copy (com.omspark.amritbani.debug), and changes no setting. The Mac's volume is put back after.
#
# Usage: scripts/android-phone-recording-tests.sh <serial> <output folder> [test name ...]
set -euo pipefail
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
SERIAL=$1; OUT=$2; shift 2
ROOT=$(cd "$(dirname "$0")/.." && pwd)
KIRTAN="$ROOT/data/raw/kirtan-youtube/iPmq5zZn4g8.wav"          # Thir Ghar Baiso, Ang 201
ADB=("${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb" -s "$SERIAL")
APP=com.omspark.amritbani.debug
CLASS=com.omspark.amritbani.PhoneRecordingTest
mkdir -p "$OUT"
[[ -f $KIRTAN ]] || { echo "No $KIRTAN (scripts/trials/2026-12-01-kirtan/youtube.py)"; exit 1; }

cd "$ROOT/android/AmritBani"
./gradlew -q assembleDebug assembleDebugAndroidTest > "$OUT/build.log" 2>&1 || { grep "^e:" "$OUT/build.log"; exit 1; }     # never the old app
"${ADB[@]}" install -r -g app/build/outputs/apk/debug/app-debug.apk > /dev/null
"${ADB[@]}" install -r app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk > /dev/null

names=$CLASS
if (( $# )); then names=$(printf ",$CLASS#%s" "$@"); names=${names:1}; fi

WAS=$(osascript -e 'output volume of (get volume settings)')
osascript -e "set volume output volume ${VOLUME:-45}"
( trap 'kill $A 2>/dev/null; exit' TERM; while :; do afplay "$KIRTAN" & A=$!; wait $A; done ) &
PLAYER=$!
trap 'kill $PLAYER 2>/dev/null; osascript -e "set volume output volume $WAS"' EXIT
trap 'exit 1' INT TERM

"${ADB[@]}" logcat -c
"${ADB[@]}" shell am instrument -w -r -e phone yes -e class "$names" "$APP.test/androidx.test.runner.AndroidJUnitRunner" > "$OUT/test.log" &
wait $! || true
python3 -I - "$OUT/test.log" <<'PY'
import re, sys
name = ""
for block in open(sys.argv[1]).read().split("INSTRUMENTATION_STATUS_CODE: "):
    code = block.split("\n", 1)[0].strip()
    if name and code in ("0", "-2", "-3", "-4"):
        print({"0": "passed ", "-2": "FAILED ", "-3": "skipped", "-4": "skipped"}[code], name)
        if code == "-2": print("   ", "\n    ".join(stack[:6]))
    found = re.search(r"INSTRUMENTATION_STATUS: test=(\w+)", block)
    if found: name = found.group(1)
    stack = re.search(r"INSTRUMENTATION_STATUS: stack=(.*?)\nINSTRUMENTATION_STATUS", block, re.S)
    stack = stack.group(1).splitlines() if stack else []
PY
"${ADB[@]}" logcat -d -s System.out:I | grep "PHONE" || true
rm -rf "$OUT/Voices"
"${ADB[@]}" exec-out run-as "$APP" tar cf - files/Voices | tar xf - -C "$OUT" --strip-components 1
ls -la "$OUT/Voices"
