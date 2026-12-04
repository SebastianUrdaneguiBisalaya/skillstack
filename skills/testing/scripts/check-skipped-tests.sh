#!/usr/bin/env bash
# Fails when lines added since <base> skip or focus tests (TypeScript, Go, Rust, Python).
# Checks added lines of tracked files and whole untracked files.
# Usage: check-skipped-tests.sh --base <ref>
set -euo pipefail

usage() { echo "usage: $0 --base <ref>" >&2; exit 2; }

base=""
while (( $# )); do
  case "$1" in
    --base) base="${2:-}"; shift 2 || usage ;;
    *) usage ;;
  esac
done
[[ -n "$base" ]] || usage
cd "$(git rev-parse --show-toplevel)"
git rev-parse --verify --quiet "$base^{commit}" >/dev/null || { echo "FAILED: unknown base ref '$base'" >&2; exit 2; }

ts_re='(^|[^A-Za-z0-9_$])(describe|it|test|suite|bench)(\.[A-Za-z]+)*\.(skip|only|todo|skipIf|runIf)([^A-Za-z0-9_]|$)|(^|[^A-Za-z0-9_$.])(xit|xdescribe|xtest|fit|fdescribe)[[:space:]]*\('
go_re='(^|[^A-Za-z0-9_])[A-Za-z_][A-Za-z0-9_]*\.(Skip|Skipf|SkipNow)\(|testing\.Short\(\)'
py_re='@pytest\.mark\.(skip|skipif|xfail)([^A-Za-z0-9_]|$)|pytest\.(skip|xfail)\(|@(unittest\.)?(skip|skipIf|skipUnless|expectedFailure)([^A-Za-z0-9_]|$)|\.skipTest\(|^[[:space:]]*#[[:space:]]*(async[[:space:]]+)?def[[:space:]]+test_'
rs_re='#\[[[:space:]]*ignore|^[[:space:]]*//+[[:space:]]*#\[([a-z_]+::)?test'

errors=0
while IFS=$'\t' read -r file line text; do
  case "$file" in
    *.ts|*.tsx|*.mts|*.cts|*.js|*.jsx|*.mjs|*.cjs) re="$ts_re" ;;
    *.go) re="$go_re" ;;
    *.rs) re="$rs_re" ;;
    *.py) re="$py_re" ;;
    *) continue ;;
  esac
  if [[ "$text" =~ $re ]]; then
    echo "  - $file:$line: skipped or focused test: ${text#"${text%%[![:space:]]*}"}" >&2
    errors=$((errors + 1))
  fi
done < <(
  git diff -U0 --no-renames "$base" | awk '
    /^\+\+\+ / { f = substr($0, 7); next }
    /^@@ / { split($3, a, ","); n = substr(a[1], 2) + 0; next }
    /^\+/ { print f "\t" n "\t" substr($0, 2); n++ }
  '
  git ls-files -z --others --exclude-standard | while IFS= read -r -d '' u; do
    awk -v f="$u" '{ print f "\t" FNR "\t" $0 }' "$u"
  done
)

if (( errors > 0 )); then
  echo "check-skipped-tests FAILED: ${errors} problem(s). Remove the skip/focus; a failing test is a finding for the report." >&2
  exit 1
fi
echo "check-skipped-tests OK" >&2
