#!/usr/bin/env bash
# Checks that the tester only changed tests and reports since <base>.
# Compares the working tree (including untracked files) with <base>.
# Usage: check-changed-files.sh --base <ref> [--allow <path>] ...
#   --allow  a file the user approved changing (for example package.json)
set -euo pipefail

usage() { echo "usage: $0 --base <ref> [--allow <path>] ..." >&2; exit 2; }

base=""; allowed=()
while (( $# )); do
  case "$1" in
    --base) base="${2:-}"; shift 2 || usage ;;
    --allow) allowed+=("${2:-}"); shift 2 || usage ;;
    *) usage ;;
  esac
done
[[ -n "$base" ]] || usage
cd "$(git rev-parse --show-toplevel)"
git rev-parse --verify --quiet "$base^{commit}" >/dev/null || { echo "FAILED: unknown base ref '$base'" >&2; exit 2; }

errors=0
err() { echo "  - $1: $2" >&2; errors=$((errors + 1)); }

is_allowed() {
  local a
  for a in ${allowed[@]+"${allowed[@]}"}; do [[ "$1" == "$a" ]] && return 0; done
  return 1
}

is_test_path() {
  case "$1" in
    *_test.go) return 0 ;;
    *.test.ts|*.test.tsx|*.test.mts|*.test.cts|*.test.js|*.test.jsx|*.test.mjs|*.test.cjs) return 0 ;;
    *.spec.ts|*.spec.tsx|*.spec.mts|*.spec.cts|*.spec.js|*.spec.jsx|*.spec.mjs|*.spec.cjs) return 0 ;;
    test_*.py|*/test_*.py|*_test.py|conftest.py|*/conftest.py) return 0 ;;
    tests/*|*/tests/*|test/*|*/test/*|testdata/*|*/testdata/*) return 0 ;;
    __tests__/*|*/__tests__/*|__fixtures__/*|*/__fixtures__/*|__mocks__/*|*/__mocks__/*) return 0 ;;
  esac
  return 1
}

is_config_path() {
  case "${1##*/}" in
    package.json|bun.lock|bun.lockb|bunfig.toml|package-lock.json|pnpm-lock.yaml|yarn.lock) return 0 ;;
    vitest.config.*|vite.config.*|jest.config.*|tsconfig*.json) return 0 ;;
    go.mod|go.sum|Cargo.toml|Cargo.lock|nextest.toml) return 0 ;;
    pyproject.toml|requirements*.txt|setup.py|setup.cfg|poetry.lock|uv.lock|Pipfile|Pipfile.lock|tox.ini|pytest.ini|noxfile.py) return 0 ;;
  esac
  return 1
}

# Prints a Rust file without its #[cfg(test)] items (brace counting; braces
# inside strings or comments can confuse it, which only causes false alarms).
strip_cfg_test() {
  awk '
    function scan(s,   i, c) {
      for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (c == "{") { depth++; opened = 1 }
        else if (c == "}") { depth-- }
        else if (c == ";" && !opened && depth == 0) { done = 1 }
      }
      if (done || (opened && depth <= 0)) skip = 0
    }
    !skip && /^[[:space:]]*#\[cfg\(test\)\]/ {
      skip = 1; depth = 0; opened = 0; done = 0
      rest = $0; sub(/^[[:space:]]*#\[cfg\(test\)\]/, "", rest); scan(rest); next
    }
    skip { scan($0); next }
    { print }
  '
}

while IFS=$'\t' read -r status path; do
  [[ -n "$path" ]] || continue
  is_allowed "$path" && continue

  case "$path" in
    testing/README.md) continue ;;
    testing/*.md)
      [[ "$status" == "A" ]] || err "$path" "past reports must never be edited or deleted; write a new report instead"
      continue ;;
  esac

  if [[ "$status" == "D" ]]; then
    if is_test_path "$path"; then
      err "$path" "deleted a test; never delete tests, a failing test is a finding"
    else
      err "$path" "deleted production code; the tester may only change tests"
    fi
    continue
  fi

  is_test_path "$path" && continue

  if is_config_path "$path"; then
    err "$path" "dependency or config change; ask the user, and if approved rerun with --allow $path"
    continue
  fi

  if [[ "$path" == *.rs && "$status" == "M" ]]; then
    if diff -q <(git show "$base:$path" | strip_cfg_test) <(strip_cfg_test <"$path") >/dev/null; then
      continue
    fi
    err "$path" "changed outside the #[cfg(test)] module; revert the production code changes"
    continue
  fi

  err "$path" "production code changed; the tester may only change tests (revert it, or report the bug)"
done < <(
  git diff --name-status --no-renames "$base"
  git ls-files --others --exclude-standard | awk '{ print "A\t" $0 }'
)

if (( errors > 0 )); then
  echo "check-changed-files FAILED: ${errors} problem(s) since $base." >&2
  exit 1
fi
echo "check-changed-files OK" >&2
