#!/usr/bin/env bash
# The polygon with real containers: every engine starts, and every incident is still broken.
#
#     tests/smoke.sh            about 5 minutes; it deletes the database of every incident and stops the services at the end
#
# An incident as it is given must fail its checks, but not the first step ("nothing is broken": the tests can run at all).
# That right solutions pass is not checked here: they would be spoilers.
set -euo pipefail
cd "$(dirname "$0")/.."

POLY_SOLUTION_DIR=$(mktemp -d)       # the given code, not what somebody has written in solutions/
export POLY_SOLUTION_DIR
output=$(mktemp)
trap './poly stop; rm -rf "$POLY_SOLUTION_DIR" "$output"' EXIT

fail() { echo "smoke: $*" >&2; exit 1; }

for engine in mongo mysql postgres; do
  echo "=== $engine"
  ./poly start social/01 "$engine"
  ./poly db status | grep -q "engine: $engine (healthy)" || fail "$engine is not healthy"
done

for folder in tracks/incidents/[0-9]*/; do
  lab=incidents/$(basename "$folder")
  echo "=== $lab"
  ./poly start "$lab"
  ./poly app reset
  code=0
  ./poly check "$lab" --no-commit >"$output" 2>&1 || code=$?
  cat "$output"
  [ "$code" = 1 ] || fail "$lab: the broken service has passed (exit $code)"
  grep -q "✓ 1 " "$output" || fail "$lab: the first step has to pass on the given service"
  grep -q "← you are here" "$output" || fail "$lab: no step is red, something else went wrong"
  ./poly app down
done
echo "=== smoke: all as expected"
