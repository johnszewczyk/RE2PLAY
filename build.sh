#!/usr/bin/env bash
set -euo pipefail

# Builds the re2play executable into $BUILD_DIR.
#
# Usage:
#   ./build.sh          incremental build (prints the executable path)
#   ./build.sh clean    remove the build directory
#   ./build.sh show     print the executable path without building
#
# launch.sh is the master build-launch entry point; this script is the
# build-only engine it delegates to (and which other tooling may call).

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="${TMPDIR:-/private/tmp}/RE2PLAY-build"
CONFIGURATION="${RE2PLAY_BUILD_CONFIGURATION:-release}"
case "$CONFIGURATION" in release|debug) ;; *) echo "Invalid build configuration: $CONFIGURATION" >&2; exit 2;; esac
EXECUTABLE="$BUILD_DIR/$CONFIGURATION/re2play"

case "${1:-}" in
  clean)
    rm -rf "$BUILD_DIR"
    echo "Cleaned $BUILD_DIR"
    exit 0
    ;;
  show)
    echo "$EXECUTABLE"
    exit 0
    ;;
esac

mkdir -p "$BUILD_DIR"

if [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

export CLANG_MODULE_CACHE_PATH="$BUILD_DIR/module-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$BUILD_DIR/module-cache"
export XDG_CACHE_HOME="$BUILD_DIR/cache"

cd "$ROOT_DIR"
# Keep the argument array nonempty for macOS Bash 3.2 with nounset.
args=(--build-path "$BUILD_DIR" --configuration "$CONFIGURATION" --product re2play)
if [[ -n "${RE2PLAY_BUILD_JOBS:-}" ]]; then args+=(--jobs "$RE2PLAY_BUILD_JOBS"); fi
swift build "${args[@]}"
echo "$EXECUTABLE"
