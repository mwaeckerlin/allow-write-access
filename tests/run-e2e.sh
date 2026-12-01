#!/usr/bin/env bash
# E2E: the unprivileged user can write into a root owned volume only after
# mwaeckerlin/allow-write-access has run on it, and the container stops at once.
# Usage: bash tests/run-e2e.sh
set -uo pipefail

cd "$(dirname "$0")/.."
COMPOSE_FILE="tests/docker-compose.yml"
COMPOSE=(docker compose -f "${COMPOSE_FILE}" --profile writer)

source tests/stack.sh
stack_use allow-write-access-e2e

trap stack_cleanup EXIT

PASS=0
FAIL=0
_pass() { PASS=$((PASS + 1)); echo "  PASS  $1"; }
_fail() { FAIL=$((FAIL + 1)); echo "  FAIL  $1: $2"; }

_write() { "${COMPOSE[@]}" run --rm -T writer sh -c "$1" > /dev/null 2>&1; }
# the command is refused by the file system: it ends with an error that says so,
# not merely with a failing docker or compose command
_denied() {
    local out rc
    out=$("${COMPOSE[@]}" run --rm -T writer sh -c "$1" 2>&1)
    rc=$?
    [[ ${rc} -ne 0 && "${out}" == *"ermission denied"* ]]
}

echo "==> E2E: write access to volumes"
stack_down > /dev/null || exit 1
stack_build mwaeckerlin/allow-write-access . > /dev/null || exit 1
# the fixture image owns a subdirectory tree as root, created at build time; the first start of the
# unprivileged writer on the fresh volumes copies it into them before access is granted
"${COMPOSE[@]}" build writer > /dev/null || exit 1
E2E_FIXTURE_BUILT=1
"${COMPOSE[@]}" run --rm -T writer true > /dev/null 2>&1 || exit 1

if _denied 'touch /app/granted/probe'; then
    _pass "volume_starts_root_owned"
else
    _fail "volume_starts_root_owned" "the writer was not refused by the file system before access was granted"
fi

if ! UP=$("${COMPOSE[@]}" up -d allow 2>&1); then
    echo "${UP}"
    echo "FAIL: the allow container does not start, no test runs"
    exit 1
fi
DONE=0
for _ in $(seq 60); do
    if "${COMPOSE[@]}" logs allow 2>&1 | grep -q '^allow.*done$\|done$'; then DONE=1; break; fi
    sleep 1
done
if [[ ${DONE} -eq 1 ]]; then _pass "reports_done"; else _fail "reports_done" "$("${COMPOSE[@]}" logs allow 2>&1)"; fi

if _write 'touch /app/granted/probe && test -f /app/granted/probe'; then _pass "writes_after_grant"; else _fail "writes_after_grant" "cannot write into /app/granted"; fi
if _write 'touch /app/nested/deep/deeper/probe && echo x >> /app/nested/deep/file'; then _pass "writes_below_nested_directories"; else _fail "writes_below_nested_directories" "cannot write below /app/nested"; fi
if _denied 'touch /app/untouched/probe'; then _pass "other_volumes_untouched"; else _fail "other_volumes_untouched" "a volume not mounted into the container was not refused by the file system"; fi

STATE=$("${COMPOSE[@]}" ps --format '{{.State}}' allow 2>&1)
if [[ "${STATE}" == "running" ]]; then _pass "keeps_running"; else _fail "keeps_running" "state is '${STATE}'"; fi

START=$(date +%s)
"${COMPOSE[@]}" stop -t 30 allow > /dev/null 2>&1
STOP_STATUS=$?
ELAPSED=$(( $(date +%s) - START ))
if [[ ${STOP_STATUS} -ne 0 ]]; then _fail "stops_at_once" "docker compose stop ended with status ${STOP_STATUS}"
elif [[ ${ELAPSED} -lt 10 ]]; then _pass "stops_at_once"; else _fail "stops_at_once" "stopping took ${ELAPSED}s"; fi

echo ""
echo "==> E2E results: ${PASS} passed, ${FAIL} failed"
[[ ${FAIL} -eq 0 ]] || exit 1
