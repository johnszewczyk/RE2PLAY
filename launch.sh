#!/usr/bin/env bash
set -euo pipefail

# RE2PLAY master build-launch script.
#
# This is the single entry point for building and launching the app.
# It delegates the actual compile step to build.sh, then assembles an .app
# bundle and opens it.
#
# Usage:
#   ./launch.sh            build and launch the app (default)
#   ./launch.sh build      build the executable only (no launch)
#   ./launch.sh launch     build and launch the app
#   ./launch.sh run        alias for launch
#   ./launch.sh clean      remove the build directory
#   ./launch.sh help       show this help
#
# Environment:
#   RE2PLAY_NO_LAUNCH=1    build the app bundle but do not open it
#   TMPDIR=...             override the build directory base

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="${TMPDIR:-/private/tmp}/RE2PLAY-build"
APP_DIR="$BUILD_DIR/RE2PLAY.app"
USER_APP_DIR="$HOME/Applications/RE2PLAY.app"
CONFIGURATION="${RE2PLAY_BUILD_CONFIGURATION:-release}"
case "$CONFIGURATION" in release|debug) ;; *) echo "Invalid build configuration: $CONFIGURATION" >&2; exit 2;; esac
EXECUTABLE="$BUILD_DIR/$CONFIGURATION/re2play"
ICON_SOURCE="$ROOT_DIR/AppIcon.icns"

usage() {
  cat <<'EOF'
RE2PLAY master build-launch script

Usage:
  ./launch.sh            build and launch the app (default)
  ./launch.sh build      build the executable only (no launch)
  ./launch.sh install    build and install to ~/Applications for Launchpad
  ./launch.sh launch     build and launch the app
  ./launch.sh run        alias for launch
  ./launch.sh clean      remove the build directory
  ./launch.sh help       show this help

Environment:
  RE2PLAY_NO_LAUNCH=1    build the app bundle but do not open it
  TMPDIR=...             override the build directory base
EOF
}

build() {
  "$ROOT_DIR/build.sh" >/dev/null
  [[ -x "$EXECUTABLE" ]] || { echo "Missing built executable: $EXECUTABLE" >&2; exit 1; }
}

make_app() {
  rm -rf "$APP_DIR"
  mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
  cp "$EXECUTABLE" "$APP_DIR/Contents/MacOS/RE2PLAY"
  if [[ -f "$ICON_SOURCE" ]]; then
    cp "$ICON_SOURCE" "$APP_DIR/Contents/Resources/AppIcon.icns"
  fi
  cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>RE2PLAY</string>
<key>CFBundleIdentifier</key><string>com.john.re2play</string>
<key>CFBundleName</key><string>RE2PLAY</string>
<key>CFBundleDisplayName</key><string>RE2PLAY</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.20</string>
<key>CFBundleVersion</key><string>1.0.20</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>LSApplicationCategoryType</key><string>public.app-category.music</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
  chmod +x "$APP_DIR/Contents/MacOS/RE2PLAY"
  codesign --force --sign - "$APP_DIR"
  codesign --verify --strict "$APP_DIR"

  # Validate before swapping; a failed build/sign must leave the installed copy usable.
  mkdir -p "$HOME/Applications"
  local stage
  stage="$(mktemp -d "$HOME/Applications/.re2play-install.XXXXXX")"
  if ! ditto "$APP_DIR" "$stage/RE2PLAY.app" || ! codesign --verify --strict "$stage/RE2PLAY.app"; then
    rm -rf "$stage"
    return 1
  fi
  if [[ "${RE2PLAY_REQUIRE_IDLE:-0}" == "1" ]] &&
     pgrep -fx "$USER_APP_DIR/Contents/MacOS/RE2PLAY" >/dev/null; then
    rm -rf "$stage"
    echo "RE2PLAY started while building; signed candidate retained, installed bundle unchanged" >&2
    return 2
  fi
  if [[ -e "$USER_APP_DIR" ]]; then mv "$USER_APP_DIR" "$stage/previous.app"; fi
  if ! mv "$stage/RE2PLAY.app" "$USER_APP_DIR"; then
    if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" "$USER_APP_DIR"; fi
    return 1
  fi
  rm -rf "$stage"

  LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
  if [[ -x "$LSREGISTER" ]]; then
    "$LSREGISTER" -f "$USER_APP_DIR" 2>/dev/null || true
  fi
}

launch() {
  build
  make_app
  if [[ "${RE2PLAY_NO_LAUNCH:-0}" == "1" ]]; then
    echo "Built app bundle: $APP_DIR (RE2PLAY_NO_LAUNCH=1; not opening)"
    return
  fi

  open "$USER_APP_DIR"

}

CMD="${1:-launch}"
case "$CMD" in
  build)
    build
    echo "Built: $EXECUTABLE"
    ;;
  install)
    build
    make_app
    echo "Installed to $USER_APP_DIR"
    ;;
  launch|run)
    launch
    ;;
  clean)
    rm -rf "$BUILD_DIR"
    echo "Cleaned $BUILD_DIR"
    ;;
  help|-h|--help)
    usage
    ;;
  *)
    echo "Unknown command: $CMD" >&2
    usage
    exit 1
    ;;
esac
