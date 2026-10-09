#!/bin/zsh
# Formats all Swift sources in place with Apple's swift-format.
set -euo pipefail

cd "$(dirname "$0")/.."

sources=(Bite BiteTests BiteUITests)
[[ -d BiteKit ]] && sources+=(BiteKit)

xcrun swift-format format --in-place --recursive --parallel "${sources[@]}"
