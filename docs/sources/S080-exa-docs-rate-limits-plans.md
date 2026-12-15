# S080 - Exa docs - Rate limits and plans (excerpt)

- Title: Rate limits - Exa API reference
- Publisher: Exa (exa.ai, the vendor's own documentation at docs.exa.ai)
- URL: https://docs.exa.ai/reference/rate-limits
- Fetched: 2026-12-15
- Published: undated - the page carries no date. Plans, prices and limits on it are stated as current and
  "subject to change".
- Capture note: EXCERPT, ASCII-rendered (curly apostrophes straightened). The plan and endpoint tables came through
  the fetch as run-on lines and are kept one row per bullet in the page's wording; billing-dashboard, auto-recharge,
  invoice and Agent-concurrency detail are left out. The raw ingest was written to
  `docs/web/https---docs-exa-ai-reference-rate-limits-3dddbd0f.md`.
- Captured for: R61 - is there a free tier for Exa's search API, and what rate limit and over-limit status does it
  have?

---

"Exa offers four plans: Starter (free), Developer (pay as you go), Growth, and Enterprise. API usage draws from your
team's credit balance, while rate limits control how quickly the team can make requests."

## Plans at a glance (Plan - Billing - Rate limit)

- Starter (free) - $10 in credits every month, plus a one-time $10 onboarding bonus - 10 QPS
- Developer (pay as you go) - Prepaid credits with no subscription or minimum spend - 25 QPS, up to 50 QPS
- Growth - Billed annually and paid upfront as prepaid credits - 50 QPS
- Enterprise - Custom volume pricing and optional postpaid invoicing - Custom

## Starter plan credits

"Every new team starts on the Starter plan with $10 in credits, available in full the day you sign up regardless of
the date. Your free balance then resets to $10 on the first day of every calendar month. The grant does not
accumulate: unused free credits from one month do not carry into the next, so this grant never holds more than $10 at
a time. Only a user's first team receives the monthly grant."

"A user's first team also earns a one-time $10 bonus when that user completes onboarding in the dashboard. The bonus
does not expire."

"Free credits spend on API calls at the standard rates and are never paid out or refunded."

## Billing basics

"If your team exhausts its credits, requests return 402 Payment Required. An API key that reaches its assigned budget
also returns 402."

## Rate limits

"Rate limits are measured in queries per second (QPS) and apply to your team as a whole, across all of its API keys."

Endpoint - Starter (free) - Developer - Growth:

- /search, /answer, /chat/completions - 10 QPS - 25 QPS - 50 QPS
- /search with type deep-lite, deep, or deep-reasoning - 5 QPS - 12 QPS - 25 QPS
- /contents - 100 QPS - 100 QPS - 100 QPS

"Some endpoints share rate limit capacity. Limits are subject to change and can vary by plan ..."

"When you exceed a limit, requests return 429 Too Many Requests. Wait for the Retry-After header when present, or
retry with exponential backoff."
