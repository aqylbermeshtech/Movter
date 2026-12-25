#!/usr/bin/env bash
# Build Movter and run its tests in the iOS Simulator.
#
# Usage: run-tests.sh [test identifier ...]    e.g. run-tests.sh MovterTests/BugReportFixTests
# Set MOVTER_TEST_DEVICE to use a simulator other than iPhone 17.
set -euo pipefail
cd "$(dirname "$0")/../../../.."

device="${MOVTER_TEST_DEVICE:-iPhone 17}"
results="$(mktemp -d)"
log="$results/xcodebuild.log"

if [[ ! -f Config/Secrets.xcconfig ]]; then
  echo "Config/Secrets.xcconfig is missing. Copy Movter/Config/Secrets.xcconfig.example to it." >&2
  exit 1
fi

args=()
for test in "$@"; do args+=("-only-testing:$test"); done

echo "Testing Movter on $device. Log: $log"
status=0
xcodebuild test \
  -project Movter.xcodeproj \
  -scheme Movter \
  -destination "platform=iOS Simulator,name=$device" \
  -resultBundlePath "$results/tests.xcresult" \
  ${args[@]+"${args[@]}"} > "$log" 2>&1 || status=$?

if [[ $status -ne 0 ]]; then
  grep -E "error:|Test Case .* failed|\*\* .* FAILED" "$log" | sort -u | head -40 || tail -40 "$log"
fi
grep -E "Executed [0-9]+ tests?" "$log" | tail -1 || echo "No tests ran."
exit $status
