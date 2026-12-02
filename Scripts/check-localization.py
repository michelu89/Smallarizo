#!/usr/bin/env python3
import glob, json, os, sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
derived = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/Library/Developer/Xcode/DerivedData")
catalog = json.load(open(os.path.join(root, "App/Resources/Localizable.xcstrings")))["strings"]
shortcuts = json.load(open(os.path.join(root, "App/Resources/AppShortcuts.xcstrings")))["strings"]
objects = "Build/Intermediates.noindex/Smallarizo.build/Debug/Smallarizo.build/Objects-normal/*"
folders = glob.glob(os.path.join(derived, "Smallarizo-*", objects)) + glob.glob(os.path.join(derived, objects))
newest = max(folders, key=os.path.getmtime) if folders else ""
files = glob.glob(os.path.join(newest, "*.stringsdata"))
sources = {os.path.splitext(os.path.basename(p))[0] for p in glob.glob(os.path.join(root, "App/**/*.swift"), recursive=True)}
missing = []
for path in files:
    if os.path.splitext(os.path.basename(path))[0] not in sources:
        continue
    data = json.load(open(path))
    for table, entries in data.get("tables", {}).items():
        known = shortcuts if table == "AppShortcuts" else catalog
        for entry in entries:
            if entry["key"] not in known:
                missing.append(f'{os.path.basename(path)}: {table}: {entry["key"]}')
print("\n".join(sorted(set(missing))) or "all texts are in the catalogs")
sys.exit(1 if missing else 0)
