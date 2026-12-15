# S079 - Exa API reference - Error codes (excerpt)

- Title: Error codes - Exa API reference
- Publisher: Exa (exa.ai, the vendor's own API documentation at docs.exa.ai)
- URL: https://docs.exa.ai/reference/error-codes
- Fetched: 2026-12-15
- Published: undated - the page carries no date.
- Capture note: EXCERPT, ASCII-rendered (an em-dash, curly apostrophes and a "less than or equal" sign replaced by
  `-`, `'` and `<=`). The page's tables came through the fetch as run-on lines; the rows that bear on /search are kept
  one per bullet in the page's wording; the Websets, x402 and /contents-only rows are summarised. The raw ingest was
  written to `docs/web/https---docs-exa-ai-reference-error-codes-1667231b.md`.
- Captured for: R61 - which HTTP status codes and error tags Exa's search API returns, and how a client should treat
  them (retry or not).

---

"Exa APIs signal failures with standard HTTP status codes and a JSON error body."

## HTTP status codes (Code - Meaning - What to do)

- **400 Bad Request** - The body, query parameters, headers, or combination of options is invalid. - Correct the
  request using the returned message.
- **401 Unauthorized** - The API key is missing or invalid. - Verify the authentication header and API key.
- **402 Payment Required** - Credits are exhausted, a spending budget was exceeded, or the request carried no API key
  (X402_PAYMENT_REQUIRED). - Top up credits or contact your team administrator. For X402_PAYMENT_REQUIRED, send your
  API key.
- **403 Forbidden** - The API key does not have access to the requested feature, or the request was blocked by policy.
  - Check the returned message and your plan's feature access.
- **404 Not Found** - The route or requested resource does not exist. - Verify the endpoint and resource ID.
- (409 Conflict and 422 Unprocessable Entity are described for Websets only.)
- **429 Too Many Requests** - Your API key, team, or network exceeded a rate or concurrency limit. - Reduce your
  request rate; wait for Retry-After seconds when present, otherwise use exponential backoff.
- **500 Internal Server Error** - An unexpected server error occurred. - Retry after a brief delay. Contact support if
  it persists.
- **503 Service Unavailable** - Exa is temporarily over capacity (SERVICE_OVERLOADED) or unavailable. The request was
  not processed and is not billed. - Retry with exponential backoff. This is independent of your request rate, so
  reducing it does not help - retrying does.
- **504 Gateway Timeout** - The request exceeded its processing deadline. - Retry the request or reduce its scope.

## Error response structure

"Error responses return a requestId, a human-readable error message, and a machine-readable tag:"

```
{
  "requestId": "67207943fab9832d162b5317f4cca830",
  "error": "Invalid request body | Validation error: Invalid value for type",
  "tag": "INVALID_REQUEST_BODY"
}
```

"The set of tags is open-ended and tag names are self-explanatory. Branch on the HTTP status code first and treat
unrecognized tags as additional detail rather than parse failures."

## Common error tags (Tag - HTTP code - Description)

- INVALID_API_KEY - 401 - The API key is missing, empty, or invalid.
- NO_MORE_CREDITS - 402 - The team has no remaining credits. ...
- API_KEY_BUDGET_EXCEEDED - 402 - The API key exceeded its spending budget for the current billing period ...
- TEAM_BUDGET_EXCEEDED - 402 - The team exceeded its spending budget for the current billing period.
- FEATURE_DISABLED - 403 - The requested endpoint, search type, or option is not enabled for your plan.
- PROHIBITED_CONTENT - 403 - The request was rejected by content safety moderation.
- TEAM_BLOCKED - 403 - The team's API access has been revoked, or it is not permitted to use the endpoint.
- CONTENT_FILTER_ERROR - 403 - Content was rejected by a safety policy during processing.
- RATE_LIMIT_EXCEEDED - 429 - Your API key, team, or network exceeded its own rate limit - reduce your request rate.
- SERVICE_OVERLOADED - 503 - Exa is temporarily over capacity and shed the request before processing it - retry with
  exponential backoff.
- INVALID_REQUEST_BODY - 400 - The JSON body failed schema validation.
- INVALID_REQUEST - 400 - Options conflict with each other, or a beta feature was used without its Exa-Beta header.
- INVALID_NUM_RESULTS - 400 - numResults must be <= 100 when highlights are requested.
- NUM_RESULTS_EXCEEDED - 400 - The requested result count exceeds your plan's limit.
- Payment-protocol tags (requests without an API key, or paid through x402 or MPP): X402_PAYMENT_REQUIRED 402 "The
  request carried no API key. Send your API key in the header to use API key billing, or pay per request with x402 or
  MPP."; others 400/402/429/500 for x402 and MPP payment failures.

"These status tags are specific to /contents; /search does not return a statuses field." "A /search request that
succeeds can still return warnings about the request and notices about how the results were produced."
