#!/usr/bin/env bash
# Validates the output of a source against the api-discovery templates.
# Usage: validate-output.sh api-discovery/<source>
set -euo pipefail

d="${1:-}"; d="${d%/}"
[[ -n "$d" && -d "$d" ]] || { echo "usage: $0 api-discovery/<source>" >&2; exit 2; }

errors=0
err() { echo "  - $1" >&2; errors=$((errors + 1)); }
section() { awk -v n="$1" '/^## / { on = (substr($0, 4) == n); next } on' "$d/README.md"; }

for f in openapi.json README.md probes.md; do
  [[ -f "$d/$f" ]] || err "missing $f"
done
(( errors == 0 )) || { echo "validate-output FAILED." >&2; exit 1; }

placeholders='<(source|url|base URL|YYYY-MM-DD[^>]*|path|/path|name|type|operationId|verbNoun|one line|One line[^>]*|code|GET url|GET /path|only when unverified|verified [^>]*)>'
for f in openapi.json README.md probes.md; do
  if grep -qE "$placeholders" "$d/$f"; then err "$f: template placeholders left"; fi
done

# ---------- openapi.json ----------
if ! jq empty "$d/openapi.json" 2>/dev/null; then
  err "openapi.json is not valid JSON"
else
  while IFS= read -r msg; do [[ -z "$msg" ]] || err "openapi.json: $msg"; done < <(jq -r '
    def check(what):
      if (."x-status" != "verified" and ."x-status" != "unverified")
      then "\(what): x-status must be verified or unverified"
      elif (."x-status" == "unverified" and ((."x-unverified-reason" // "") == ""))
      then "\(what): unverified needs x-unverified-reason"
      else empty end;
    (if (.servers // [] | length) == 0 then "missing servers" else empty end),
    ( .paths // {} | to_entries[] | .key as $p | .value | to_entries[]
      | select(.key | IN("get","head","post","put","patch","delete"))
      | "\(.key | ascii_upcase) \($p)" as $op
      | .key as $m | .value
      | (if (.operationId // "") == "" then "\($op): missing operationId" else empty end),
        check($op),
        (if ($m | IN("put","patch","delete")) and ."x-status" == "verified"
         then "\($op): write operations are never executed, mark it unverified" else empty end) ),
    ( .. | objects | select(has("in") and has("name")) | check("parameter \(.name)") ),
    ( .components.securitySchemes // {} | to_entries[] | .key as $k | .value | check("auth \($k)") )
  ' "$d/openapi.json")

  while IFS= read -r op; do
    [[ -n "$op" ]] || continue
    ex="$d/examples/$op.json"
    if [[ ! -f "$ex" ]]; then err "verified operation '$op' has no examples/$op.json"; fi
  done < <(jq -r '.paths // {} | .[] | .[] | objects | select(."x-status" == "verified") | .operationId // empty' "$d/openapi.json")
fi

for ex in "$d"/examples/*.json; do
  [[ -e "$ex" ]] || continue
  jq -e --arg id "$(basename "$ex" .json)" \
    '.operationId == $id and (.request.method and .request.url) and (.response.status | type == "number")' \
    "$ex" >/dev/null 2>&1 || err "examples/${ex##*/}: invalid JSON, or wrong operationId, request or response.status"
done

# ---------- README.md ----------
for s in Authentication Endpoints Limits "Terms of use" "Differences from the documentation" Pending; do
  [[ -n "$(section "$s" | grep -vE '^[[:space:]]*$' || true)" ]] || err "README.md: section '## $s' is missing or empty"
done
for s in "- Base URL:" "- Kind:" "- Source:" "- Checked:"; do
  grep -qF -- "$s" "$d/README.md" || err "README.md: missing '$s'"
done
bad="$(section Endpoints | grep -E '^\|' | tail -n +3 | awk -F'|' '{ s = $4; gsub(/^ +| +$/, "", s); if (s != "verified" && s !~ /^unverified: ./) print }')"
[[ -z "$bad" ]] || err "README.md: every endpoint status must be 'verified' or 'unverified: reason'"

# ---------- probes.md ----------
grep -qE '^\| *[0-9]+ *\|' "$d/probes.md" || err "probes.md: no requests recorded"

if (( errors > 0 )); then
  echo "validate-output FAILED: ${errors} problem(s)." >&2
  exit 1
fi
echo "validate-output OK" >&2
