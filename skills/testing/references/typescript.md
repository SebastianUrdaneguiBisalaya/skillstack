# TypeScript

## Tooling

Detect first, in this order, and use what you find:
1. `bun.lock` / `bun.lockb` or a `bun test` script: use `bun test`.
2. `vitest` in `package.json`: use Vitest.
3. Another runner already configured (for example Jest): use it, do not migrate.
4. Nothing: propose `bun test` for Bun projects, otherwise Vitest. Ask before installing.

Frontend: Happy DOM, never Playwright or a real browser.
- Vitest: install `happy-dom` and set `environment: 'happy-dom'` in the config, or add `// @vitest-environment happy-dom` at the top of one file.
- Bun: install `@happy-dom/global-registrator`, register it in a preload file and list it under `[test] preload` in `bunfig.toml`.
- Query the DOM by role and text (`@testing-library/dom` works with Happy DOM). Test state, forms and validation, not layout.

## Running

- `bun test --timeout 10000` or `vitest run --testTimeout=10000` (per test, in ms).
- Keep the whole run under 120 seconds; run only the files under test.
- Use `vitest run`, never watch mode.

## Good practices

- Name files `*.test.ts` next to the code, or follow the project's layout.
- One behavior per test, named after the contract: `rejects an expired token`.
- Arrange, act, assert. No logic (loops, ifs) that decides what to assert.
- Mock only the boundaries (network, clock, file system, randomness): `vi.fn`, `vi.spyOn`, `vi.useFakeTimers` in Vitest; `mock` and `spyOn` from `bun:test` in Bun. Restore them after each test.
- Await every promise and assert rejections with `await expect(p).rejects...`. A missing `await` makes a test pass silently.
- No snapshots as the only assertion: they record current output instead of the contract.

## Adversarial techniques

- Type holes at runtime: `undefined`, `null`, `NaN`, `Infinity`, `-0`, wrong types sent through `as any` or JSON.
- Numbers: floating point (`0.1 + 0.2`), values over `Number.MAX_SAFE_INTEGER`, negative and zero amounts.
- Strings: empty, whitespace only, very long, Unicode (emoji, combining marks, right-to-left), `__proto__` and `constructor` as keys.
- Dates: time zones, daylight saving changes, invalid dates, leap days.
- Async: rejected promises, timeouts, calls resolved out of order, the same call fired twice.
- HTTP handlers: missing or extra fields, wrong content type, oversized body, missing or forged auth.
- Property tests with `fast-check` only if the project has it or the user approves installing it.

## Forbidden

`.skip`, `.only`, `.todo`, `xit`, `xdescribe`, `test.skipIf` added by the tester.
