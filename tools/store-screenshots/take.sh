#!/bin/zsh
# App Store screenshots (Dec 5, 2026, #710). Runs on a Simulator with a debug build of AmritBani installed,
# the kirtan model copied into its Application Support/Models, the microphone granted
# (xcrun simctl privacy <udid> grant microphone com.nikhilsi.AmritBani.debug), onboarding marked seen and the
# status bar set to 9:41. For iPad, build with INFOPLIST_KEY_CFBundleDisplayName=AmritBani so the top bar
# does not say "(test)". Find by listening hears data/raw/kirtan-youtube/iPmq5zZn4g8.wav (kirtan trial part 6).
# usage: tools/store-screenshots/take.sh <udid> <outdir>
U=$1; O=$2; B=com.nikhilsi.AmritBani.debug; mkdir -p $O
W=$(cd "$(dirname "$0")/../.." && pwd)/data/raw/kirtan-youtube/iPmq5zZn4g8.wav
shot() { # name theme wait args...
  local name=$1 theme=$2 wait=$3; shift 3
  xcrun simctl terminate $U $B 2>/dev/null
  xcrun simctl spawn $U defaults write $B selectedTheme $theme
  xcrun simctl launch $U $B "$@" >/dev/null
  sleep $wait
  xcrun simctl io $U screenshot $O/$name.png >/dev/null 2>&1
  xcrun simctl terminate $U $B 2>/dev/null
}
shot 01-reading-parchment parchment 9 -ABOpen bani:2 -ABPlay 125
shot 02-home-sattva sattva 7
shot 03-find-by-listening-dusk dusk 40 -ABListen -ABListenFile $W
# A recorded kirtan playing (#804): brought in and timed first, then opened. 900001 is the first recording's number, so
# start with none: delete Voices from the app's Application Support.
xcrun simctl launch $U $B -ABAddRecording $W 8655 "Kirtan, Dec 31, 7:10 PM" >/dev/null; sleep 60
shot 03b-recording-parchment parchment 9 -followAlong YES -ABOpen recording:900001 -ABPlay 20
shot 04-family-voice-lotus lotus 6 -ABOpen bani:2 -ABAddVoice
shot 05-learn-parchment parchment 25 -ABOpen bani:2 -ABLearn
shot 06-ang-dusk dusk 10 -ABOpen page:G:618 -ABPlay 40
shot 07-search-sattva sattva 7 -ABQuery ssnh
shot 08-options-lotus lotus 7 -ABOpen bani:2 -ABOptions
shot 09-home-punjabi-parchment parchment 7 -AppleLanguages "(pa)"
xcrun simctl spawn $U defaults write $B selectedTheme parchment
