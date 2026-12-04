# Claude Code sandbox setup

With the Bash sandbox enabled, `git push`/`pull`/`fetch` fail (SSH cannot read `~/.ssh/known_hosts`) and `gh` fails (cannot read `~/.config/gh/config.yml`).

Merge this into the project's `.claude/settings.local.json`:

```json
{
  "sandbox": {
    "excludedCommands": [
      "gh *",
      "git push *",
      "git pull *",
      "git fetch *",
      ".claude/skills/github/scripts/create-pr.sh *",
      ".claude/skills/github/scripts/create-issue.sh *"
    ]
  },
  "permissions": {
    "allow": [
      "Bash(gh *)",
      "Bash(git push *)",
      "Bash(git pull *)",
      "Bash(git fetch *)",
      "Bash(.claude/skills/github/scripts/create-pr.sh *)",
      "Bash(.claude/skills/github/scripts/create-issue.sh *)"
    ],
    "deny": [
      "Bash(gh pr merge *)",
      "Bash(git push --force *)",
      "Bash(git push -f *)",
      "Bash(git push * --force *)",
      "Bash(git push origin main *)"
    ]
  }
}
```

## What it does

- `excludedCommands` runs these network/credential commands outside the sandbox.
- `allow` runs them without a permission prompt.
- `deny` still blocks merging and force pushes in their common forms.

## Limits

- The deny list matches command text, so it is not exhaustive. Other spellings (for example `git push origin HEAD:main`, `--force-with-lease`, or a trailing `-f`) can get through.
- `Bash(gh *)` also allows, unprompted and unsandboxed, commands the skill forbids (for example `gh api` or `gh repo delete`). For a tighter setup, replace it with one entry per command in `allowed-gh-commands.md`.
- The skill's hard rules apply regardless. Branch protection on `main` is the reliable server-side guard.

## Run commands alone

An exclusion applies only when the whole Bash call starts with the pattern. Run each command as its own call from the repo root: no `cd` prefix, chaining, pipes or `git -C`, and scripts by relative path.

The script paths above assume the skill was installed with `--agents claude`.
