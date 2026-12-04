#!/usr/bin/env bash
# Runs a test command with a hard time limit (default and maximum: 120 s).
# Usage: run-tests.sh [--timeout SECONDS] -- <command> [args ...]
# Exit code: the command's, or 124 on timeout.
set -euo pipefail

usage() { echo "usage: $0 [--timeout SECONDS] -- <command> [args ...]" >&2; exit 2; }

limit=120
while (( $# )); do
  case "$1" in
    --timeout) limit="${2:-}"; shift 2 || usage ;;
    --) shift; break ;;
    *) usage ;;
  esac
done
(( $# )) || usage
if ! [[ "$limit" =~ ^[0-9]+$ ]] || (( limit < 1 || limit > 120 )); then
  echo "FAILED: --timeout must be 1 to 120 seconds (the skill's limit per run)" >&2; exit 2
fi

marker="$(mktemp)"; rm -f "$marker"
trap 'rm -f "$marker"' EXIT

# Job control puts each background job in its own process group,
# so the whole tree of the test command can be stopped.
set -m
"$@" </dev/null &
pid=$!
(
  sleep "$limit"
  : >"$marker"
  kill -TERM -- "-$pid" 2>/dev/null
  sleep 5
  kill -KILL -- "-$pid" 2>/dev/null
) >/dev/null 2>&1 &
watchdog=$!
set +m

# Reaping is wrapped in 2>/dev/null to hide bash's "Terminated" job notices;
# the test command keeps its own stdout and stderr.
rc=0
{ wait "$pid" || rc=$?; } 2>/dev/null
kill -- "-$watchdog" 2>/dev/null || true
{ wait "$watchdog" || true; } 2>/dev/null

if [[ -e "$marker" ]]; then
  echo "TIMEOUT: stopped after ${limit}s: $*" >&2
  echo "  A timeout is a finding: record it in the report, do not retry or raise the limit." >&2
  exit 124
fi
exit "$rc"
