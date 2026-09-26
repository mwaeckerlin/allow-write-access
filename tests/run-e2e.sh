#!/usr/bin/env bash
# E2E: the unprivileged user can write into a root owned volume only after
# mwaeckerlin/allow-write-access has run on it, and the container stops at once.
# Usage: bash tests/run-e2e.sh
set -uo pipefail

cd "$(dirname "$0")/.."
COMPOSE="tests/docker-compose.yml"

cleanup() {
    docker compose -f "$COMPOSE" --profile writer down -v --remove-orphans > /dev/null 2>&1 || true
}
trap cleanup EXIT

PASS=0
FAIL=0
_pass() { PASS=$((PASS + 1)); echo "  PASS  $1"; }
_fail() { FAIL=$((FAIL + 1)); echo "  FAIL  $1: $2"; }

_write() { docker compose -f "$COMPOSE" run --rm -T writer sh -c "$1" > /dev/null 2>&1; }

echo "==> E2E: write access to volumes"
cleanup
# a subdirectory inside the volume, created by root before access is granted
docker compose -f "$COMPOSE" run --rm -T --user root writer sh -c 'mkdir -p /app/nested/deep/deeper && touch /app/nested/deep/file' > /dev/null 2>&1

if _write 'touch /app/granted/probe'; then
    _fail "volume_starts_root_owned" "the writer could write before access was granted"
else
    _pass "volume_starts_root_owned"
fi

docker compose -f "$COMPOSE" up -d allow > /dev/null 2>&1
DONE=0
for _ in $(seq 60); do
    if docker compose -f "$COMPOSE" logs allow 2>&1 | grep -q '^allow.*done$\|done$'; then DONE=1; break; fi
    sleep 1
done
if [[ ${DONE} -eq 1 ]]; then _pass "reports_done"; else _fail "reports_done" "$(docker compose -f "$COMPOSE" logs allow 2>&1)"; fi

if _write 'touch /app/granted/probe && test -f /app/granted/probe'; then _pass "writes_after_grant"; else _fail "writes_after_grant" "cannot write into /app/granted"; fi
if _write 'touch /app/nested/deep/deeper/probe && echo x >> /app/nested/deep/file'; then _pass "writes_below_nested_directories"; else _fail "writes_below_nested_directories" "cannot write below /app/nested"; fi
if _write 'touch /app/untouched/probe'; then _fail "other_volumes_untouched" "a volume not mounted into the container became writable"; else _pass "other_volumes_untouched"; fi

STATE=$(docker compose -f "$COMPOSE" ps --format '{{.State}}' allow 2>&1)
if [[ "${STATE}" == "running" ]]; then _pass "keeps_running"; else _fail "keeps_running" "state is '${STATE}'"; fi

START=$(date +%s)
docker compose -f "$COMPOSE" stop -t 30 allow > /dev/null 2>&1
ELAPSED=$(( $(date +%s) - START ))
if [[ ${ELAPSED} -lt 10 ]]; then _pass "stops_at_once"; else _fail "stops_at_once" "stopping took ${ELAPSED}s"; fi

echo ""
echo "==> E2E results: ${PASS} passed, ${FAIL} failed"
[[ ${FAIL} -eq 0 ]] || exit 1
