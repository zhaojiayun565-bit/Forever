#!/bin/bash
#
# capture_screenshots.sh
#
# Captures all 8 App Store screenshots using the simulator.
# Requires: Xcode, iPhone 16 Pro Max simulator
#
# Usage: ./capture_screenshots.sh
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
OUTPUT_DIR="$HOME/Desktop/Forever-AppStore-Screenshots"
RAW_DIR="$OUTPUT_DIR/raw"
FINAL_DIR="$OUTPUT_DIR"

# iPhone 17 Pro Max dimensions (6.9-inch, 1320x2868)
DEVICE_NAME="iPhone 17 Pro Max"
SIMULATOR_ID=""

# Screen names matching ScreenshotScreen enum
SCREENS=("us" "widgets" "distance" "map" "drawing" "message" "question" "pairing")
OUTPUT_NAMES=("01-us" "02-widgets" "03-distance" "04-map" "05-drawing" "06-message" "07-question" "08-pairing")

echo "=== Forever App Store Screenshot Capture ==="
echo ""

# Create output directories
mkdir -p "$RAW_DIR"
mkdir -p "$FINAL_DIR"

# Find iPhone 16 Pro Max simulator
echo "Finding $DEVICE_NAME simulator..."
SIMULATOR_ID=$(xcrun simctl list devices available | grep "$DEVICE_NAME" | head -1 | sed -E 's/.*\(([A-F0-9-]+)\).*/\1/')

if [ -z "$SIMULATOR_ID" ]; then
    echo "Error: Could not find $DEVICE_NAME simulator"
    echo "Available simulators:"
    xcrun simctl list devices available | grep iPhone
    exit 1
fi

echo "Found simulator: $SIMULATOR_ID"

# Boot simulator if needed
echo "Booting simulator..."
xcrun simctl boot "$SIMULATOR_ID" 2>/dev/null || true
sleep 3

# Set clean status bar
echo "Setting clean status bar (9:41, full battery/signal)..."
xcrun simctl status_bar "$SIMULATOR_ID" override \
    --time "9:41" \
    --batteryState charged \
    --batteryLevel 100 \
    --cellularMode active \
    --cellularBars 4 \
    --wifiBars 3 \
    --operatorName ""

# Build the app for simulator
echo ""
echo "Building Forever for simulator..."
cd "$PROJECT_DIR"
xcodebuild -project Forever.xcodeproj \
    -scheme Forever \
    -configuration Debug \
    -destination "id=$SIMULATOR_ID" \
    -derivedDataPath build/DerivedData \
    build \
    2>&1 | grep -E '(error:|warning:|BUILD|Compiling)' || true

APP_PATH=$(find build/DerivedData -name "Forever.app" -type d | head -1)

if [ -z "$APP_PATH" ]; then
    echo "Error: Could not find built app"
    exit 1
fi

echo "Built app at: $APP_PATH"

# Install the app
echo "Installing app..."
xcrun simctl install "$SIMULATOR_ID" "$APP_PATH"

# Capture each screen
echo ""
echo "Capturing screenshots..."

for i in "${!SCREENS[@]}"; do
    screen="${SCREENS[$i]}"
    output_name="${OUTPUT_NAMES[$i]}"
    
    echo "  Capturing: $screen -> $output_name.png"
    
    # Launch app with screenshot mode
    xcrun simctl terminate "$SIMULATOR_ID" com.jiayunzhao.Forever 2>/dev/null || true
    sleep 0.5
    
    xcrun simctl launch "$SIMULATOR_ID" com.jiayunzhao.Forever \
        -screenshotMode "$screen"
    
    # Wait for app to render
    sleep 3
    
    # Capture screenshot
    xcrun simctl io "$SIMULATOR_ID" screenshot "$RAW_DIR/$output_name.png"
    
    echo "    Saved: $RAW_DIR/$output_name.png"
done

# Terminate app
xcrun simctl terminate "$SIMULATOR_ID" com.jiayunzhao.Forever 2>/dev/null || true

# Reset status bar
echo ""
echo "Resetting status bar..."
xcrun simctl status_bar "$SIMULATOR_ID" clear

# Compose final screenshots with framing
echo ""
echo "Compositing final framed screenshots..."
swift "$SCRIPT_DIR/compose_screenshots.swift" "$RAW_DIR" "$FINAL_DIR"

# Verify outputs
echo ""
echo "Verifying output files..."
echo ""

PASS=0
FAIL=0

for name in "01-every-day-counts" "02-widgets" "03-distance" "04-map" "05-drawing" "06-message" "07-question" "08-pairing"; do
    file="$FINAL_DIR/$name.png"
    if [ -f "$file" ]; then
        # Check dimensions and alpha
        INFO=$(sips -g pixelWidth -g pixelHeight -g hasAlpha "$file" 2>/dev/null)
        WIDTH=$(echo "$INFO" | grep pixelWidth | awk '{print $2}')
        HEIGHT=$(echo "$INFO" | grep pixelHeight | awk '{print $2}')
        ALPHA=$(echo "$INFO" | grep hasAlpha | awk '{print $2}')
        
        if [ "$WIDTH" = "1320" ] && [ "$HEIGHT" = "2868" ] && [ "$ALPHA" = "no" ]; then
            echo "  ✓ $name.png - ${WIDTH}x${HEIGHT}, no alpha"
            ((PASS++))
        else
            echo "  ✗ $name.png - ${WIDTH}x${HEIGHT}, alpha=$ALPHA (expected 1320x2868, no alpha)"
            ((FAIL++))
        fi
    else
        echo "  ✗ $name.png - FILE NOT FOUND"
        ((FAIL++))
    fi
done

echo ""
echo "=== Results ==="
echo "Passed: $PASS / 8"
echo "Failed: $FAIL / 8"
echo ""
echo "Raw screenshots: $RAW_DIR"
echo "Final screenshots: $FINAL_DIR"

if [ $FAIL -gt 0 ]; then
    exit 1
fi

echo ""
echo "Done!"
