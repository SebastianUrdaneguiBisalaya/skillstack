#!/usr/bin/env bash
# Validates a plan folder against the planning templates.
# Usage: validate-plan.sh planning/YYYY-MM-DD-<slug>
set -euo pipefail

d="${1:-}"
d="${d%/}"
[[ -n "$d" && -d "$d" ]] || { echo "usage: $0 planning/YYYY-MM-DD-<slug>" >&2; exit 2; }

errors=0
err() { echo "  - $1" >&2; errors=$((errors + 1)); }

# Prints the content of a "## <name>" section of a file (without the heading).
section() {
  awk -v n="$2" '
    /^## / { on = (tolower(substr($0, 4)) == tolower(n)); next }
    on { print }
  ' "$1"
}

# Checks that every listed section exists and is not empty.
need_sections() {
  local f="$1" s body; shift
  for s in "$@"; do
    if ! grep -qiE "^## ${s}[[:space:]]*$" "$f"; then
      err "${f##*/}: missing section '## ${s}'"; continue
    fi
    body="$(section "$f" "$s" | grep -vE '^[[:space:]]*$' || true)"
    [[ -n "$body" ]] || err "${f##*/}: section '${s}' is empty"
  done
}

# Prints the data rows of the first markdown table in the input.
table_rows() { grep -E '^\|' | grep -vE '^\|[[:space:]:-]*\|' | tail -n +2 || true; }

echo "plan validation: $d" >&2

# ---------- folder ----------
parent="$(dirname "$d")"
[[ "${parent##*/}" == "planning" ]] || err "plan folders live in planning/ at the project root"
[[ "${d##*/}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]+(-[a-z0-9]+)*$ ]] \
  || err "folder name must be YYYY-MM-DD-<slug> (lowercase kebab-case slug)"

while IFS= read -r p; do
  [[ -n "$p" ]] || continue
  err "${p#"$d"/}: only markdown documents may stay in the plan folder; delete downloaded or temporary data"
done < <(find "$d" -mindepth 1 \( -type d -o \( -type f ! -name '*.md' \) -o \( ! -type f ! -type d \) \) | sort)

for f in idea.md research.md plan.md; do
  [[ -f "$d/$f" ]] || err "missing $f; create it from templates/$f"
done
for f in "$d"/*.md; do
  [[ -f "$f" ]] || continue
  case "${f##*/}" in
    idea.md|questionnaire.md|research.md|plan.md) ;;
    *) err "${f##*/}: unexpected document; use idea.md, questionnaire.md, research.md and plan.md" ;;
  esac
  grep -qE '<!--|<(name|idea|question|answer|product name|product [0-9]+)>' "$f" \
    && err "${f##*/}: template placeholders or comments left"
done

# ---------- idea.md ----------
f="$d/idea.md"
if [[ -f "$f" ]]; then
  head -1 "$f" | grep -qE '^# Idea: [^[:space:]]' || err "idea.md: first line must be '# Idea: <name>'"
  need_sections "$f" "Description" "Problem" "Target users" "Constraints" "Answers"
fi

# ---------- research.md ----------
f="$d/research.md"
researched=1
if [[ -f "$f" ]]; then
  head -1 "$f" | grep -qE '^# Research: [^[:space:]]' || err "research.md: first line must be '# Research: <idea>'"
  need_sections "$f" "Searches" "Similar products"
  if section "$f" "Similar products" | grep -qF 'Not researched: no web search available'; then
    researched=0
  else
    need_sections "$f" "Feature comparison" "Gaps"
    while IFS= read -r r; do
      [[ -n "$r" ]] || continue
      round="$(printf '%s\n' "$r" | awk -F'|' '{ gsub(/[[:space:]]/, "", $2); print $2 }')"
      [[ "$round" == "1" || "$round" == "2" ]] || err "research.md: Searches round must be 1 or 2 (row: $r)"
    done < <(section "$f" "Searches" | table_rows)
    [[ -n "$(section "$f" "Searches" | table_rows)" ]] || err "research.md: log at least one query in the Searches table"

    bad="$(section "$f" "Similar products" | awk '
      function check() {
        if (prod == "") return
        if (!site) print prod ": needs \"- Website: <URL>\""
        if (!aud) print prod ": needs \"- Audience:\""
        if (!pri) print prod ": needs \"- Pricing:\" (\"Not published\" if not public)"
        if (!feat) print prod ": needs at least one feature under \"- Key features:\""
      }
      function sourced(s) {
        return s ~ /\(source: https?:\/\/[^ ,)]+, checked: [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\)[[:space:]]*$/ || s ~ /Could not verify/
      }
      /^### / { check(); n++; prod = substr($0, 5); site = aud = pri = feat = 0; next }
      prod == "" { next }
      /^- Website:[[:space:]]*https?:\/\// { site = 1; next }
      /^- Audience:/ { aud = 1; if (!sourced($0)) print prod ": Audience needs (source: <URL>, checked: YYYY-MM-DD)"; next }
      /^- Pricing:/ { pri = 1; if (!sourced($0)) print prod ": Pricing needs (source: <URL>, checked: YYYY-MM-DD)"; next }
      /^[[:space:]]+- / { feat = 1; if (!sourced($0)) print prod ": feature \"" $0 "\" needs (source: <URL>, checked: YYYY-MM-DD)"; next }
      END {
        check()
        if (n == 0) print "write one ### block per similar product, or \"Not researched: no web search available in this session\""
        if (n > 5) print n " similar products; the limit is 5"
      }
    ')"
    while IFS= read -r b; do [[ -n "$b" ]] && err "research.md: $b"; done <<<"$bad"
  fi
fi

# ---------- plan.md ----------
f="$d/plan.md"
if [[ -f "$f" ]]; then
  head -1 "$f" | grep -qE '^# Plan: [^[:space:]]' || err "plan.md: first line must be '# Plan: <idea>'"
  need_sections "$f" "Verdict" "Added value" "Product-market fit hypotheses" "Risks and considerations" \
    "Minimal product" "Next stages" "Out of scope" "Issues"

  verdict_line="$(section "$f" "Verdict" | grep -E '^Verdict:' | head -1 || true)"
  verdict="$(printf '%s\n' "$verdict_line" | sed -E 's/^Verdict:[[:space:]]*//; s/[[:space:]]*\(provisional\)[[:space:]]*$//; s/[[:space:]]+$//')"
  case "$verdict" in
    "Build"|"Do not build"|"Change the approach") ;;
    *) err "plan.md: Verdict must be 'Verdict: Build', 'Verdict: Do not build' or 'Verdict: Change the approach'" ;;
  esac
  if (( researched == 0 )) && [[ "$verdict_line" != *"(provisional)"* ]]; then
    err "plan.md: there was no web research, so the verdict must end with '(provisional)'"
  fi
  section "$f" "Verdict" | grep -qE '^- [^[:space:]]' || err "plan.md: list at least one reason under the verdict"

  [[ -n "$(section "$f" "Product-market fit hypotheses" | table_rows)" ]] \
    || err "plan.md: add at least one row to the product-market fit hypotheses table"
  section "$f" "Minimal product" | grep -qE '^Goal:[[:space:]]*[^[:space:]]' || err "plan.md: Minimal product needs 'Goal: <outcome>'"
  section "$f" "Minimal product" | grep -qE '^- [^[:space:]]' || err "plan.md: Minimal product needs at least one feature"

  rows="$(section "$f" "Issues" | table_rows)"
  if [[ -z "$rows" ]]; then
    [[ "$verdict" == "Do not build" ]] || err "plan.md: the Issues table needs at least one row"
  else
    first_stage="$(printf '%s\n' "$rows" | head -1 | awk -F'|' '{ gsub(/^[[:space:]]+|[[:space:]]+$/, "", $3); print $3 }')"
    [[ "$first_stage" == "Minimal product" ]] || err "plan.md: the first issue must belong to the Minimal product stage"
    types="feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert"
    while IFS= read -r r; do
      [[ -n "$r" ]] || continue
      title="$(printf '%s\n' "$r" | awk -F'|' '{ gsub(/^[[:space:]]+|[[:space:]]+$/, "", $4); print $4 }')"
      issue="$(printf '%s\n' "$r" | awk -F'|' '{ gsub(/^[[:space:]]+|[[:space:]]+$/, "", $6); print $6 }')"
      [[ "$title" =~ ^(${types})(\([a-z0-9._/-]+\))?!?:\ [^[:space:]] ]] \
        || err "plan.md: issue title must be 'type(scope): subject' (row: $r)"
      [[ "$issue" == "-" || "$issue" =~ ^#[0-9]+$ ]] || err "plan.md: Issue column must be '-' or '#<number>' (row: $r)"
    done <<<"$rows"
  fi
fi

if (( errors > 0 )); then
  echo "FAILED: ${errors} problem(s). Fix them using the templates in templates/." >&2
  exit 1
fi
echo "OK" >&2
