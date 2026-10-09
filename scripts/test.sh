#!/bin/zsh
# Runs the Bite test plan on an iOS simulator and prints a short summary.
# Usage: scripts/test.sh ["iPhone 17"]   (full log: build/test.log)
set -uo pipefail

cd "$(dirname "$0")/.."
mkdir -p build

device="${1:-iPhone 17}"

xcodebuild test \
    -project Bite.xcodeproj \
    -scheme Bite \
    -testPlan Bite \
    -destination "platform=iOS Simulator,name=${device}" \
    -derivedDataPath build/DerivedData \
    > build/test.log 2>&1
test_status=$?

grep -E "error:|warning:|Test Suite '.*' (passed|failed)|Test case .* (passed|failed)|Test run with|\*\* (TEST|BUILD) " build/test.log \
    | grep -v -e "^ld: warning: ignoring duplicate" -e "appintentsmetadataprocessor" \
    | sort -u

exit $test_status
