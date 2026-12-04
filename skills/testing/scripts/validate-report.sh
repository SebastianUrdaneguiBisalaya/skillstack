#!/usr/bin/env bash
# Validates a testing report against templates/report.md and checks that it
# is listed in testing/README.md.
# Usage: validate-report.sh testing/YYYY-MM-DD-<slug>.md
set -euo pipefail

f="${1:-}"
[[ -n "$f" && -f "$f" ]] || { echo "usage: $0 testing/YYYY-MM-DD-<slug>.md" >&2; exit 2; }

errors=0
err() { echo "  - $1" >&2; errors=$((errors + 1)); }

# Prints the content of a "## <name>" section (without the heading).
section() {
  awk -v n="$1" '
    /^## / { on = (tolower(substr($0, 4)) == tolower(n)); next }
    on { print }
  ' "$f"
}

echo "report validation: $f" >&2

name="${f##*/}"
dir="$(dirname "$f")"
[[ "${dir##*/}" == "testing" ]] || err "reports live in the testing/ folder at the project root"
[[ "$name" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2})-[a-z0-9]+(-[a-z0-9]+)*\.md$ ]] \
  || err "file name must be YYYY-MM-DD-<slug>.md (lowercase kebab-case slug)"
file_date="${BASH_REMATCH[1]:-}"

head -1 "$f" | grep -qE '^# Testing report: [^<[:space:]]' || err "first line must be '# Testing report: <feature>'"

for s in "Run" "Scope and contract" "Cases" "Bugs" "Not tested" "Issue"; do
  if ! grep -qiE "^## ${s}[[:space:]]*$" "$f"; then
    err "missing section '## ${s}'"; continue
  fi
  body="$(section "$s" | grep -vE '^[[:space:]]*$' || true)"
  [[ -n "$body" ]] || err "section '${s}' is empty"
done

run="$(section "Run")"
date="$(printf '%s\n' "$run" | sed -n 's/^- Date:[[:space:]]*//p' | head -1)"
[[ "$date" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || err "Run: '- Date: YYYY-MM-DD' is required"
[[ -z "$file_date" || -z "$date" || "$date" == "$file_date" ]] || err "Run: date $date does not match the file name ($file_date)"
printf '%s\n' "$run" | grep -qE '^- Branch:[[:space:]]*[^[:space:]]' || err "Run: '- Branch:' is required"
printf '%s\n' "$run" | grep -qE '^- Commit:[[:space:]]*[0-9a-f]{7,40}[[:space:]]*$' || err "Run: '- Commit:' must be a commit sha"
printf '%s\n' "$run" | grep -qE '^- Rounds:[[:space:]]*[12][[:space:]]*$' || err "Run: '- Rounds:' must be 1 or 2"

rows="$(section "Cases" | grep -E '^\|' | grep -vE '^\|[[:space:]-]*\|' | tail -n +2 || true)"
[[ -n "$rows" ]] || err "Cases: the table needs at least one case row"
while IFS= read -r r; do
  [[ -n "$r" ]] || continue
  result="$(printf '%s\n' "$r" | awk -F'|' '{ gsub(/^[[:space:]]+|[[:space:]]+$/, "", $(NF-1)); print tolower($(NF-1)) }')"
  [[ "$result" =~ ^(pass|fail|timeout)$ ]] || err "Cases: result must be pass, fail or timeout (row: $r)"
done <<<"$rows"

bugs="$(section "Bugs")"
if ! printf '%s\n' "$bugs" | grep -qiE '^[[:space:]]*None\.?[[:space:]]*$'; then
  printf '%s\n' "$bugs" | grep -qE '^### ' || err "Bugs: write 'None' or one '### B<n>: title' block per bug"
  bad="$(printf '%s\n' "$bugs" | awk '
    function check() {
      if (title == "") return
      if (!sev) print title ": needs \"- Severity: high|medium|low\""
      if (!steps) print title ": needs \"- Steps to reproduce:\""
      if (!expd) print title ": needs \"- Expected:\""
      if (!act) print title ": needs \"- Actual:\""
    }
    /^### / { check(); title = substr($0, 5); sev = steps = expd = act = 0; next }
    /^- Severity:[[:space:]]*(high|medium|low)[[:space:]]*$/ { sev = 1 }
    /^- Steps to reproduce:[[:space:]]*[^[:space:]]/ { steps = 1 }
    /^- Expected:[[:space:]]*[^[:space:]]/ { expd = 1 }
    /^- Actual:[[:space:]]*[^[:space:]]/ { act = 1 }
    END { check() }
  ')"
  while IFS= read -r b; do [[ -n "$b" ]] && err "Bugs: $b"; done <<<"$bad"
fi

section "Issue" | grep -qE '(^[[:space:]]*None\.?[[:space:]]*$|#[0-9]+|https?://)' \
  || err "Issue: write 'None', '#<number>' or the issue URL"

grep -qE '<!--|<feature>' "$f" && err "template placeholders or comments left in the report"
grep -qE 'AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{20,}|sk-[A-Za-z0-9_-]{20,}|xox[abpr]-|-----BEGIN [A-Z ]*PRIVATE KEY|eyJ[A-Za-z0-9_-]{10,}\.eyJ' "$f" \
  && err "possible secret or token in the report; replace it with a placeholder"

index="$dir/README.md"
if [[ ! -f "$index" ]]; then
  err "missing index $index; create it from templates/testing-index.md"
elif ! grep -qF "$name" "$index"; then
  err "the report is not listed in $index; add a row following templates/testing-index.md"
fi

if (( errors > 0 )); then
  echo "FAILED: ${errors} problem(s). Fix them using templates/report.md." >&2
  exit 1
fi
echo "OK" >&2
