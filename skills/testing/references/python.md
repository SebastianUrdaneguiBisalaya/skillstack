# Python

## Tooling

Detect first and use what you find:
1. `pytest` in `pyproject.toml`, `requirements*.txt`, `setup.cfg`, `pytest.ini` or a `conftest.py`: use pytest.
2. Only `unittest` tests: keep using `unittest`, do not migrate.
3. Nothing: propose pytest. Ask before installing.

Run through the project's environment manager: `uv run pytest`, `poetry run pytest`, or `python -m pytest` inside the active virtual environment. Never install into the system Python.

- Property tests: `hypothesis`, only if present or approved.
- Async tests: the plugin the project already uses (for example `pytest-asyncio`).

## Running

- `python -m pytest <paths> -q` for only the files under test.
- pytest has no built-in per-test timeout (`pytest-timeout` is a plugin); keep the whole run under 120 seconds with the external limit.
- `unittest`: `python -m unittest discover -s tests`.

## Good practices

- Files `test_*.py` in `tests/` or next to the code, following the project's layout. Shared fixtures go in `conftest.py`.
- Import the code the way a user would (the public module), not private helpers.
- One behavior per test, named after the contract: `test_rejects_expired_token`.
- `@pytest.mark.parametrize` for one row per case from the contract.
- `pytest.raises(ExpectedError, match=...)` for errors; assert the exception type, not only its message.
- `tmp_path` for files, `monkeypatch` for environment variables and attributes.
- Mock only the boundaries (network, clock, file system, randomness) with `unittest.mock`, using `autospec=True` so mocks keep the real signature.

## Adversarial techniques

- Types are not enforced at runtime: `None`, wrong types, `bool` where an `int` is expected (`True` is an `int`).
- Numbers: `float('nan')`, `float('inf')`, very large integers, negative and zero amounts, `float` versus `Decimal` for money.
- Strings: empty, whitespace only, very long, Unicode normalization (same text, different bytes), `bytes` instead of `str`.
- State: mutable default arguments (call twice and compare), module-level caches, generators consumed twice.
- Dates: naive versus timezone-aware `datetime`, daylight saving changes, leap days.
- Errors: dependencies that raise, and broad `except` blocks that hide them.
- Paths and input: parent directory segments (`..`), absolute paths, very long names.
- Dictionaries: missing keys, extra keys, `None` values.

## Forbidden

`@pytest.mark.skip`, `@pytest.mark.skipif`, `@pytest.mark.xfail`, `pytest.skip()`, `pytest.xfail()`, `@unittest.skip*`, `@unittest.expectedFailure`, `self.skipTest()` and commented-out test functions added by the tester.
