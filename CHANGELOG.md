# Changelog

All notable changes are documented here. Format based on [Keep a Changelog](https://keepachangelog.com/); versions are git tags (`vX.Y.Z`).

## [Unreleased]

## [0.9.0] - 2026-12-14

### Added
- `pdf-to-markdown` skill: workflow to convert digital and scanned PDFs into one Markdown file each, with fidelity rules, a transcription guide and an output template.
- `pdf-to-markdown` skill: Python scripts that classify every page, extract digital text and render the pages to be read as images.
- `pdf-to-markdown` skill: completeness validator and a conversion report with statistics and everything not detected.

## [0.8.0] - 2026-12-13

### Added
- `api-discovery` skill: workflow to turn API docs or an undocumented site into specs where every item is verified or unverified, with discovery, probing and API key guides and output templates.
- `api-discovery` skill: scripts that enforce safe requests, detect secrets and personal data, validate the output and replay the examples against the spec.
- `api-discovery` skill: optional network capture with Playwright for sites without documentation.

## [0.7.0] - 2026-12-05

### Changed
- With Claude, skills delegate to subagents with a specific model: `github` (issues, commits, pull requests) to Haiku; `testing` (tester) and `planning` (ideas) to Sonnet.

## [0.6.0] - 2026-12-04

### Added
- `planning` skill: idea to plan workflow with questionnaire, research, verdict, minimal product and issues, and idea, questionnaire, research and plan templates.
- `planning` skill: research guide (limits, sources and dates, no web search, cleanup) and analysis guide (added value, product-market fit hypotheses, verdict, minimal product).
- `planning` skill: `validate-plan.sh` checks the folder, documents, sourced research, the 5 product limit, the verdict, the minimal product and the issue list.

## [0.5.0] - 2026-12-04

### Added
- `testing` skill: Python support: `references/python.md` (pytest by default) and Python in the guard scripts.

### Changed
- `github` skill: for an approved issue, commit, push the branch and open the PR without asking. Merging stays with the user.

## [0.4.0] - 2026-12-04

### Added
- `testing` skill: adversarial testing workflow with prioritization, isolated context, limits, and contract, report and index templates.
- `testing` skill: TypeScript, Go and Rust references with tooling, good practices and adversarial techniques.
- `testing` skill: guard scripts `check-changed-files.sh`, `check-skipped-tests.sh`, `run-tests.sh` (120 s limit) and `validate-report.sh`.

## [0.3.1] - 2026-12-04

### Fixed
- `github` skill: the sandbox setup allows only the listed `gh` commands instead of `gh *`.

## [0.3.0] - 2026-12-04

### Added
- `github` skill: Claude Code sandbox support (hard rule in `SKILL.md`, `references/sandbox-setup.md`, hint in `create-pr.sh` / `create-issue.sh`).

### Changed
- `github` skill: update `main` with `git pull origin main`.

## [0.2.0] - 2026-11-21

### Added
- `github` skill: allow `gh issue comment`, `gh pr diff`, `gh pr comment`, and `gh pr edit`.

## [0.1.0] - 2026-11-21

### Added
- `github` skill: task sizing, issue and PR templates, commit conventions, allowed `gh` commands, and validation/guard/create scripts.
- `install.sh`: skill and agent selection, `.agents` install with symlinks for `.claude`, `.codex`, `.cursor`, `.gemini`, `--global`, `--target`, `--uninstall`.
- Install without cloning (`curl | bash`), defaulting to the latest tag, with `--version`.
- Git hooks (`commit-msg`, `pre-push`) and `scripts/validate-skills.sh`.
- README, CONTRIBUTING, SECURITY.
