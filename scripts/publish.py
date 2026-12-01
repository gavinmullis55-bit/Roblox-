"""Publish a built place with Open Cloud. Secrets come only from Actions secrets."""
import json
import os
from pathlib import Path
import re
import sys
import time
import urllib.error
import urllib.request
import uuid

BASE = "https://apis.roblox.com"
def request_json(method, url, key, body=None, content_type=None):
    headers = {"x-api-key": key}
    if content_type:
        headers["Content-Type"] = content_type
    request = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        # Report status only: never echo auth headers or arbitrary response text.
        raise RuntimeError(f"Roblox returned HTTP {error.code}; inspect key scope and target Place ID.") from None

def multipart(place_id, place_bytes, boundary):
    fields = [
        f'--{boundary}\r\nContent-Disposition: form-data; name="request"\r\nContent-Type: application/json\r\n\r\n',
        json.dumps({"assetId": int(place_id), "assetType": "Place", "published": True}),
        f'\r\n--{boundary}\r\nContent-Disposition: form-data; name="fileContent"; filename="StormHatchers.rbxlx"\r\nContent-Type: application/xml\r\n\r\n',
    ]
    return "".join(fields).encode() + place_bytes + f"\r\n--{boundary}--\r\n".encode()

def publish():
    key = os.environ.get("ROBLOX_API_KEY", "").strip()
    place_id = os.environ.get("ROBLOX_PLACE_ID", "").strip()
    if not key or not re.fullmatch(r"[1-9][0-9]*", place_id):
        raise RuntimeError("Set ROBLOX_API_KEY as an Actions secret and ROBLOX_PLACE_ID as an Actions variable.")
    boundary = "StormHatchers" + uuid.uuid4().hex
    body = multipart(place_id, Path("dist/StormHatchers.rbxlx").read_bytes(), boundary)
    operation = request_json("PATCH", f"{BASE}/assets/v1/assets/{place_id}", key, body, f"multipart/form-data; boundary={boundary}")
    path = operation.get("path", "")
    if not re.fullmatch(r"operations/[A-Za-z0-9_-]+", path):
        raise RuntimeError("Upload response did not contain a valid operation path. Check Creator Hub before retrying.")
    print("Roblox accepted the upload; waiting for the publish operation.")
    for _ in range(90):
        result = request_json("GET", f"{BASE}/assets/v1/{path}", key)
        if result.get("done"):
            if result.get("error"):
                code = result["error"].get("code", "unknown")
                raise RuntimeError(f"Roblox publish operation failed with code {code}.")
            response = result.get("response", {})
            if response.get("isPublished") is not True:
                raise RuntimeError("Roblox operation completed without confirming publication.")
            receipt = {"placeId": place_id, "operation": path, "response": response}
            Path("dist/publish-receipt.json").write_text(json.dumps(receipt, indent=2))
            print(f"Published. Roblox place: https://www.roblox.com/games/{place_id}")
            return
        time.sleep(2)
    raise RuntimeError(f"Publish still pending ({path}); check Creator Hub before uploading again.")

if __name__ == "__main__":
    try:
        publish()
    except (RuntimeError, OSError, ValueError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
