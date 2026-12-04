# Rust

## Tooling

Use the native `cargo test`. If the project already uses `cargo nextest`, `proptest` or `tokio::test`, keep using them; do not add a crate without asking.

- Property tests: `proptest` as a dev-dependency, only if present or approved.
- Fuzzing with `cargo fuzz` needs nightly; propose it only for parsers and only with approval.

## Running

- `cargo test <filter>` to run only the tests under test.
- `cargo test` has no timeout of its own: keep the whole run under 120 seconds with an external limit. With nextest, a `slow-timeout` setting can end slow tests.
- `cargo test -- --test-threads=1` when tests share global state.

## Where tests go

- Prefer integration tests in `tests/*.rs`: they only see the crate's public API, which fits the contract-first approach.
- Unit tests live in the same file as the code, inside `#[cfg(test)] mod tests`. The tester may only change that module, never the code around it.

## Good practices

- One behavior per test, named after the contract: `rejects_expired_token`.
- Return `Result<(), E>` from tests to use `?` instead of `unwrap()` chains.
- Match error variants (`matches!(err, MyError::Expired)`), not messages.
- `#[should_panic(expected = "...")]` only when the contract says it panics; prefer `Result` errors.
- Async tests with the runtime the project already uses (`#[tokio::test]`).
- Inject the clock and randomness through traits or parameters.

## Adversarial techniques

- Integers: overflow panics in debug builds and wraps in release; check the `checked_*` / `saturating_*` behavior the contract expects. Division by zero.
- Strings: slicing in the middle of a multi-byte character panics; use emoji and combining marks. Empty and very long input.
- `Option` / `Result`: inputs that make the code hit an `unwrap()` or `expect()`.
- Collections: empty, one element, indexes at the boundaries.
- Concurrency: shared state behind `Mutex` / `Arc` from several threads; a panic while a lock is held.
- Serialization: missing fields, unknown fields, wrong types with `serde`.
- `unsafe` blocks: always high priority.

## Forbidden

`#[ignore]` and commenting out `#[test]` added by the tester.
