# App Store scripts

1. Set MARKETING_VERSION and CURRENT_PROJECT_VERSION in the Xcode project, and write appstore/metadata/whats_new_<version>.txt.
2. `scripts/appstore/upload.sh <folder>` archives the Release build and uploads it.
3. Set VERSION and BUILD in submit_version.py. `python3 -I scripts/appstore/submit_version.py` prepares the version once Apple has processed the build. Look at it in App Store Connect, then run it again with `--submit`.

The API key and its IDs are in ~/.secrets/apple, not here.
