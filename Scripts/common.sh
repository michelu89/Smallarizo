#!/bin/zsh
set -euo pipefail
ROOT="${0:A:h:h}"
source "$ROOT/Scripts/versions.env"
export MACOSX_DEPLOYMENT_TARGET
BUILD="$ROOT/build/vendor"
VENDOR="$ROOT/Vendor"
ARCHS=(arm64 x86_64)
mkdir -p "$BUILD" "$VENDOR" "$ROOT/ThirdParty"

fetch() {
  local repo=$1 tag=$2 commit=$3 dir=$4
  if [[ ! -d "$dir/.git" ]]; then
    git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$tag" "$repo" "$dir" 2>&1 \
      | grep -v "is not a commit" >&2 || true
    [[ -d "$dir/.git" ]] || { echo "error: could not clone $repo $tag" >&2; exit 1; }
  fi
  local head=$(git -C "$dir" rev-parse 'HEAD^{commit}')
  if [[ "$head" != "$commit" ]]; then
    echo "error: $repo $tag is at $head, expected $commit" >&2
    exit 1
  fi
}

make_xcframework() {
  local name=$1 lib=$2 headers=$3
  rm -rf "$VENDOR/$name.xcframework"
  xcodebuild -create-xcframework -library "$lib" -headers "$headers" -output "$VENDOR/$name.xcframework" >/dev/null
  echo "created $VENDOR/$name.xcframework ($(lipo -archs "$lib"))"
}
