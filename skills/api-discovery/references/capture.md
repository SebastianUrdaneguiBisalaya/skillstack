# Network capture

Use it when there is no documentation, or it is incomplete, after reading the HTML and JavaScript. It needs Playwright, which is optional: ask before installing it.

```
scripts/capture.sh --url <page> [--actions <file.json>] [--wait <seconds>]
```

It prints JSON with:

- `requests`: method, URL, status, content type, safe headers, names of the other headers, and the shape (names and types) of JSON bodies.
- `blocked`: every request that was not `GET` or `HEAD`, plus WebSockets. They never reach the server.
- `kind`: whether data requests were found or the data only comes in the HTML.

## Actions

Trigger filters, search, pagination and downloads with a JSON list, at most 30. Keep the file outside the output and delete it afterwards.

```json
[
  { "select": "#year", "value": "2025" },
  { "fill": "#search", "value": "lima" },
  { "press": "Enter" },
  { "click": "text=Next" }
]
```

Do not click buttons that send, save, buy or delete.

## Blocked POST

If a blocked `POST` only queries data, show it to the user. With their approval, add `--approved-post <full url>`.

## Afterwards

- A captured request is not proof: probe it with `scripts/request.sh`, adding headers only if it fails without them.
- If a header such as a cookie or token is required, do not copy it from the browser: record the endpoint as `unverified` with that reason.
- Exit code 3 means captcha, login or `429`: stop and tell the user.
- No data requests: report the source as HTML scraping, not as an API.
