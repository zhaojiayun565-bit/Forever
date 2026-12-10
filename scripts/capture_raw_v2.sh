#!/bin/bash
#
# capture_raw_v2.sh
#
# Builds the app, seeds screenshot assets (memory photos + light wallpaper) into the
# simulator app container, and captures the raw-v2 screens at 1320×2868.
#
# Usage: ./scripts/capture_raw_v2.sh <photos-dir>
#   <photos-dir> must contain memory-high-park.jpg, memory-island-picnic.jpg,
#   memory-bluffs-sunset.jpg, memory-skating.jpg.
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
PHOTOS_DIR="${1:?Usage: $0 <photos-dir>}"
OUT_DIR="$HOME/Desktop/Forever-AppStore-Screenshots/raw-v2"
BUNDLE_ID="com.jiayunzhao.Forever"
DEVICE_NAME="iPhone 17 Pro Max"

SIM_ID=$(xcrun simctl list devices available | grep "$DEVICE_NAME (" | head -1 | sed -E 's/.*\(([A-F0-9-]+)\).*/\1/')
[ -n "$SIM_ID" ] || { echo "No $DEVICE_NAME simulator"; exit 1; }
xcrun simctl boot "$SIM_ID" 2>/dev/null || true
xcrun simctl bootstatus "$SIM_ID" -b >/dev/null

echo "Building..."
DERIVED="$PROJECT_DIR/build/DerivedData"
xcodebuild -project "$PROJECT_DIR/Forever.xcodeproj" -scheme Forever -configuration Debug \
    -destination "id=$SIM_ID" -derivedDataPath "$DERIVED" build -quiet
xcrun simctl install "$SIM_ID" "$DERIVED/Build/Products/Debug-iphonesimulator/Forever.app"

echo "Seeding assets..."
mkdir -p "$OUT_DIR"
swift "$SCRIPT_DIR/make_light_wallpaper.swift" "$OUT_DIR/00-wallpaper-light-gradient.png"
ASSETS="$(xcrun simctl get_app_container "$SIM_ID" "$BUNDLE_ID" data)/Documents/screenshot-assets"
mkdir -p "$ASSETS"
cp "$PHOTOS_DIR"/memory-*.jpg "$ASSETS/"
cp "$OUT_DIR/00-wallpaper-light-gradient.png" "$ASSETS/wallpaper-light.png"

xcrun simctl status_bar "$SIM_ID" override --time "9:41" --batteryState charged --batteryLevel 100 \
    --cellularMode active --cellularBars 4 --wifiBars 3 --operatorName ""

# capture <screen> <file> [wait] [extra launch args...]
capture() {
    local screen=$1 file=$2 wait=${3:-6}
    shift 3 || shift $#
    xcrun simctl terminate "$SIM_ID" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl launch "$SIM_ID" "$BUNDLE_ID" -screenshotMode "$screen" "$@" >/dev/null
    sleep "$wait"
    xcrun simctl io "$SIM_ID" screenshot --type=png "$OUT_DIR/$file" >/dev/null 2>&1
    echo "  $file"
}

echo "Capturing..."
capture map 01-map-photo-pins.png 10 -hideCompass
capture map 01b-map-photo-pins-with-compass.png 10
capture distance 02-home-screen-widgets.png
capture lockScreen 03-lock-screen-message-distance.png
capture lockScreenCircular 03b-lock-screen-message-days.png
capture lockMessage 03c-lock-widget-partner-message.png
capture lockDistance 03d-lock-widget-connected-distance.png
capture lockDays 03e-lock-widget-days-together.png
capture drawing 04-drawing-board.png
capture noteSmall 04b-partner-note-small.png
capture noteLarge 04c-partner-note-large.png
capture deepDive 05-deep-dive-question.png
capture us 06-us-dashboard.png
capture widgets 06b-widgets-overview.png

(cd "$(dirname "$OUT_DIR")" && rm -f "$HOME/Desktop/Forever-raw-v2.zip" && zip -qr "$HOME/Desktop/Forever-raw-v2.zip" raw-v2)
echo "Done: $OUT_DIR and ~/Desktop/Forever-raw-v2.zip"
