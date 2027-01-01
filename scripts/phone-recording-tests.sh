#!/bin/bash
# Recording a shabad on a real iPhone (#804): plays a kirtan from the Mac's speakers and runs PhoneTests on the phone
# lying beside it, then copies the recordings back to compare with the kirtan that was played.
#
# The phone: unlocked, Auto-Lock off or long, Developer Mode on, Do Not Disturb on. Ask Nikhil before a run.
# The Mac's volume is set for the run and put back after. The kirtan stops when the script does.
#
# Usage: scripts/phone-recording-tests.sh <phone UDID> <output folder> [test name ...]
set -u
PHONE=$1; OUT=$2; shift 2
ROOT=$(cd "$(dirname "$0")/.." && pwd)
KIRTAN="$ROOT/data/raw/kirtan-youtube/iPmq5zZn4g8.wav"          # Thir Ghar Baiso, Ang 201
VOLUME=${VOLUME:-45}
mkdir -p "$OUT"
[ -f "$KIRTAN" ] || { echo "No $KIRTAN (scripts/trials/2026-12-01-kirtan/youtube.py)"; exit 1; }

ONLY=()
for t in "${@:-}"; do [ -n "$t" ] && ONLY+=("-only-testing:AmritBaniUITests/PhoneTests/$t"); done
[ ${#ONLY[@]} -eq 0 ] && ONLY=("-only-testing:AmritBaniUITests/PhoneTests")

cd "$ROOT/ios/AmritBani"
xcodebuild build-for-testing -project AmritBani.xcodeproj -scheme AmritBani -destination "id=$PHONE" -derivedDataPath "$OUT/dd" \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration SWIFT_OPTIMIZATION_LEVEL=-O > "$OUT/build.log" 2>&1 \
  || { grep -E "error:" "$OUT/build.log" | sort -u | head; exit 1; }

WAS=$(osascript -e 'output volume of (get volume settings)')
osascript -e "set volume output volume $VOLUME"
( while :; do afplay "$KIRTAN"; done ) &
PLAYER=$!
stop() { kill $PLAYER 2>/dev/null; pkill -P $PLAYER 2>/dev/null; pkill -f "afplay $KIRTAN" 2>/dev/null; osascript -e "set volume output volume $WAS"; }
trap stop EXIT INT TERM

rm -rf "$OUT/phone.xcresult"
xcodebuild test-without-building -project AmritBani.xcodeproj -scheme AmritBani -destination "id=$PHONE" -derivedDataPath "$OUT/dd" \
  -resultBundlePath "$OUT/phone.xcresult" -parallel-testing-enabled NO SWIFT_OPTIMIZATION_LEVEL=-O "${ONLY[@]}" > "$OUT/test.log" 2>&1
grep -E "error:|Test Case.*(passed|failed|skipped)" "$OUT/test.log" | sort -u | cut -c1-300
stop; trap - EXIT INT TERM

xcrun devicectl device copy from --device "$PHONE" --domain-type appDataContainer --domain-identifier com.nikhilsi.AmritBani.debug \
  --source "Library/Application Support/Voices" --destination "$OUT/Voices" > "$OUT/copy.log" 2>&1 && ls -la "$OUT/Voices"
