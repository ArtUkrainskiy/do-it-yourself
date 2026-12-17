#!/usr/bin/env bash
# The polygon with real containers: every engine starts, and every incident is still broken; the monitoring sees the DB.
#
#     tests/smoke.sh            about 7 minutes; it deletes the database of every incident and stops the services at the end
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
  ./poly db status | grep "engine: $engine (healthy)" >/dev/null || fail "$engine is not healthy"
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
echo "=== monitoring"
./poly monitor up --telemetry
# the DB of the last incident is watched; what a service sends arrives
curl -sf -X POST http://localhost:4318/v1/traces -H "Content-Type: application/json" -d "{\"resourceSpans\": [{\"resource\": {\"attributes\": [
  {\"key\": \"service.name\", \"value\": {\"stringValue\": \"smoke\"}}]}, \"scopeSpans\": [{\"spans\": [{\"name\": \"GET /smoke\", \"kind\": 2,
  \"traceId\": \"5b8efff798038103d269b633813fc60c\", \"spanId\": \"eee19b7ec3c1b174\",
  \"startTimeUnixNano\": \"$(date +%s)000000000\", \"endTimeUnixNano\": \"$(date +%s)100000000\"}]}]}]}" >/dev/null || fail "the collector takes no traces"
for query in 'pg_stat_user_tables_n_live_tup{datname="incident_04"}' 'pg_stat_statements_query_id' 'node_memory_MemAvailable_bytes' \
             'traces_span_metrics_calls_total{service_name="smoke"}'; do
  for _ in $(seq 30); do
    curl -sfG http://localhost:19090/api/v1/query --data-urlencode "query=$query" >"$output"
    grep -q '"value"' "$output" && break
    sleep 2
  done
  grep -q '"value"' "$output" || fail "Prometheus has no $query"
done
curl -sf http://localhost:16686/api/v3/services | grep smoke >/dev/null || fail "Jaeger has no trace"
curl -sf http://localhost:13000/api/dashboards/uid/postgres >/dev/null || fail "Grafana has no dashboard"
echo "=== smoke: all as expected"
