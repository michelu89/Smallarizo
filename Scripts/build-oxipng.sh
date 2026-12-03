#!/bin/zsh
source "${0:A:h}/common.sh"
CRATE="$ROOT/Rust/oxipng-ffi"
export CARGO_TARGET_DIR="$BUILD/oxipng-target"

fetch "$OXIPNG_REPO" "$OXIPNG_TAG" "$OXIPNG_COMMIT" "$BUILD/oxipng-src"

[[ -f "$CRATE/Cargo.lock" ]] || (cd "$CRATE" && cargo generate-lockfile --quiet)
python3 "$ROOT/Scripts/check-crate-licenses.py" "$CRATE"

libs=()
for target in aarch64-apple-darwin x86_64-apple-darwin; do
  (cd "$CRATE" && cargo build --quiet --release --locked --target $target)
  libs+=("$CARGO_TARGET_DIR/$target/release/liboxipng_ffi.a")
done
lipo -create $libs -output "$BUILD/liboxipng.a"

headers="$BUILD/oxipng-headers"
rm -rf "$headers"; mkdir -p "$headers/COxiPNG"
cbindgen --config "$CRATE/cbindgen.toml" --crate oxipng-ffi --output "$headers/COxiPNG/oxipng_ffi.h" "$CRATE" 2>/dev/null
cat > "$headers/COxiPNG/module.modulemap" <<'MAP'
module COxiPNG {
    header "oxipng_ffi.h"
    export *
}
MAP
make_xcframework OxiPNG "$BUILD/liboxipng.a" "$headers"

mkdir -p "$ROOT/ThirdParty/oxipng"
cp "$BUILD/oxipng-src/LICENSE" "$ROOT/ThirdParty/oxipng/LICENSE"
echo "$OXIPNG_TAG" > "$ROOT/ThirdParty/oxipng/VERSION"
