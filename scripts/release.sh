#!/bin/zsh
# Archives Bite and uploads the IPA to App Store Connect / TestFlight.
# Requires Xcode signed in with the Apple ID that owns com.kushagrasinha.Bite.
set -euo pipefail

cd "$(dirname "$0")/.."

./scripts/lint.sh

number_file=scripts/build-number
n=$(( $(< "$number_file") + 1 ))
printf '%s\n' "$n" > "$number_file"
git add "$number_file"
git commit -m "chore(release): bump build number to ${n}"

mkdir -p build
archive=build/Bite.xcarchive
export_path=build/export

xcodebuild archive \
    -project Bite.xcodeproj \
    -scheme Bite \
    -configuration Release \
    -archivePath "$archive" \
    -allowProvisioningUpdates \
    CURRENT_PROJECT_VERSION="$n" \
    MARKETING_VERSION="$(sed -n 's/.*MARKETING_VERSION = \([^;]*\);/\1/p' Bite.xcodeproj/project.pbxproj | head -1)"

xcodebuild -exportArchive \
    -archivePath "$archive" \
    -exportOptionsPlist scripts/ExportOptions.plist \
    -exportPath "$export_path" \
    -allowProvisioningUpdates

echo "Uploaded build ${n} to App Store Connect."
