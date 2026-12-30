#!/bin/bash
# Archives the Release build and uploads it to App Store Connect. Set the version and build number in the Xcode project
# first. Then scripts/appstore/submit_version.py.
# Usage: scripts/appstore/upload.sh <folder for the archive>
set -euo pipefail
cd "$(dirname "$0")/../.."
KEY=$(python3 -I -c 'import runpy; a = runpy.run_path("scripts/appstore/asc.py"); print("-authenticationKeyPath", a["KEY"], "-authenticationKeyID", a["KID"], "-authenticationKeyIssuerID", a["ISS"])')
# shellcheck disable=SC2086
xcodebuild archive -project ios/AmritBani/AmritBani.xcodeproj -scheme AmritBani -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$1/AmritBani.xcarchive" -allowProvisioningUpdates $KEY -quiet
/usr/libexec/PlistBuddy -c "Print :ApplicationProperties" "$1/AmritBani.xcarchive/Info.plist"
# shellcheck disable=SC2086
xcodebuild -exportArchive -archivePath "$1/AmritBani.xcarchive" -exportOptionsPlist scripts/appstore/ExportOptions.plist \
  -exportPath "$1/export" -allowProvisioningUpdates $KEY
