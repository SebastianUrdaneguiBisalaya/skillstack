---
name: testing
description: Propose and run adversarial tests from an isolated context (TypeScript, Go, Rust, Python), writing versioned reports to testing/. Use when the user asks for tests, or to propose tests after a long feature and wait for the user to confirm.
---

# Adversarial testing

The agent that wrote the code tends to fit the tests to it. This skill tests from a fresh context that only knows the contract, and whose goal is to make the code fail.

## When to use

- The user asks for tests.
- You detect a **long feature**: it touches high-risk logic or needed 2 or more issues (see `references/prioritization.md`). Then only **propose** tests; do nothing until the user confirms.

## Workflow

1. **Prioritize.** List the candidate functions and classify them as high, medium or low with `references/prioritization.md`. Do not test everything. Show the proposal in the chat (format below) and **wait for confirmation**. Write nothing before that.
2. **Write the contract** with `templates/contract.md`, only from what the user stated, the issue and the public signatures. No implementation details, no current outputs copied as expected values. If something is ambiguous, ask the user.
3. **Isolate.** Commit or stash the feature work first, then note the current commit as the base (`git rev-parse HEAD`). Start a new context with no conversation history (a subagent; with Claude, use `model: sonnet`, without changing the session model) and give it only: the contract, the paths of the code under test, and this skill. If the agent cannot start subagents, save the contract to a temporary file and ask the user to open a new session with it.
4. **Attack.** The tester writes its cases from the contract **before** reading the implementation, then tries to make the code fail: boundaries, invalid and malicious input, empty and huge values, error paths of dependencies, concurrency and ordering, repeated calls. When it finishes, both guards must pass:
   - `scripts/check-changed-files.sh --base <base>`: only tests and reports changed. Add `--allow <path>` only for files the user approved (for example `package.json`).
   - `scripts/check-skipped-tests.sh --base <base>`: no skipped or focused tests were added.
5. **Run** the tests only through `scripts/run-tests.sh -- <test command>`, which stops the run after 120 seconds (exit code 124).
6. **Report.** Write `testing/YYYY-MM-DD-<slug>.md` at the project root from `templates/report.md` (add `-2`, `-3` if the name exists) and add one row to `testing/README.md` following `templates/testing-index.md`. `scripts/validate-report.sh testing/<file>.md` must pass. Answer in the chat only with the summary (format below).
7. **Bugs.** Report them and ask whether to create an issue to fix them. Do not fix the code and do not create the issue without a yes. If the `github` skill is installed, create it with that skill.

## Limits

- At most **2 tester rounds**. Round 2 only covers cases derived from round 1 findings.
- At most **10 cases per function**.
- **120 seconds** per test run. A timeout is a finding, not a reason to retry.
- When a limit is reached, stop and list what was not tested in the report.

## Tooling

Use what the project already has. Installing a dependency requires the user's approval.

- TypeScript: `bun test` in Bun projects, otherwise Vitest. Frontend tests use Happy DOM, never Playwright. See `references/typescript.md`.
- Go: the native `testing` package. See `references/go.md`.
- Rust: the native `cargo test`. See `references/rust.md`.
- Python: pytest. See `references/python.md`.

Read only the reference for the project's language, before writing tests.

## Scripts

Run them from the project root, by the skill's relative path (for example `.claude/skills/testing/scripts/run-tests.sh -- bun test`), each as its own command. Fix every error they print before going on; never edit them to make a check pass.

## Hard rules

- The tester changes **only test files**, never production code.
- NEVER weaken, delete, skip or focus a test (`.skip`, `.only`, `t.Skip`, `#[ignore]`, `pytest.mark.skip`) to make it pass. A failing test is a finding.
- Expected values come from the contract, never from what the code returns today.
- Reports are versioned in git (never in `.gitignore`), one file per run. Never overwrite or edit a past report.
- Do not reread the whole history: read the index `testing/README.md` and open only the relevant reports.
- No secrets, tokens or real personal data in reports, contracts or fixtures.
- The chat answer is short. Details go in the report.

## Chat formats

Proposal:

```
Testing proposal: <feature>
High:   <function> - <why>
Medium: <function> - <why>
Skip:   <function> - <why>
Which ones should I test?
```

Summary:

```
Testing done: <n> cases, <p> pass, <b> bugs (<h> high, <m> medium, <l> low).
Report: testing/<file>.md
Create an issue to fix the bugs?
```

Omit the last line when there are no bugs.
