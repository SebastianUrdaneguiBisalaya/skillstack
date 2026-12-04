# Go

## Tooling

Use the native `testing` package. If the project already uses a helper library (for example `testify`), keep using it; do not add one without asking.

- HTTP: `net/http/httptest` (`httptest.NewRecorder`, `httptest.NewServer`).
- Fuzzing: native, `func FuzzX(f *testing.F)`.

## Running

- `go test ./<pkg>/... -timeout 120s`. The flag makes the run fail when it exceeds the limit.
- Add `-race` when the code under test uses goroutines or shared state.
- Fuzzing: `go test ./<pkg> -run '^$' -fuzz '^FuzzX$' -fuzztime 30s`. It fuzzes one package and one target at a time.
- `-count=1` to avoid cached results.

## Good practices

- Files `*_test.go`. Prefer black-box tests in `package <name>_test`: they only see the exported API, which fits the contract-first approach.
- Table-driven tests with `t.Run(tc.name, ...)`, one row per case from the contract.
- `t.Helper()` in helpers, `t.Cleanup()` for teardown, `t.TempDir()` for files.
- `t.Parallel()` only when tests share no state.
- Compare errors with `errors.Is` / `errors.As`, not by message text.
- Inject the clock and randomness through interfaces instead of using `time.Now` directly in assertions.
- Use `t.Fatalf` when the test cannot continue, `t.Errorf` to report and keep going.

## Adversarial techniques

- Zero values: `nil` slices, maps, pointers and interfaces; empty structs.
- Integers: overflow and underflow (Go wraps silently), division by zero, negative lengths.
- Strings and bytes: invalid UTF-8, very long input, empty input.
- Concurrency: the same function called from many goroutines, run with `-race`; cancelled and expired `context.Context`.
- Errors: dependencies that return an error, a partial result, or block until the context ends.
- Resources: unclosed bodies and files, goroutines that never exit.
- Fuzz targets for parsers and decoders, with seed inputs from the contract (`f.Add`).

## Forbidden

`t.Skip`, `t.Skipf`, `t.SkipNow` and `testing.Short()` guards added by the tester.
