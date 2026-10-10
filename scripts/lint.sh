#!/bin/zsh
# Lints Swift sources and enforces module import boundaries.
# Runs locally and in Xcode Cloud (ci_scripts/ci_post_clone.sh).
set -euo pipefail

cd "$(dirname "$0")/.."

sources=(Bite BiteTests BiteUITests)
[[ -d BiteKit ]] && sources+=(BiteKit)

echo "swift-format lint (strict)"
xcrun swift-format lint --strict --recursive --parallel "${sources[@]}"

echo "Import boundaries"
failed=0

# Only the composition root may import BitePersistence or BiteServices (ADR-005).
violations=$(grep -rln --include='*.swift' -E '^[[:space:]]*import (BitePersistence|BiteServices)$' Bite | grep -v '^Bite/App/' || true)
if [[ -n "$violations" ]]; then
    echo "error: BitePersistence or BiteServices imported outside Bite/App/:"
    echo "$violations"
    failed=1
fi

# Test builders and fakes never ship in the app.
violations=$(grep -rln --include='*.swift' '^[[:space:]]*import BiteTestSupport' Bite || true)
if [[ -n "$violations" ]]; then
    echo "error: BiteTestSupport imported by the app target:"
    echo "$violations"
    failed=1
fi

# BiteDomain imports only Foundation.
if [[ -d BiteKit/Sources/BiteDomain ]]; then
    violations=$(grep -rhn --include='*.swift' '^[[:space:]]*import ' BiteKit/Sources/BiteDomain | grep -v 'import Foundation$' || true)
    if [[ -n "$violations" ]]; then
        echo "error: BiteDomain must import only Foundation:"
        echo "$violations"
        failed=1
    fi
fi

# BiteServices builds on the domain only, never on storage or UI.
if [[ -d BiteKit/Sources/BiteServices ]]; then
    violations=$(grep -rln --include='*.swift' -E '^[[:space:]]*import (BitePersistence|BiteDesignSystem|SwiftData|SwiftUI|UIKit)$' BiteKit/Sources/BiteServices || true)
    if [[ -n "$violations" ]]; then
        echo "error: BiteServices must import only BiteDomain and Apple service frameworks:"
        echo "$violations"
        failed=1
    fi
fi

# BiteDesignSystem must not depend on domain or storage.
if [[ -d BiteKit/Sources/BiteDesignSystem ]]; then
    violations=$(grep -rln --include='*.swift' -E '^[[:space:]]*import (BiteDomain|BitePersistence|SwiftData)' BiteKit/Sources/BiteDesignSystem || true)
    if [[ -n "$violations" ]]; then
        echo "error: BiteDesignSystem must not import domain or storage modules:"
        echo "$violations"
        failed=1
    fi
fi

if (( failed )); then
    exit 1
fi

echo "Lint passed"
