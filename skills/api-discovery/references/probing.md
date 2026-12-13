# Probing

Start with the smallest valid request. Then change **one thing at a time**.

## Per endpoint

| Check | How |
| --- | --- |
| Valid call | Documented or observed values |
| Required parameters | Remove each one |
| Types and formats | Wrong type, wrong date format, empty value |
| Allowed values | Each documented value, plus one invalid |
| Pagination | First page, second page, past the end, largest page size |
| No results | A filter that matches nothing |
| Errors | Keep status code and body of each failure |
| Authentication | With and without the key |
| Response | Content type, encoding, nullable and missing fields |

## Rules

- Response schemas come only from real responses. A field seen only in the documentation is `unverified`.
- A field is required or non-null only if the documentation says so and the responses agree. Otherwise list what was observed.
- Do not look for rate limits by flooding the API. Record documented limits as `unverified` and limit headers as `verified`.
- A documented behavior that differs from the real one is written as observed, with the difference in `README.md`.
- `scripts/request.sh` does not follow redirects: probe the `Location` as a new request.
- Log each request in `probes.md` with secrets replaced by `<redacted>`.

## Examples

Save one example per operation in `examples/`. Keep the structure, cut long lists to 2 items, and replace personal data: emails with `user@example.com`, ID and phone digits with zeros, names with invented ones. Redacted values are `<redacted>`.
