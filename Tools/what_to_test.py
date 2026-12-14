#!/usr/bin/env python3
"""Waits until the Mac build of <build number> are processed, then writes the What to Test text.
Apple makes an EMPTY en-US note for each new build by itself, so the text is written with PATCH
on that note (a POST is refused with 409). Usage: what_to_test.py <build> <text file> [MAC_OS|IOS]"""
import json, subprocess, sys, time, os
def _local_env():   # 0.21: Tools/local.env (ignored by git) may name ASC_PY, like Tools/release.sh
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "local.env")
    if os.path.exists(p):
        for line in open(p):
            k, _, v = line.strip().partition("=")
            if k and v and not k.startswith("#"): os.environ.setdefault(k.replace("export ", "").strip(), v.strip().strip('"'))
_local_env()
ASC = os.environ.get("ASC_PY") or sys.exit("set ASC_PY to the asc.py helper (or put ASC_PY=... in Tools/local.env)")
APP = "6841056475"
def asc(*a):
    out = subprocess.run(["python3", ASC, *a], capture_output=True, text=True).stdout
    i = out.find("{"); return (out.splitlines()[0] if out else "", json.loads(out[i:]) if i >= 0 else {})
build, text = sys.argv[1], open(sys.argv[2]).read().strip()
PLATFORM = sys.argv[3] if len(sys.argv) > 3 else "MAC_OS"   # MAC_OS or IOS (0.10: the iPhone/iPad app shares the build number)
done = set()
for _ in range(80):
    _, d = asc("GET", f"/v1/builds?filter[app]={APP}&filter[version]={build}&filter[preReleaseVersion.platform]={PLATFORM}&fields[builds]=processingState")
    for b in d.get("data", []):
        if b["attributes"]["processingState"] != "VALID" or b["id"] in done: continue
        _, locs = asc("GET", f"/v1/builds/{b['id']}/betaBuildLocalizations")
        en = [l for l in locs.get("data", []) if l["attributes"]["locale"] == "en-US"]
        if en:
            code, _ = asc("PATCH", f"/v1/betaBuildLocalizations/{en[0]['id']}", json.dumps({"data": {"type": "betaBuildLocalizations", "id": en[0]["id"], "attributes": {"whatsNew": text}}}))
        else:
            code, _ = asc("POST", "/v1/betaBuildLocalizations", json.dumps({"data": {"type": "betaBuildLocalizations", "attributes": {"locale": "en-US", "whatsNew": text}, "relationships": {"build": {"data": {"type": "builds", "id": b["id"]}}}}}))
        _, check = asc("GET", f"/v1/builds/{b['id']}/betaBuildLocalizations")
        ok = any((l["attributes"]["whatsNew"] or "").strip() == text for l in check.get("data", []))
        print(b["id"], code, "TEXT SET" if ok else "TEXT MISSING", flush=True)
        if ok: done.add(b["id"])
    if len(done) >= 1: print("DONE"); sys.exit(0)
    time.sleep(30)
print("TIMEOUT", done); sys.exit(1)
