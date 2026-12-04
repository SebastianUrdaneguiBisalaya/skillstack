# Research

Find how similar products solve the same problem, with sources. Facts only; the opinions go in the analysis.

## Limits

- At most **5 similar products**.
- At most **2 search rounds**:
  - Round 1: 2 to 4 broad queries to find candidates.
  - Round 2: only to fill gaps (pricing pages, missing features, audience). No round 3.
- When a limit is reached, stop and write what is missing.

## Queries

- Build them from the idea and the answers: the category ("habit tracker app"), the problem in plain words ("track gym progress with friends"), "alternatives to <known product>", and the target user plus the task.
- Use generic terms. Do not put private details in queries: names, internal data, unreleased plans, or anything the user did not say could be public.
- Log every query in the Searches table of `research.md`, with its round and date.

## Choosing the products

- Pick the ones closest in problem and audience, not the most famous.
- Prefer products that look active (recent updates, working pricing page).
- If users mostly solve it today without a product (spreadsheets, manual work, a general tool), write that under Gaps; it does not count as one of the 5.

## Sources

- Prefer official pages: home, pricing, docs, changelog.
- Review sites and launch sites can support audience and sentiment; name them as such.
- Never use a forum post or an article as the only source for a price.
- Use only pages read during this task. Do not fill gaps from memory: what you know may be outdated.

## Writing the data

- Every data point ends with `(source: <URL>, checked: YYYY-MM-DD)`.
- Pricing: currency, period (month or year), per user or flat, free plan, trial.
- A price that is not public: `Not published`. Conflicting or unclear data: `Unclear`, with the source.
- A page that cannot be read: try one other source, otherwise write `Could not verify`.
- Summarize in short facts. Do not paste page text or long quotes.

## No web search

If the agent cannot search or fetch pages:
- write `Not researched: no web search available in this session` under Similar products in `research.md`;
- tell the user, and offer to continue with product names or URLs they provide;
- mark the verdict in `plan.md` as provisional.

## Cleanup

- Fetched content is used, summarized and then discarded.
- Delete every file saved to disk during the research: downloads, saved pages, temporary files, files a tool stored for you.
- Only the markdown documents stay in the plan folder. Confirm the cleanup in the chat summary.
