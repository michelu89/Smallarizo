#!/bin/zsh
source "${0:A:h}/common.sh"
JPEG_SRC="$BUILD/libjpeg-turbo-src"
QPDF_SRC="$BUILD/qpdf-src"
fetch "$LIBJPEG_TURBO_REPO" "$LIBJPEG_TURBO_TAG" "$LIBJPEG_TURBO_COMMIT" "$JPEG_SRC"
fetch "$QPDF_REPO" "$QPDF_TAG" "$QPDF_COMMIT" "$QPDF_SRC"

libs=()
for arch in $ARCHS; do
  jpeg="$BUILD/libjpeg-turbo-$arch"
  simd=ON; [[ $arch == x86_64 ]] && simd=OFF
  rm -rf "$jpeg"
  cmake -S "$JPEG_SRC" -B "$jpeg" -G "Unix Makefiles" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_OSX_ARCHITECTURES=$arch -DCMAKE_OSX_DEPLOYMENT_TARGET=$MACOSX_DEPLOYMENT_TARGET \
    -DCMAKE_SYSTEM_PROCESSOR=$([[ $arch == arm64 ]] && echo aarch64 || echo x86_64) \
    -DENABLE_SHARED=OFF -DENABLE_STATIC=ON -DWITH_TURBOJPEG=OFF -DWITH_TOOLS=OFF -DWITH_TESTS=OFF \
    -DWITH_SIMD=$simd -DCMAKE_INSTALL_PREFIX="$jpeg/install" -DCMAKE_INSTALL_LIBDIR=lib >"$jpeg.log" 2>&1 \
    || { tail -30 "$jpeg.log" >&2; exit 1; }
  cmake --build "$jpeg" --parallel >>"$jpeg.log" 2>&1 || { tail -30 "$jpeg.log" >&2; exit 1; }
  cmake --install "$jpeg" >>"$jpeg.log" 2>&1 || { tail -30 "$jpeg.log" >&2; exit 1; }

  qpdf="$BUILD/qpdf-$arch"
  rm -rf "$qpdf"
  PKG_CONFIG_LIBDIR="$jpeg/install/lib/pkgconfig" PKG_CONFIG_PATH="" \
  cmake -S "$QPDF_SRC" -B "$qpdf" -G "Unix Makefiles" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_OSX_ARCHITECTURES=$arch -DCMAKE_OSX_DEPLOYMENT_TARGET=$MACOSX_DEPLOYMENT_TARGET \
    -DCMAKE_PREFIX_PATH="$jpeg/install" -DCMAKE_FIND_FRAMEWORK=NEVER -DCMAKE_IGNORE_PREFIX_PATH="/opt/homebrew;/usr/local" \
    -DBUILD_SHARED_LIBS=OFF -DBUILD_STATIC_LIBS=ON -DBUILD_DOC=OFF -DINSTALL_EXAMPLES=OFF \
    -DREQUIRE_CRYPTO_NATIVE=ON -DUSE_IMPLICIT_CRYPTO=OFF -DREQUIRE_CRYPTO_OPENSSL=OFF -DREQUIRE_CRYPTO_GNUTLS=OFF \
    -DSTATIC_JPEG=ON -DLIBJPEG_H_PATH="$jpeg/install/include" -DLIBJPEG_LIB_PATH="$jpeg/install/lib/libjpeg.a" \
    -DLIBJPEG_STATIC_PATH="$jpeg/install/lib/libjpeg.a" >"$qpdf.configure.log" 2>&1 \
    || { tail -30 "$qpdf.configure.log" >&2; exit 1; }
  cmake --build "$qpdf" --target libqpdf --parallel >"$qpdf.build.log" 2>&1 \
    || { tail -30 "$qpdf.build.log" >&2; exit 1; }
  qlib=$(find "$qpdf" -name 'libqpdf.a' | head -1)
  [[ -n "$qlib" ]] || { echo "error: libqpdf.a not found in $qpdf" >&2; exit 1; }
  if grep -E "/(opt/homebrew|usr/local)/(opt|lib|include|Cellar)" "$qpdf/CMakeCache.txt" >&2; then
    echo "error: qpdf ($arch) references Homebrew/usr/local libraries (lines above)" >&2; exit 1
  fi
  for lib in "$qlib" "$jpeg/install/lib/libjpeg.a"; do
    archs=$(lipo -archs "$lib")
    [[ "$archs" == "$arch" ]] || { echo "error: $lib has '$archs', expected '$arch'" >&2; exit 1; }
  done
  libtool -static -o "$qpdf/libqpdf-combined.a" "$qlib" "$jpeg/install/lib/libjpeg.a" 2>/dev/null
  libs+=("$qpdf/libqpdf-combined.a")
done
lipo -create $libs -output "$BUILD/libqpdf.a"

headers="$BUILD/qpdf-headers"
rm -rf "$headers"; mkdir -p "$headers"
cp -R "$QPDF_SRC/include/qpdf" "$headers/qpdf"
cp "$BUILD/libjpeg-turbo-arm64/install/include/"*.h "$headers/"
make_xcframework QPDF "$BUILD/libqpdf.a" "$headers"

mkdir -p "$ROOT/ThirdParty/qpdf" "$ROOT/ThirdParty/libjpeg-turbo"
cp "$QPDF_SRC/LICENSE.txt" "$ROOT/ThirdParty/qpdf/LICENSE" 2>/dev/null || cp "$QPDF_SRC/Artistic-2.0" "$ROOT/ThirdParty/qpdf/LICENSE"
[[ -f "$QPDF_SRC/NOTICE.md" ]] && cp "$QPDF_SRC/NOTICE.md" "$ROOT/ThirdParty/qpdf/NOTICE"
echo "$QPDF_TAG" > "$ROOT/ThirdParty/qpdf/VERSION"
cp "$JPEG_SRC/LICENSE.md" "$ROOT/ThirdParty/libjpeg-turbo/LICENSE"
[[ -f "$JPEG_SRC/README.ijg" ]] && cp "$JPEG_SRC/README.ijg" "$ROOT/ThirdParty/libjpeg-turbo/LICENSE-IJG"
sed -n '2,22p' "$JPEG_SRC/simd/jsimd.h" | sed -E 's#^ \*/?##; s#^ ##' > "$ROOT/ThirdParty/libjpeg-turbo/LICENSE-ZLIB"
echo "This software is based in part on the work of the Independent JPEG Group." > "$ROOT/ThirdParty/libjpeg-turbo/ACKNOWLEDGEMENT"
echo "$LIBJPEG_TURBO_TAG" > "$ROOT/ThirdParty/libjpeg-turbo/VERSION"
