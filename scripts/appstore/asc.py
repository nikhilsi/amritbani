"""Minimal App Store Connect API client (JWT with the team's API key). Usage: python3 -I asc.py GET /v1/apps?... [json-body]"""
import json, sys, time, urllib.request, urllib.error, os
import jwt
# The key and its two IDs stay out of the repo: ~/.secrets/apple/appstore-connect.json has key_id and issuer_id.
_folder = os.path.expanduser("~/.secrets/apple")
_ids = json.load(open(os.path.join(_folder, "appstore-connect.json")))
KID, ISS = _ids["key_id"], _ids["issuer_id"]
KEY = os.path.join(_folder, f"AuthKey_{KID}.p8")
def token():
    now = int(time.time())
    return jwt.encode({"iss": ISS, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                      open(KEY).read(), algorithm="ES256", headers={"kid": KID})
def call(method, path, body=None):
    req = urllib.request.Request("https://api.appstoreconnect.apple.com" + path, method=method,
                                 data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"null")
if __name__ == "__main__":
    status, data = call(sys.argv[1], sys.argv[2], json.loads(sys.argv[3]) if len(sys.argv) > 3 else None)
    print(status); print(json.dumps(data, indent=1)[:6000])
