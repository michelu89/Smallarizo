#!/usr/bin/env python3
import json
import pathlib
import sys
import urllib.request

root = pathlib.Path(__file__).resolve().parent.parent
versions = {}
for line in (root / "Scripts/versions.env").read_text().splitlines():
    if "=" in line and not line.startswith("#"):
        key, value = line.split("=", 1)
        versions[key.strip()] = value.strip()

libraries = sorted(key[: -len("_COMMIT")] for key in versions if key.endswith("_COMMIT"))
found = []
for library in libraries:
    commit = versions[f"{library}_COMMIT"]
    request = urllib.request.Request(
        "https://api.osv.dev/v1/query",
        data=json.dumps({"commit": commit}).encode(),
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        vulns = json.load(response).get("vulns", [])
    tag = versions.get(f"{library}_TAG", "?")
    print(f"{library.lower()} {tag} ({commit[:12]}): {len(vulns)} known vulnerabilities")
    for vuln in vulns:
        aliases = ", ".join(vuln.get("aliases", []))
        print(f"  {vuln['id']} {aliases} {vuln.get('summary', '')}".rstrip())
        found.append(vuln["id"])

sys.exit(1 if found else 0)
