#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="FractalLens"
APP_BUNDLE="$ROOT_DIR/dist/Fractal Lens.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

cd "$ROOT_DIR"
swift build

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS" "$RESOURCES"
cp "$ROOT_DIR/.build/debug/$APP_NAME" "$MACOS/$APP_NAME"
cp "$ROOT_DIR/Support/Info.plist" "$CONTENTS/Info.plist"
cp -R "$ROOT_DIR/Sources/FractalLens/Resources/." "$RESOURCES/"

if [[ "${1:-}" == "--verify" ]]; then
	/usr/bin/plutil -extract CFBundleIdentifier raw -o - "$CONTENTS/Info.plist"
	/usr/bin/plutil -extract CFBundleURLTypes.0.CFBundleURLSchemes.0 raw -o - "$CONTENTS/Info.plist"
	test -f "$RESOURCES/Fonts/GoogleSans-VariableFont.ttf"
	test -f "$RESOURCES/Fonts/GoogleSans-Italic-VariableFont.ttf"
	exit 0
fi

/usr/bin/open -n "$APP_BUNDLE"
