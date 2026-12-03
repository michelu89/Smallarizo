#!/bin/zsh
set -euo pipefail
app=${1:?usage: check-launch.sh <Smallarizo.app> [seconds]}
seconds=${2:-15}
binary="$app/Contents/MacOS/Smallarizo"
system=$(sw_vers -productVersion)
minimum=$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$app/Contents/Info.plist")
echo "macOS $system, Smallarizo requires macOS $minimum"
codesign --verify --deep --strict "$app"
find "$app" -type f | while read -r file; do
  file -b "$file" | grep -q Mach-O || continue
  for minos in $(otool -l "$file" | awk '/LC_BUILD_VERSION/ {found = 1} found && /minos/ {print $2; found = 0}'); do
    if [[ "$(printf '%s\n%s\n' "$minos" "$system" | sort -V | head -n 1)" != "$minos" ]]; then
      echo "error: ${file#$app/} requires macOS $minos"
      exit 1
    fi
  done
  echo "${file#$app/}: minimum macOS $(otool -l "$file" | awk '/minos/ {print $2}' | sort -u | tr '\n' ' ')"
done
log=$(mktemp)
"$binary" >"$log" 2>&1 &
pid=$!
sleep "$seconds"
if ! kill -0 "$pid" 2>/dev/null; then
  echo "error: Smallarizo quit during launch"
  cat "$log"
  exit 1
fi
kill "$pid"
wait "$pid" 2>/dev/null || true
echo "Smallarizo launched, loaded all libraries and kept running for $seconds seconds"
