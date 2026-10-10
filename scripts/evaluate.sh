#!/bin/zsh
# Runs the Phase 2 recognition benchmark (BiteEvaluations) on an iOS simulator.
# Usage: BITE_BENCHMARK_DIR=~/BiteBenchmark [BITE_VARIANT=stub] [BITE_ANGLE=top] scripts/evaluate.sh ["iPhone 17"]
# Variants: stub, v1-fm-vision. Run the others from the Debug benchmark screen on a device:
# v2-fm-clip and v3-clip need Core AI, which the simulator lacks, and pcc needs the app's
# Private Cloud Compute entitlement.
# Results: $BITE_BENCHMARK_DIR/results/<variant>-<angle>-<time>/ (report.md, rows.json, Evaluations JSON).
# Full log: build/evaluate.log. Latency on a simulator is not the exit-gate number; use a device.
set -uo pipefail

cd "$(dirname "$0")/.."
mkdir -p build

if [[ -z "${BITE_BENCHMARK_DIR:-}" ]]; then
    echo "error: set BITE_BENCHMARK_DIR to the benchmark folder exported from the Debug benchmark screen" >&2
    exit 2
fi

device="${1:-iPhone 17}"

# xcodebuild passes TEST_RUNNER_-prefixed variables to the test process without the prefix.
export TEST_RUNNER_BITE_BENCHMARK_DIR="${BITE_BENCHMARK_DIR:A}"
export TEST_RUNNER_BITE_VARIANT="${BITE_VARIANT:-stub}"
export TEST_RUNNER_BITE_ANGLE="${BITE_ANGLE:-top}"
[[ -n "${BITE_EVALUATION_OUTPUT:-}" ]] && export TEST_RUNNER_BITE_EVALUATION_OUTPUT="${BITE_EVALUATION_OUTPUT:A}"
[[ -n "${BITE_MODELS_DIR:-}" ]] && export TEST_RUNNER_BITE_MODELS_DIR="${BITE_MODELS_DIR:A}"

(
    cd BiteKit
    xcodebuild test \
        -scheme BiteKit-Package \
        -only-testing:BiteEvaluations \
        -destination "platform=iOS Simulator,name=${device}" \
        -derivedDataPath ../build/DerivedDataKit
) > build/evaluate.log 2>&1
test_status=$?

grep -E "error:|Test run with|\*\* TEST |^### |^\| " build/evaluate.log | grep -v "appintentsmetadataprocessor" | awk '!seen[$0]++'

exit $test_status
