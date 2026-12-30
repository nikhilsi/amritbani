#!/bin/bash
# Archives the Release build and uploads it to App Store Connect. Set the version and build number in the Xcode project
# first. Then scripts/appstore/submit_version.py.
# Usage: scripts/appstore/upload.sh <folder for the archive>
set -euo pipefail
cd "$(dirname "$0")/../.."
KEY=$(python3 -I -c 'import json, os; f = os.path.expanduser("~/.secrets/apple/"); a = json.load(open(f + "appstore-connect.json"))
print("-authenticationKeyPath", f + "AuthKey_" + a["key_id"] + ".p8", "-authenticationKeyID", a["key_id"], "-authenticationKeyIssuerID", a["issuer_id"])')
# shellcheck disable=SC2086
xcodebuild archive -project ios/AmritBani/AmritBani.xcodeproj -scheme AmritBani -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$1/AmritBani.xcarchive" -allowProvisioningUpdates $KEY -quiet
/usr/libexec/PlistBuddy -c "Print :ApplicationProperties" "$1/AmritBani.xcarchive/Info.plist"
# The Mac's own rsync first: with Homebrew's on the path, Xcode's packaging mixes the two and stops with "Copy failed".
# shellcheck disable=SC2086
PATH="/usr/bin:$PATH" xcodebuild -exportArchive -archivePath "$1/AmritBani.xcarchive" -exportOptionsPlist scripts/appstore/ExportOptions.plist \
  -exportPath "$1/export" -allowProvisioningUpdates $KEY
