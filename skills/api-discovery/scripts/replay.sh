#!/usr/bin/env bash
# Replays the examples of a source and reports how the live responses differ from
# openapi.json. POST examples are skipped unless --approved-post is given.
# Usage: replay.sh api-discovery/<source> [--approved-post]
# Exit: 0 no differences, 1 differences or failures, 2 usage, 3 rate limited.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
d="${1:-}"; d="${d%/}"
post=""
[[ "${2:-}" != "--approved-post" ]] || post="--approved-post"
[[ -n "$d" && -f "$d/openapi.json" ]] || { echo "usage: $0 api-discovery/<source> [--approved-post]" >&2; exit 2; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
diffs=0; ran=0; skipped=0
report() { echo "  - [$1] $2"; diffs=$((diffs + 1)); }

for ex in "$d"/examples/*.json; do
  [[ -e "$ex" ]] || continue
  op="$(basename "$ex" .json)"
  method="$(jq -r '.request.method' "$ex")"
  if [[ "$method" == POST && -z "$post" ]]; then skipped=$((skipped + 1)); continue; fi

  args=(--dir "$d" --method "$method" --url "$(jq -r '.request.url' "$ex")" --body-file "$tmp/body")
  while IFS= read -r h; do
    [[ -z "$h" ]] || args+=(--header "$h")
  done < <(jq -r '.request.headers // {} | to_entries[] | "\(.key): \(.value)"' "$ex")
  if [[ "$method" == POST ]]; then
    args+=(--approved-post --data "$(jq -r '.request.body // "" | if type == "string" then . else tojson end' "$ex")")
  fi

  rc=0; : > "$tmp/body"
  "$here/request.sh" "${args[@]}" > "$tmp/out" 2> "$tmp/err" || rc=$?
  if (( rc == 3 )); then cat "$tmp/err" >&2; exit 3; fi
  if (( rc != 0 )); then report "$op" "request failed: $(head -1 "$tmp/err")"; continue; fi
  ran=$((ran + 1))
  code="$(head -1 "$tmp/out")"; code="${code#HTTP }"
  [[ "$code" == "$(jq -r '.response.status' "$ex")" ]] || report "$op" "status $code, the example has $(jq -r '.response.status' "$ex")"

  schema="$(jq -c --arg id "$op" --arg code "$code" '
    [.paths[][] | objects | select(.operationId == $id)][0] as $o
    | if $o == null then "no-operation"
      else ($o.responses[$code] // $o.responses[($code[0:1] + "XX")] // $o.responses.default) as $r
      | if $r == null then "no-status" else ($r.content["application/json"].schema // null) end
      end' "$d/openapi.json")"
  case "$schema" in
    '"no-operation"') report "$op" "not in openapi.json"; continue ;;
    '"no-status"') report "$op" "status $code is not in openapi.json"; continue ;;
    null) continue ;;
  esac
  [[ "$method" != HEAD ]] || continue
  if ! jq empty "$tmp/body" 2>/dev/null; then report "$op" "response is not JSON"; continue; fi

  while IFS= read -r msg; do
    [[ -z "$msg" ]] || report "$op" "$msg"
  done < <(jq -r --argjson schema "$schema" --slurpfile spec "$d/openapi.json" '
    def deref: if type == "object" and has("$ref")
      then (."$ref" | ltrimstr("#/") | split("/")) as $p | ($spec[0] | getpath($p)) | deref
      else . end;
    def kind: if type == "number" then (if . == floor then "integer" else "number" end) else type end;
    def walkit($s; $at):
      . as $v | ($s | deref) as $s
      | if ($s | type) != "object" then empty
        elif ($s | has("oneOf") or has("anyOf") or has("allOf"))
        then "\($at): oneOf/anyOf/allOf is not checked"
        else
          ([$s.type] | flatten | map(select(. != null))
            + (if $s.nullable == true then ["null"] else [] end)) as $types
          | ($v | kind) as $k
          | if ($types | length) > 0 and ($types | index($k)) == null
               and ($k != "integer" or ($types | index("number")) == null)
            then "\($at): is \($k), the spec says \($types | join(" or "))"
            elif $k == "object" and ($s | has("properties")) then
              ( ($s.required // [])[] as $r | select($v | has($r) | not) | "\($at).\($r): required but missing" ),
              ( $v | keys[] as $key
                | if ($s.properties | has($key)) then ($v[$key] | walkit($s.properties[$key]; "\($at).\($key)"))
                  else "\($at).\($key): not in the spec" end )
            elif $k == "array" and ($s | has("items")) then ($v[] | walkit($s.items; "\($at)[]"))
            else empty end
        end;
    [walkit($schema; "body")] | unique[]
  ' "$tmp/body")
done

echo "replayed $ran, skipped $skipped POST, $diffs difference(s)" >&2
(( diffs == 0 ))
