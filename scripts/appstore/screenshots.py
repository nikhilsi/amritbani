"""Replace App Store screenshots of the version in submit_version.py, through the App Store Connect API. Run that first:
a new version starts with the last one's screenshots, and the ones not named here stay.

Usage: python3 -I scripts/appstore/screenshots.py <file name> ...      for example 03-find-by-listening-dusk.png

Each name is taken from appstore/screenshots/iphone-6.3 and ipad-13. One already there under that name is replaced, and
the set is put in the order of the names.
"""
import hashlib, os, sys, time, urllib.request
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc
from submit_version import APP, REPO, VERSION, ok, to

FOLDERS = {"APP_IPHONE_61": "iphone-6.3", "APP_IPAD_PRO_3GEN_129": "ipad-13"}


def shots(set_id):
    """The set's screenshots, as (file name, ID, state)."""
    data = ok(asc.call("GET", f"/v1/appScreenshotSets/{set_id}/appScreenshots?limit=20"), "screenshots")["data"]
    return [(s["attributes"]["fileName"], s["id"], (s["attributes"].get("assetDeliveryState") or {}).get("state")) for s in data]


def add(set_id, path):
    with open(path, "rb") as f:
        content = f.read()
    shot = ok(asc.call("POST", "/v1/appScreenshots", {"data": {
        "type": "appScreenshots", "attributes": {"fileName": os.path.basename(path), "fileSize": len(content)},
        "relationships": {"appScreenshotSet": to("appScreenshotSets", set_id)}}}), "reserve")["data"]
    for part in shot["attributes"]["uploadOperations"]:
        request = urllib.request.Request(part["url"], method=part["method"], data=content[part["offset"]:part["offset"] + part["length"]],
                                         headers={h["name"]: h["value"] for h in part["requestHeaders"]})
        urllib.request.urlopen(request, timeout=120).read()
    ok(asc.call("PATCH", f"/v1/appScreenshots/{shot['id']}", {"data": {"type": "appScreenshots", "id": shot["id"], "attributes": {
        "uploaded": True, "sourceFileChecksum": hashlib.md5(content).hexdigest()}}}), "uploaded")


def main(names):
    paths = [os.path.join(REPO, "appstore/screenshots", folder, name) for folder in FOLDERS.values() for name in names]
    missing = [p for p in paths if not os.path.exists(p)]
    if missing or not names:
        sys.exit(f"Missing: {missing}" if missing else __doc__)
    versions = ok(asc.call("GET", f"/v1/apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=10"), "versions")["data"]
    version = next(v for v in versions if v["attributes"]["versionString"] == VERSION)
    locs = ok(asc.call("GET", f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations"), "languages")["data"]
    loc = next(l for l in locs if l["attributes"]["locale"] == "en-US")
    for s in ok(asc.call("GET", f"/v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets"), "sets")["data"]:
        folder = FOLDERS.get(s["attributes"]["screenshotDisplayType"])
        if folder is None:
            continue
        for name, old, _ in shots(s["id"]):
            if name in names:
                ok(asc.call("DELETE", f"/v1/appScreenshots/{old}"), "remove " + name)
        for name in names:
            add(s["id"], os.path.join(REPO, "appstore/screenshots", folder, name))
        for _ in range(60):
            now = shots(s["id"])
            if all(state == "COMPLETE" for _, _, state in now):
                break
            time.sleep(3)
        now.sort()
        ok(asc.call("PATCH", f"/v1/appScreenshotSets/{s['id']}/relationships/appScreenshots",
                    {"data": [{"type": "appScreenshots", "id": i} for _, i, _ in now]}), "order")
        print(folder, *(f"{name} {state}" for name, _, state in now), sep="\n  ")


if __name__ == "__main__":
    main(sys.argv[1:])
