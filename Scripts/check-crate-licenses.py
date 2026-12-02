#!/usr/bin/env python3
import json, os, pathlib, re, subprocess, sys

PERMISSIVE = {"MIT", "MIT-0", "Apache-2.0", "Apache-2.0 WITH LLVM-exception", "BSD-2-Clause", "BSD-3-Clause",
              "Zlib", "ISC", "Unicode-3.0", "Unicode-DFS-2016", "Unlicense", "CC0-1.0", "BSL-1.0", "0BSD"}

crate_dir = pathlib.Path(sys.argv[1])
root = crate_dir.parent.parent
meta = json.loads(subprocess.check_output(["cargo", "metadata", "--format-version", "1", "--locked"], cwd=crate_dir))
resolved = {n["id"] for n in meta["resolve"]["nodes"]}

def allowed(expr):
    if not expr:
        return False
    for alternative in re.split(r"\s+OR\s+|/", expr.replace("(", "").replace(")", "")):
        parts = [p.strip() for p in re.split(r"\s+AND\s+", alternative)]
        if all(p in PERMISSIVE for p in parts):
            return True
    return False

crates, bad = [], []
for package in meta["packages"]:
    if package["id"] not in resolved or package["name"] == "oxipng-ffi":
        continue
    licence = package.get("license")
    if not allowed(licence):
        bad.append(f'{package["name"]} {package["version"]}: {licence}')
    folder = pathlib.Path(package["manifest_path"]).parent
    files = []
    for f in sorted(folder.iterdir()):
        if re.match(r"(LICEN[CS]E|COPYING|NOTICE)", f.name, re.I) and f.is_file():
            files.append({"file": f.name, "text": f.read_text(errors="replace")})
    for sub in sorted(p for p in folder.iterdir() if p.is_dir()):
        for f in sorted(sub.iterdir()):
            if re.match(r"(LICEN[CS]E|COPYING)", f.name, re.I) and f.is_file():
                files.append({"file": f"{sub.name}/{f.name}", "text": f.read_text(errors="replace")})
    crates.append({"name": package["name"], "version": package["version"], "license": licence or "?", "authors": package.get("authors") or [], "files": files})

if bad:
    print("error: non-permissive crates found:\n  " + "\n  ".join(bad), file=sys.stderr)
    sys.exit(1)
out = root / "build" / "vendor" / "rust-crates.json"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(json.dumps(sorted(crates, key=lambda c: c["name"]), indent=1))
print(f"{len(crates)} crates, all permissive")
