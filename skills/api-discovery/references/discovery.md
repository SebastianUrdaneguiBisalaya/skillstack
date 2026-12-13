# Discovery

Try the sources in this order. Stop going down when one gives the full list of endpoints, but still probe all of them.

## 1. Official spec

- Links in the documentation to OpenAPI, Swagger, Postman, GraphQL or WSDL.
- Common paths: `/openapi.json`, `/swagger.json`, `/v3/api-docs`, `/api-docs`, `/graphql`, `?wsdl`.

A spec is documentation, not proof: every item starts as `unverified`.

## 2. Written documentation

- Read every page under the documentation, including linked PDFs.
- Collect base URL, authentication, endpoints, parameters, responses, errors, limits and pagination.
- Note where the documentation contradicts itself.

## 3. The site itself

Use this when there is no documentation, or it is incomplete.

- Read the HTML and JavaScript files for API paths, base URLs and query builders.
- Look at what filters, search, pagination and download buttons request.
- Check open data portals linked from the site (for example CKAN: `/api/3/action/package_list`).
- Record the requests the page makes with `scripts/capture.sh`, following `references/capture.md`. Do not install anything without the user's approval.

Then reproduce each request with `curl` and remove headers and cookies one at a time to find which are required.

If the data only comes inside HTML, say so: report it as scraping, not as an API, and list the pages and selectors in `README.md`.

## When it fails

A TLS error, geographic block or downtime is recorded in `probes.md` and reported. Do not disable TLS verification without the user's approval.
