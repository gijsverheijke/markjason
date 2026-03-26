#!/bin/bash
# Test: Verify that normal editing does NOT trigger the "File externally edited" banner
# Usage: ./scripts/test-external-change-banner.sh [path-to-markjason.app]
#
# What it does:
# 1. Creates a temp .md file
# 2. Opens it in markjason
# 3. Simulates typing (keystroke) via osascript
# 4. Waits for auto-save to trigger (2 seconds)
# 5. Checks if "File externally edited" banner appeared via Accessibility
# 6. Reports PASS/FAIL
#
# Requirements: markjason must be built and runnable. Grant Accessibility if prompted.

set -euo pipefail

APP="${1:-/Users/gijsmini/Library/Developer/Xcode/DerivedData/markjason-avgtevetllgmqfhinjtwelacruvh/Build/Products/Debug/markjason.app}"
TESTFILE=$(mktemp /tmp/markjason-test-XXXX.md)
echo "# Test File" > "$TESTFILE"
echo "" >> "$TESTFILE"
echo "Initial content for external change detection test." >> "$TESTFILE"

echo "=== External Change Banner Test ==="
echo "App: $APP"
echo "Test file: $TESTFILE"
echo ""

# Kill any running markjason first
killall markjason 2>/dev/null || true
sleep 1

# Open the test file in markjason
echo "1. Opening test file in markjason..."
open -a "$APP" "$TESTFILE"
sleep 3

# Verify the app is running
if ! pgrep -x markjason > /dev/null; then
    echo "FAIL: markjason did not start"
    rm -f "$TESTFILE"
    exit 1
fi

echo "2. Simulating keystrokes to trigger auto-save..."
# Type some characters — this should trigger auto-save
osascript <<'EOF'
tell application "markjason" to activate
delay 0.5
tell application "System Events"
    -- Move to end of document
    key code 125 using command down
    delay 0.3
    -- Press Enter then type some text
    keystroke return
    delay 0.1
    keystroke "This is a test edit to trigger auto-save."
    delay 0.1
    keystroke return
    keystroke "Adding more text to be sure."
end tell
EOF

echo "3. Waiting for auto-save to complete (3s)..."
sleep 3

# Check for the banner via Accessibility
echo "4. Checking for 'File externally edited' banner..."
BANNER_FOUND=$(osascript <<'EOF' 2>/dev/null || echo "error")
tell application "System Events"
    tell process "markjason"
        set allUI to entire contents of window 1
        set bannerFound to false
        repeat with uiElement in allUI
            try
                if name of uiElement contains "externally" then
                    set bannerFound to true
                    exit repeat
                end if
                if value of uiElement contains "externally" then
                    set bannerFound to true
                    exit repeat
                end if
            end try
        end repeat
        return bannerFound
    end tell
end tell
EOF
)

# Also check by looking for the static text directly
BANNER_TEXT=$(osascript <<'EOF' 2>/dev/null || echo "")
tell application "System Events"
    tell process "markjason"
        try
            set uiDesc to entire contents of window 1
            set foundTexts to {}
            repeat with el in uiDesc
                try
                    set elName to name of el as text
                    if elName contains "external" then
                        set end of foundTexts to elName
                    end if
                end try
            end repeat
            return foundTexts as text
        end try
    end tell
end tell
EOF
)

echo ""
echo "=== RESULT ==="
if [[ "$BANNER_FOUND" == "true" ]] || [[ "$BANNER_TEXT" == *"external"* ]]; then
    echo "❌ FAIL: 'File externally edited' banner appeared during normal editing!"
    echo "   Banner text found: $BANNER_TEXT"
    EXIT_CODE=1
else
    echo "✅ PASS: No false external change banner detected"
    EXIT_CODE=0
fi

# Cleanup
echo ""
echo "Cleaning up..."
killall markjason 2>/dev/null || true
rm -f "$TESTFILE"

exit $EXIT_CODE
