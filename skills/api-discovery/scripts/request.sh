#!/usr/bin/env bash
# Sends one request under the api-discovery rules and prints the redacted response.
# Usage: request.sh --dir api-discovery/<source> --url <url> [--method GET|HEAD|POST]
#          [--header "Name: value"]... [--data <body>] [--body-file <file>]
#          [--approved-post] [--max <n>] [--resume]
# Write keys as {NAME_API_KEY}: the value is read from the environment or ./.env and
# is only sent over https to a host listed in openapi.json "servers".
# Exit: 0 response received, 1 request failed, 2 refused, 3 rate limited.
set -euo pipefail
shopt -u patsub_replacement 2>/dev/null || true

refuse() { echo "REFUSED: $1" >&2; exit 2; }

dir=""; url=""; method="GET"; data=""; body_file=""; approved=0; max=100; resume=0
headers=""
while (( $# )); do
  case "$1" in
    --dir) dir="${2:-}"; shift 2 ;;
    --url) url="${2:-}"; shift 2 ;;
    --method) method="${2:-}"; shift 2 ;;
    --header)
      [[ "${2:-}" =~ ^[A-Za-z0-9-]+: ]] || refuse "a header must be 'Name: value'"
      [[ ! "${2:-}" =~ [[:cntrl:]] ]] || refuse "control characters in a header"
      headers="${headers}${2}"$'\n'; shift 2 ;;
    --data) data="${2:-}"; shift 2 ;;
    --body-file) body_file="${2:-}"; shift 2 ;;
    --approved-post) approved=1; shift ;;
    --max) max="${2:-}"; shift 2 ;;
    --resume) resume=1; shift ;;
    *) refuse "unknown argument '$1' (see the usage at the top of the script)" ;;
  esac
done

dir="${dir%/}"
[[ "$dir" =~ (^|/)api-discovery/[a-z0-9]+(-[a-z0-9]+)*$ ]] || refuse "--dir must be api-discovery/<source> (kebab-case)"
[[ "$url" =~ ^https?:// ]] || refuse "--url must start with http:// or https://"
[[ ! "$url$data" =~ [[:cntrl:]] ]] || refuse "control characters in --url or --data"
[[ "$max" =~ ^[0-9]+$ ]] || refuse "--max must be a number"
case "$method" in
  GET|HEAD) [[ -z "$data" ]] || refuse "--data is only allowed with POST" ;;
  POST) (( approved )) || refuse "POST needs the user's approval; only for queries, then add --approved-post" ;;
  *) refuse "$method is never allowed: it can change or delete data" ;;
esac
if printf '%s\n%s\n%s' "$url" "$headers" "$data" | grep -qiE '(^x-(http-)?method(-override)?:|[?&]_method=|^_method=)'; then
  refuse "method override is not allowed"
fi
host="${url#*://}"; host="${host%%[/?#]*}"
[[ "$host" != *@* ]] || refuse "credentials in the URL are not allowed"

# ---------- keys ----------
secrets=""
for name in $(printf '%s\n%s\n%s' "$url" "$headers" "$data" | grep -oE '\{[A-Z][A-Z0-9_]*_API_KEY\}' | tr -d '{}' | sort -u || true); do
  [[ "$url" == https://* ]] || refuse "a key is only sent over https"
  allowed="$(jq -r '.servers[]?.url // empty' "$dir/openapi.json" 2>/dev/null | sed -E 's#^https?://##; s#[/?].*$##' || true)"
  printf '%s\n' "$allowed" | grep -qxF "$host" || refuse "$host is not in \"servers\" of $dir/openapi.json; a key is only sent to the source's own hosts"
  value="$(printenv "$name" || true)"
  if [[ -z "$value" && -f .env ]]; then
    if git rev-parse --git-dir >/dev/null 2>&1; then
      git check-ignore -q .env || refuse ".env is not ignored by git; add it to .gitignore"
    fi
    value="$(sed -n "s/^${name}=//p" .env | head -1 | sed -E "s/^\"(.*)\"$/\1/; s/^'(.*)'$/\1/")"
  fi
  [[ -n "$value" ]] || refuse "$name is not set; ask the user to add it to .env"
  ph="{$name}"
  url=${url//"$ph"/$value}; headers=${headers//"$ph"/$value}; data=${data//"$ph"/$value}
  secrets="${secrets}${value}"$'\n'
done

# ---------- limits ----------
mkdir -p "$dir"
state="$dir/.requests"
[[ -f "$dir/.gitignore" ]] || printf '.requests\n' > "$dir/.gitignore"
count=0; last=0; limited=0
[[ ! -f "$state" ]] || read -r count last limited < "$state"
(( resume )) && limited=0
(( ! limited )) || { echo "REFUSED: the source answered 429; ask the user before adding --resume" >&2; exit 3; }
(( count < max )) || refuse "limit of $max requests reached; ask the user before raising --max"
(( $(date +%s) > last )) || sleep 1

# ---------- request ----------
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
quote() { local s="$1"; s=${s//\\/\\\\}; s=${s//\"/\\\"}; printf '"%s"' "$s"; }
config() {
  printf 'url = %s\n' "$(quote "$url")"
  [[ "$method" != HEAD ]] || printf 'head\n'
  printf '%s' "$headers" | while IFS= read -r h; do printf 'header = %s\n' "$(quote "$h")"; done
  [[ "$method" != POST ]] || printf 'data-raw = %s\n' "$(quote "$data")"
}
# Redirects are not followed, so headers never reach another host.
rc=0
code="$(config | curl -q -sS --globoff --proto '=http,https' --max-time 30 \
  -D "$tmp/headers" -o "$tmp/body" -w '%{http_code}' -K - 2>"$tmp/error")" || rc=$?
[[ "$code" != 429 ]] || limited=1
printf '%s %s %s\n' "$((count + 1))" "$(date +%s)" "$limited" > "$state"

redact() {
  SECRETS="$secrets" awk '
    BEGIN { n = split(ENVIRON["SECRETS"], s, "\n") }
    {
      for (i = 1; i <= n; i++) {
        if (s[i] == "") continue
        out = ""
        while ((p = index($0, s[i])) > 0) {
          out = out substr($0, 1, p - 1) "<redacted>"
          $0 = substr($0, p + length(s[i]))
        }
        $0 = out $0
      }
      if (tolower($0) ~ /^(set-cookie|authorization):/) sub(/:.*/, ": <redacted>")
      print
    }' "$1"
}

if (( rc != 0 )); then
  echo "FAILED: curl exit $rc" >&2; redact "$tmp/error" >&2; exit 1
fi
touch "$tmp/body"
[[ -z "$body_file" ]] || redact "$tmp/body" > "$body_file"
echo "HTTP $code"
redact "$tmp/headers" | tr -d '\r' | sed '1{/^HTTP/d;}'
redact "$tmp/body"
echo "request $((count + 1))/$max" >&2
[[ "$code" != 429 ]] || { echo "STOP: rate limited (429)" >&2; exit 3; }
