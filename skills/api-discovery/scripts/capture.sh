#!/usr/bin/env bash
# Opens a page with Playwright and prints the data requests it makes, without values
# of cookies, tokens or response bodies. Requests other than GET/HEAD are blocked.
# Usage: capture.sh --url <url> [--actions <file.json>] [--wait <seconds>]
#          [--approved-post <full url>]...
# Exit: 0 done, 1 failed or Playwright missing, 2 usage, 3 captcha, login or 429.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v node >/dev/null 2>&1 || ! node -e '
  require("node:module").createRequire(process.cwd() + "/package.json").resolve("playwright")' 2>/dev/null; then
  cat >&2 <<'EOF'
FAILED: Playwright is not installed in this project.
It is optional. Ask the user before installing it, then run in the project root:
  npm install --save-dev playwright
  npx playwright install chromium
EOF
  exit 1
fi

exec node "$here/capture.mjs" "$@"
