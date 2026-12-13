# API keys

1. Find where the key is generated, whether it is free and which limits it has. Tell the user; they generate it. Do not create accounts.
2. Ask the user to put it in `.env` at the project root as `<SOURCE>_API_KEY=...`, not in the chat.
3. Write `servers` in `openapi.json`: the key is only sent to those hosts.
4. In `scripts/request.sh` and in examples, write `{<SOURCE>_API_KEY}` where the value goes, for example `--header "Authorization: Bearer {BCRP_API_KEY}"`. The script reads `.env`, checks that git ignores it and redacts the value. Never read or print `.env` yourself.

Without a key, probe what works without it and mark the rest `unverified` with the reason `requires an API key`.
