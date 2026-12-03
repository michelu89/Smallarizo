#!/bin/zsh
source "${0:A:h}/common.sh"
python3 - "$ROOT" <<'PY'
import json, pathlib, re, sys
root = pathlib.Path(sys.argv[1])
spdx = {"libwebp": "BSD-3-Clause", "oxipng": "MIT", "qpdf": "Apache-2.0", "libjpeg-turbo": "IJG AND BSD-3-Clause AND Zlib"}
order = {"acknowledgement": 0, "license": 1, "bundled": 2, "notice": 3, "patents": 4}

def normalized(text):
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    lines = [line.rstrip() for line in text.split("\n")]
    text = "\n".join(lines).strip("\n")
    return re.sub(r"\n{3,}", "\n\n", text)

def section(file, text):
    name = file.rsplit("/", 1)[-1].upper()
    if "/" in file:
        return {"kind": "bundled", "detail": file.split("/")[0], "text": normalized(text)}
    if name == "ACKNOWLEDGEMENT":
        return {"kind": "acknowledgement", "detail": None, "text": normalized(text)}
    if name.startswith("NOTICE"):
        return {"kind": "notice", "detail": None, "text": normalized(text)}
    if name.startswith("PATENTS"):
        return {"kind": "patents", "detail": None, "text": normalized(text)}
    suffix = re.sub(r"^(LICEN[CS]E|COPYING)[-_.]?", "", name)
    suffix = re.sub(r"\.(MD|TXT)$", "", suffix)
    detail = {"APACHE": "Apache-2.0", "MIT": "MIT", "ZLIB": "Zlib", "IJG": "IJG", "BSD": "BSD"}.get(suffix)
    return {"kind": "license", "detail": detail, "text": normalized(text)}

def copyrights(sections):
    found = []
    for s in sections:
        if s["kind"] == "acknowledgement":
            continue
        for line in s["text"].split("\n"):
            stripped = re.sub(r"<br\s*/?>", "", line).strip()
            starts = re.match(r"^(copyright\s*(\(c\)|©)?\s*[\[\d]|\(c\)\s*\d|©\s*\d)", stripped, re.I)
            owned = re.search(r"\bis copyright\s*(\(c\)|©)", stripped, re.I)
            template = "yyyy" in stripped.lower() or "[name" in stripped.lower()
            if (starts or owned) and not template and len(stripped) < 200 and stripped not in found:
                found.append(stripped)
    return found

def entry(name, version, licence, files, authors=()):
    sections = sorted((section(f["file"], f["text"]) for f in files), key=lambda s: order[s["kind"]])
    holders = copyrights(sections) or [f"Copyright: {', '.join(authors)}"] if authors else copyrights(sections)
    return {"name": name, "version": version, "license": licence, "copyright": holders, "sections": sections}

entries = []
for folder in sorted((root / "ThirdParty").iterdir()):
    if not folder.is_dir():
        continue
    files = [{"file": f.name, "text": f.read_text(errors="replace")} for f in sorted(folder.iterdir())
             if f.is_file() and f.name != "VERSION" and not f.name.startswith(".")]
    version = (folder / "VERSION").read_text().strip() if (folder / "VERSION").exists() else "?"
    entries.append(entry(folder.name, version, spdx.get(folder.name, "?"), files))
crates = root / "build" / "vendor" / "rust-crates.json"
if not crates.exists():
    sys.exit(f"error: {crates} is missing; run Scripts/check-crate-licenses.py Rust/oxipng-ffi first")
for c in json.loads(crates.read_text()):
    entries.append(entry(f'{c["name"]} (Rust)', c["version"], c["license"], c["files"], c.get("authors", [])))
out = root / "App" / "Resources" / "ThirdPartyLicenses.json"
out.write_text(json.dumps(entries, ensure_ascii=False, indent=1))
print(f"{len(entries)} components → {out}")
PY
