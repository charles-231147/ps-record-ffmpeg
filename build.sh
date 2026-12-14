#!/usr/bin/env bash
# Builds the small ffmpeg that PS Record (legacy) ships: ffmpeg + libx264, static, with only what
# the plugin uses (read JPEGs, scale/pad/fade, H.264 in MP4). Sources are the official releases,
# pinned below, so the build can be repeated exactly.
#
#   ./build.sh win64        on Linux with mingw-w64 and nasm  -> out/win64/ffmpeg.exe
#   ./build.sh mac-arm64    on macOS                           -> out/mac-arm64/ffmpeg
#   ./build.sh mac-x86_64   on macOS (Apple Silicon or Intel)  -> out/mac-x86_64/ffmpeg
set -euo pipefail

FFMPEG_VERSION="9.1"
FFMPEG_URL="https://ffmpeg.org/releases/ffmpeg-${FFMPEG_VERSION}.tar.xz"
X264_COMMIT="b35605ace3ddf7c1a5d67a2eb553f034aef41d55" # x264 "stable" branch
X264_URL="https://code.videolan.org/videolan/x264/-/archive/${X264_COMMIT}/x264-${X264_COMMIT}.tar.bz2"
MAC_X86_64_MIN="10.13"
MAC_ARM64_MIN="11.0"

TARGET="${1:?usage: build.sh win64|mac-arm64|mac-x86_64}"
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$HERE/work/$TARGET"
SOURCES="$HERE/sources"
PREFIX="$WORK/prefix"
OUT="$HERE/out/$TARGET"
JOBS="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"

mkdir -p "$WORK" "$SOURCES" "$PREFIX" "$OUT"

fetch() { # url file
  [ -f "$SOURCES/$2" ] || curl -fL --retry 3 -o "$SOURCES/$2" "$1"
}
fetch "$FFMPEG_URL" "ffmpeg-${FFMPEG_VERSION}.tar.xz"
fetch "$X264_URL" "x264-${X264_COMMIT}.tar.bz2"

rm -rf "$WORK/ffmpeg" "$WORK/x264"
mkdir -p "$WORK/ffmpeg" "$WORK/x264"
tar -xJf "$SOURCES/ffmpeg-${FFMPEG_VERSION}.tar.xz" -C "$WORK/ffmpeg" --strip-components 1
tar -xjf "$SOURCES/x264-${X264_COMMIT}.tar.bz2" -C "$WORK/x264" --strip-components 1

X264_FLAGS=(--prefix="$PREFIX" --enable-static --disable-cli --disable-opencl --disable-lavf --disable-swscale --disable-ffms --disable-gpac --disable-lsmash)
FFMPEG_TARGET=()
EXE="ffmpeg"
case "$TARGET" in
  win64)
    X264_FLAGS+=(--host=x86_64-w64-mingw32 --cross-prefix=x86_64-w64-mingw32-)
    FFMPEG_TARGET=(--arch=x86_64 --target-os=mingw32 --cross-prefix=x86_64-w64-mingw32- --extra-ldflags="-static")
    EXE="ffmpeg.exe"
    ;;
  mac-arm64)
    FLAGS="-arch arm64 -mmacosx-version-min=$MAC_ARM64_MIN"
    X264_FLAGS+=(--host=aarch64-apple-darwin --extra-cflags="$FLAGS" --extra-ldflags="$FLAGS")
    FFMPEG_TARGET=(--arch=arm64 --target-os=darwin --enable-cross-compile --cc="clang" --extra-cflags="$FLAGS" --extra-ldflags="$FLAGS")
    ;;
  mac-x86_64)
    FLAGS="-arch x86_64 -mmacosx-version-min=$MAC_X86_64_MIN"
    X264_FLAGS+=(--host=x86_64-apple-darwin --extra-cflags="$FLAGS" --extra-ldflags="$FLAGS")
    FFMPEG_TARGET=(--arch=x86_64 --target-os=darwin --enable-cross-compile --cc="clang" --extra-cflags="$FLAGS" --extra-ldflags="$FLAGS")
    ;;
  *) echo "unknown target $TARGET" >&2; exit 2 ;;
esac

(cd "$WORK/x264" && ./configure "${X264_FLAGS[@]}" && make -j"$JOBS" && make install-lib-static)

# Only what the plugin's export command and its "pictures + command" fallback use.
FFMPEG_FLAGS=(
  --prefix="$PREFIX"
  --pkg-config=pkg-config --pkg-config-flags=--static
  --enable-gpl --enable-libx264
  --enable-static --disable-shared
  --disable-everything --disable-autodetect --disable-network --disable-doc --disable-debug
  --disable-ffplay --disable-ffprobe --disable-avdevice
  --enable-protocol=file,pipe
  --enable-demuxer=concat,image2,image_jpeg_pipe,mjpeg
  --enable-decoder=mjpeg
  --enable-parser=mjpeg
  --enable-encoder=libx264
  --enable-muxer=mp4
  --enable-filter=blend,concat,format,fps,null,pad,scale,setpts,setsar,tpad,trim
)
(
  cd "$WORK/ffmpeg"
  PKG_CONFIG_PATH="$PREFIX/lib/pkgconfig" ./configure "${FFMPEG_TARGET[@]}" "${FFMPEG_FLAGS[@]}" \
    || { tail -n 60 ffbuild/config.log; exit 1; }
  make -j"$JOBS"
)

cp "$WORK/ffmpeg/$EXE" "$OUT/$EXE"
case "$TARGET" in
  win64) x86_64-w64-mingw32-strip "$OUT/$EXE" ;;
  mac-*) strip "$OUT/$EXE" ;;
esac
cp "$WORK/ffmpeg/COPYING.GPLv2" "$OUT/ffmpeg-LICENSE.txt"

{
  echo "FFmpeg $FFMPEG_VERSION ($FFMPEG_URL)"
  echo "sha256 $( (sha256sum "$SOURCES/ffmpeg-${FFMPEG_VERSION}.tar.xz" 2>/dev/null || shasum -a 256 "$SOURCES/ffmpeg-${FFMPEG_VERSION}.tar.xz") | cut -d' ' -f1)"
  echo "x264 $X264_COMMIT ($X264_URL)"
  echo "sha256 $( (sha256sum "$SOURCES/x264-${X264_COMMIT}.tar.bz2" 2>/dev/null || shasum -a 256 "$SOURCES/x264-${X264_COMMIT}.tar.bz2") | cut -d' ' -f1)"
  echo "target $TARGET"
  echo "ffmpeg configure: ${FFMPEG_TARGET[*]} ${FFMPEG_FLAGS[*]}"
  echo "x264 configure: ${X264_FLAGS[*]}"
} > "$OUT/build-info.txt"
ls -l "$OUT"
