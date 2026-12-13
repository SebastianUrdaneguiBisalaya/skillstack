#!/usr/bin/env bash
# Fails if the output of a source holds keys, tokens, cookies or personal data.
# It never prints the value, only the file and line.
# It cannot detect names or addresses: review those yourself.
# Usage: check-sensitive.sh api-discovery/<source>
set -euo pipefail

d="${1:-}"; d="${d%/}"
[[ -n "$d" && -d "$d" ]] || { echo "usage: $0 api-discovery/<source>" >&2; exit 2; }

errors=0
report() { # report <reason> <grep -n output>
  local line
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    echo "  - $(printf '%s' "$line" | cut -d: -f1,2): $1" >&2
    errors=$((errors + 1))
  done <<<"$2"
}
scan() { grep -rnIiE --exclude=.requests -e "$1" "$d" || true; }

report "JWT" "$(scan 'eyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]+')"
report "bearer token" "$(scan 'bearer [A-Za-z0-9._~+/=-]{16,}')"
report "credential in a URL; use {NAME_API_KEY} or <redacted>" \
  "$(scan '[?&](api_?-?key|access_?token|token|secret|password|client_secret)=[^&"<{[:space:]]{8,}')"
report "credential value; use <redacted>" \
  "$(scan '"(api_?-?key|access_?token|refresh_?token|token|secret|password|client_secret)"[[:space:]]*:[[:space:]]*"[^"<{]{8,}"')"
report "authorization or cookie header; use <redacted>" \
  "$(scan '"(authorization|cookie|set-cookie|x-api-key)"[[:space:]]*:[[:space:]]*"[^"<{]+"')"
report "personal data; replace digits with zeros" \
  "$(scan '"(dni|phone|telefono|celular|passport|pasaporte)"[[:space:]]*:[[:space:]]*"?[+0 ()-]*[1-9]')"
report "email; use @example.com" \
  "$(grep -rnIoE --exclude=.requests '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' "$d" \
     | grep -viE '@([a-z0-9-]+\.)*example\.(com|org|net)$|\.(png|jpe?g|svg|webp|gif)$' || true)"

if [[ -f .env ]]; then
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ "$line" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] || continue
    value="${line#*=}"; value="${value#[\"\']}"; value="${value%[\"\']}"
    (( ${#value} >= 8 )) || continue
    report "value of ${line%%=*} from .env" \
      "$(grep -rnIF -f <(printf '%s\n' "$value") "$d" || true)"
  done < .env
fi

if (( errors > 0 )); then
  echo "check-sensitive FAILED: ${errors} finding(s)." >&2
  exit 1
fi
echo "check-sensitive OK" >&2
