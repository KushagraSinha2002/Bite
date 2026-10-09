#!/usr/bin/env bash
# Build, render, and export the Bite character.
# Usage: ./Scripts/run_all.sh [version]   (default: v001)
set -euo pipefail

cd "$(dirname "$0")/.."
VERSION="${1:-v001}"
BLENDER="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"

"$BLENDER" -b -P Scripts/build_bite.py
"$BLENDER" -b Source/bite_master.blend -P Scripts/render_checkpoint.py -- "$VERSION"
"$BLENDER" -b Source/bite_master.blend -P Scripts/export_usdz.py -- "$VERSION"
