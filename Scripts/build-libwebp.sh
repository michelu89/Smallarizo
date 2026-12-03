#!/bin/zsh
source "${0:A:h}/common.sh"
SRC="$BUILD/libwebp-src"
fetch "$LIBWEBP_REPO" "$LIBWEBP_TAG" "$LIBWEBP_COMMIT" "$SRC"

libs=()
for arch in $ARCHS; do
  out="$BUILD/libwebp-$arch"
  cmake -S "$SRC" -B "$out" -G "Unix Makefiles" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_OSX_ARCHITECTURES=$arch -DCMAKE_OSX_DEPLOYMENT_TARGET=$MACOSX_DEPLOYMENT_TARGET \
    -DBUILD_SHARED_LIBS=OFF -DWEBP_BUILD_ANIM_UTILS=OFF -DWEBP_BUILD_CWEBP=OFF -DWEBP_BUILD_DWEBP=OFF \
    -DWEBP_BUILD_GIF2WEBP=OFF -DWEBP_BUILD_IMG2WEBP=OFF -DWEBP_BUILD_VWEBP=OFF -DWEBP_BUILD_WEBPINFO=OFF \
    -DWEBP_BUILD_WEBPMUX=OFF -DWEBP_BUILD_EXTRAS=OFF -DWEBP_BUILD_LIBWEBPMUX=OFF >/dev/null
  cmake --build "$out" --target webp sharpyuv --parallel >/dev/null
  libtool -static -o "$out/libwebp-combined.a" "$out/libwebp.a" "$out/libsharpyuv.a" 2>/dev/null
  libs+=("$out/libwebp-combined.a")
done
lipo -create $libs -output "$BUILD/libwebp.a"

headers="$BUILD/libwebp-headers"
rm -rf "$headers"; mkdir -p "$headers/CWebP"
cp "$SRC/src/webp/decode.h" "$SRC/src/webp/encode.h" "$SRC/src/webp/types.h" "$headers/CWebP/"
cat > "$headers/CWebP/module.modulemap" <<'MAP'
module CWebP {
    header "decode.h"
    header "encode.h"
    link "c++"
    export *
}
MAP
make_xcframework WebP "$BUILD/libwebp.a" "$headers"

mkdir -p "$ROOT/ThirdParty/libwebp"
cp "$SRC/COPYING" "$ROOT/ThirdParty/libwebp/LICENSE"
cp "$SRC/PATENTS" "$ROOT/ThirdParty/libwebp/PATENTS"
echo "$LIBWEBP_TAG" > "$ROOT/ThirdParty/libwebp/VERSION"
