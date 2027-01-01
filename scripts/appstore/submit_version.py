"""Prepare (and with --submit, submit) an AmritBani version for App Store review, through the App Store Connect API.
From GitaVani's script of the same name. Set VERSION and BUILD first. Run with python3 -I. The key lives in
~/.secrets/apple (asc.py). Each step can be run again:

  1. The version (created if missing), released automatically after approval.
  2. What's New and the description, from appstore/metadata. The other texts and the screenshots carry over.
  3. The build attached.
  4. The review notes from appstore/metadata/review_notes.txt; the contact carries over.
  5. --submit: sent for review.
"""
import json, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
APP = "6840794868"
VERSION = "1.2"     # the version to create or update
BUILD = "8"         # the uploaded build to attach


def ok(answer, what):
    status, data = answer
    if status >= 300:
        sys.exit(f"FAILED {what} {status} {json.dumps(data)[:1500]}")
    return data


def text(name):
    with open(os.path.join(REPO, "appstore/metadata", name), encoding="utf-8") as f:
        return f.read().strip()


def patch(kind, id, attributes, what):
    ok(asc.call("PATCH", f"/v1/{kind}/{id}", {"data": {"type": kind, "id": id, "attributes": attributes}}), what)


def to(kind, id):
    return {"data": {"type": kind, "id": id}}


def main(submit):
    versions = ok(asc.call("GET", f"/v1/apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=10"), "versions")["data"]
    version = next((v for v in versions if v["attributes"]["versionString"] == VERSION), None)
    if version is None:
        version = ok(asc.call("POST", "/v1/appStoreVersions", {"data": {
            "type": "appStoreVersions", "attributes": {"platform": "IOS", "versionString": VERSION, "releaseType": "AFTER_APPROVAL"},
            "relationships": {"app": to("apps", APP)}}}), "create version")["data"]
    vid = version["id"]
    patch("appStoreVersions", vid, {"releaseType": "AFTER_APPROVAL"}, "release type")
    print("version", VERSION, vid)

    locs = ok(asc.call("GET", f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations"), "localizations")["data"]
    print("languages", [l["attributes"]["locale"] for l in locs])
    loc = next(l for l in locs if l["attributes"]["locale"] == "en-US")
    patch("appStoreVersionLocalizations", loc["id"],
          {"whatsNew": text(f"whats_new_{VERSION}.txt"), "description": text("description.txt")}, "texts")
    for s in ok(asc.call("GET", f"/v1/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets?include=appScreenshots"), "screenshots")["data"]:
        print("screenshots", s["attributes"]["screenshotDisplayType"], len(s["relationships"]["appScreenshots"]["data"]))

    builds = ok(asc.call("GET", f"/v1/builds?filter[app]={APP}&filter[version]={BUILD}&filter[preReleaseVersion.version]={VERSION}"), "build")["data"]
    if not builds or builds[0]["attributes"]["processingState"] != "VALID":
        sys.exit("The build isn't ready yet.")
    ok(asc.call("PATCH", f"/v1/appStoreVersions/{vid}/relationships/build", to("builds", builds[0]["id"])), "attach build")
    print("build", BUILD, "attached")

    detail = ok(asc.call("GET", f"/v1/appStoreVersions/{vid}/appStoreReviewDetail"), "review detail").get("data")
    if detail:
        patch("appStoreReviewDetails", detail["id"], {"notes": text("review_notes.txt")}, "review notes")
    else:
        old = next(v for v in versions if v["id"] != vid)
        a = ok(asc.call("GET", f"/v1/appStoreVersions/{old['id']}/appStoreReviewDetail"), "last review detail")["data"]["attributes"]
        keep = ("contactFirstName", "contactLastName", "contactPhone", "contactEmail", "demoAccountRequired")
        ok(asc.call("POST", "/v1/appStoreReviewDetails", {"data": {
            "type": "appStoreReviewDetails", "attributes": {**{k: a[k] for k in keep if k in a}, "notes": text("review_notes.txt")},
            "relationships": {"appStoreVersion": to("appStoreVersions", vid)}}}), "create review detail")
    print("review notes set")

    if not submit:
        return print("prepared, not submitted")
    sub = ok(asc.call("POST", "/v1/reviewSubmissions", {"data": {
        "type": "reviewSubmissions", "attributes": {"platform": "IOS"}, "relationships": {"app": to("apps", APP)}}}), "submission")["data"]["id"]
    ok(asc.call("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
        "reviewSubmission": to("reviewSubmissions", sub), "appStoreVersion": to("appStoreVersions", vid)}}}), "submission item")
    patch("reviewSubmissions", sub, {"submitted": True}, "submit")
    print("SUBMITTED for review", time.strftime("%b %d, %H:%M"))


if __name__ == "__main__":
    main("--submit" in sys.argv)
