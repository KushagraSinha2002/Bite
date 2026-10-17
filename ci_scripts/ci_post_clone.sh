#!/bin/zsh
# Xcode Cloud: runs after the repository is cloned, before any build action.
# Fails the workflow early if formatting or import boundaries are violated.
set -euo pipefail

cd "${CI_PRIMARY_REPOSITORY_PATH:-$(dirname "$0")/..}"

if [[ ! -f Config.xcconfig ]]; then
    cp Config.example.xcconfig Config.xcconfig
fi

./scripts/lint.sh
