#!/usr/bin/env bash
# Runs the Riftwarden test suite headless and fails on any Godot error output.
# Usage: tools/run_tests.sh [filter]     GODOT env var overrides the binary.
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
mkdir -p build && touch build/.gdignore
LOG=build/test_output.log

# Import first so class_name scripts and resources are registered.
"$GODOT" --headless --path . --import >build/import.log 2>&1
if grep -E "SCRIPT ERROR|Parse Error|ERROR:" build/import.log >/dev/null; then
  cat build/import.log
  echo "Import reported errors." >&2
  exit 1
fi

ARGS=()
if [[ $# -gt 0 ]]; then ARGS=(-- "--filter=$1"); fi
"$GODOT" --headless --path . -s res://tests/framework/runner.gd "${ARGS[@]}" 2>&1 | tee "$LOG"
STATUS=${PIPESTATUS[0]}

# Godot can exit 0 after script errors, so scan the output as well.
if grep -E "SCRIPT ERROR|Parse Error|ERROR:|WARNING:" "$LOG" >/dev/null; then
  echo "Godot printed errors or warnings during the test run (see $LOG)." >&2
  exit 1
fi
exit "$STATUS"
