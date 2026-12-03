#!/bin/zsh
source "${0:A:h}/common.sh"
for tool in cmake cargo cbindgen lipo libtool xcodebuild git python3; do
  command -v $tool >/dev/null || { echo "ERROR: missing tool: $tool" >&2; exit 1; }
done
rustup target list --installed | grep -q x86_64-apple-darwin || { echo "ERROR: run rustup target add x86_64-apple-darwin" >&2; exit 1; }

step() {
  local name=$1 framework=$2 script=$3
  if [[ "${FORCE:-0}" != 1 && -d "$VENDOR/$framework.xcframework" ]]; then
    echo "== $name: skipped (Vendor/$framework.xcframework exists)"
    return
  fi
  echo "== $name …"
  if ! "$ROOT/Scripts/$script"; then
    echo "" >&2
    echo "ERROR in step: $name ($script). See the output above for details." >&2
    exit 1
  fi
}

step "libwebp" WebP build-libwebp.sh
step "oxipng" OxiPNG build-oxipng.sh
step "qpdf + libjpeg-turbo" QPDF build-qpdf.sh
if [[ ! -f "$BUILD/rust-crates.json" ]]; then
  echo "== Rust crate licences …"
  python3 "$ROOT/Scripts/check-crate-licenses.py" "$ROOT/Rust/oxipng-ffi" \
    || { echo "ERROR in step: Rust crate licences (check-crate-licenses.py)" >&2; exit 1; }
fi
echo "== License list …"
"$ROOT/Scripts/gen-licenses.sh" || { echo "ERROR in step: license list (gen-licenses.sh)" >&2; exit 1; }
echo "done. Vendor: $(ls "$VENDOR" | tr '\n' ' ')"
