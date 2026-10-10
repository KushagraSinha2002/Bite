#!/bin/zsh
# Looks up every Phase 1 checklist product in Open Food Facts through the app and saves a
# screenshot of each result to build/scan-products/.
# Usage: scripts/scan-products.sh ["iPhone 17" | device UDID]   (full log: build/scan-products.log)
set -uo pipefail

cd "$(dirname "$0")/.."
mkdir -p build
rm -rf build/scan-products build/scan-products.xcresult

target="${1:-iPhone 17}"
if [[ "$target" == *-* && "$target" != *" "* ]]; then
    destination="id=${target}"
else
    destination="platform=iOS Simulator,name=${target}"
fi

TEST_RUNNER_BITE_LIVE_SCAN=1 xcodebuild test \
    -project Bite.xcodeproj \
    -scheme Bite \
    -testPlan Bite \
    -only-testing:BiteUITests/PackagedFoodScanTests \
    -destination "$destination" \
    -derivedDataPath build/DerivedData \
    -resultBundlePath build/scan-products.xcresult \
    -allowProvisioningUpdates \
    > build/scan-products.log 2>&1
test_status=$?

xcrun xcresulttool export attachments \
    --path build/scan-products.xcresult \
    --output-path build/scan-products > /dev/null 2>&1

# Name each screenshot after its product, from the manifest the export writes.
if [[ -f build/scan-products/manifest.json ]]; then
    python3 - <<'EOF'
import json, os
folder = "build/scan-products"
for test in json.load(open(os.path.join(folder, "manifest.json"))):
    for item in test.get("attachments", []):
        name = item.get("suggestedHumanReadableName", "")
        source = os.path.join(folder, item["exportedFileName"])
        if not os.path.exists(source):
            continue
        if name[:2].isdigit():
            target = name.split("_0_")[0].replace("/", "-")
            os.rename(source, os.path.join(folder, target + os.path.splitext(source)[1]))
        else:
            os.remove(source)
os.remove(os.path.join(folder, "manifest.json"))
EOF
fi

grep -E "error:|Test Case .* (passed|failed)|\*\* (TEST|BUILD) " build/scan-products.log | sort -u
echo "Screenshots: build/scan-products/"
exit $test_status
