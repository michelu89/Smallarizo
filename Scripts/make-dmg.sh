#!/bin/zsh
set -euo pipefail
app=${1:?usage: make-dmg.sh <Smallarizo.app> <version> <output folder>}
version=${2:?usage: make-dmg.sh <Smallarizo.app> <version> <output folder>}
output=${3:?usage: make-dmg.sh <Smallarizo.app> <version> <output folder>}
name="Smallarizo-$version"
staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
mkdir -p "$output"
ditto "$app" "$staging/Smallarizo.app"
ln -s /Applications "$staging/Applications"
rm -f "$output/$name.dmg"
if diskutil image create from --help >/dev/null 2>&1; then
  diskutil image create from --format UDZO --volumeName "Smallarizo $version" "$staging" "$output/$name.dmg" >/dev/null
else
  hdiutil create -volname "Smallarizo $version" -srcfolder "$staging" -fs HFS+ -format UDZO -ov "$output/$name.dmg" >/dev/null
fi
(cd "$output" && shasum -a 256 "$name.dmg" > "$name.dmg.sha256")
echo "created $output/$name.dmg"
cat "$output/$name.dmg.sha256"
