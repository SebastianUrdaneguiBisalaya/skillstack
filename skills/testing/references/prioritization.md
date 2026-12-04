# Prioritization

Test what can hurt the most if it breaks. Propose, do not test everything.

## High (always propose)
- Money, billing, quotas.
- Authentication, authorization, permissions, sessions.
- Writing, updating or deleting persisted data; migrations.
- Parsing or validating external input (HTTP, files, CLI args, webhooks).
- Security-sensitive code: crypto, tokens, signatures, sanitization.
- Concurrency, retries, idempotency.

## Medium (propose when there is room)
- Business logic with branches or calculations.
- Data transformations and mappings between layers.
- Error handling of calls to other services.

## Low (usually skip, and say why)
- Getters, setters, simple wrappers and pass-through functions.
- Static UI and pure presentation.
- Generated code and third-party code.
- Configuration constants.

## Backend first
Prefer backend and domain logic over UI. Frontend tests cover logic (state, forms, validation) with Happy DOM, not visual layout.

## Long feature
Propose testing on your own when the feature:
- touches at least one high-risk area above, or
- needed 2 or more issues.

## Proposal size
Keep the proposal short: the high items, a few medium ones, and the skipped items with a one-line reason.
