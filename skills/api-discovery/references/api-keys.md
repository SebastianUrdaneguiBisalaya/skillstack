# API keys

1. Find where the key is generated, whether it is free and which limits it has. Tell the user; they generate it. Do not create accounts.
2. Ask the user to put it in `.env` at the project root as `<SOURCE>_API_KEY=...`, not in the chat.
3. Before using it, run `git check-ignore -q .env`. If it fails, add `.env` to `.gitignore`.
4. Load it in the same command that uses it (`set -a; . ./.env; set +a`) and reference the variable. Never print it, and do not use `curl -v`.
5. In every output write `<SOURCE>_API_KEY`, never the value.

Without a key, probe what works without it and mark the rest `unverified` with the reason `requires an API key`.
