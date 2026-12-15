# S078 - Exa API reference - Search (POST /search), OpenAPI excerpt

- Title: Search - Exa API reference (markdown form of the page, embedding the `exa-spec.yaml POST /search` OpenAPI 3.1.0 document, info.title "Exa Public API", info.version 2.0.0)
- Publisher: Exa (exa.ai, the vendor's own API documentation at docs.exa.ai)
- URL: https://docs.exa.ai/reference/search.md
- Rendered page of the same reference: https://docs.exa.ai/reference/search (fetched the same day; same content, child attributes collapsed)
- Fetched: 2026-12-15
- Published: undated - the page carries no date. The embedded spec says `version: 2.0.0`; a beta flag inside it is named `dynamic-highlights-2026-08-28`.
- Capture note: EXCERPT, ASCII-rendered. Only the parts that bear on the question are kept, in the page's own
  wording (YAML kept as YAML, trimmed). The page itself states: "The OpenAPI specs at https://exa.ai/docs/exa-spec.yaml
  ... are the source of truth for request and response schemas." The raw ingests were written to
  `docs/web/https---docs-exa-ai-reference-search-md-07240c96.md` and `docs/web/https---docs-exa-ai-reference-search-66f31a80.md`.
- Captured for: R61 - what request and response shape does Exa's search API have (endpoint, auth header, minimal
  body, result fields, error envelope), so DrDad's `web_search` can call it when EXA_API_KEY is set.

---

## Agent instructions block at the top of the page (verbatim, ASCII)

> The Exa API is served at https://api.exa.ai. Authenticate with `Authorization: Bearer $EXA_API_KEY` (or
> `x-api-key: $EXA_API_KEY`) ...
> Prefer the official SDKs, `exa-py` (`pip install exa-py`) and `exa-js` (`npm install exa-js`); both read `EXA_API_KEY`
> from the environment.
> The OpenAPI specs at https://exa.ai/docs/exa-spec.yaml and https://exa.ai/docs/team-management-spec.yaml are the
> source of truth for request and response schemas.

Card on the page: "Create a key in the dashboard. New accounts start with free credits."

## Server, security, operation

```yaml
openapi: 3.1.0
info:
  title: Exa Public API
  version: 2.0.0
servers:
  - url: https://api.exa.ai
security:
  - apiKey: []
  - bearer: []
paths:
  /search:
    post:
      summary: Search
      description: Perform a search with an Exa prompt-engineered query and retrieve a list
        of relevant results. Optionally get contents.
      operationId: search
      requestBody:
        required: true
        content:
          application/json:
            schema: { $ref: '#/components/schemas/SearchRequest' }
      responses:
        '200':  # OK; headers x-request-id, x-exa-queued, x-exa-queue-ms
          content:
            application/json:  { schema: SearchResponse }
            text/event-stream: { schema: SearchStreamChunk }
        '400': BadRequestResponse
        '401': UnauthorizedResponse
        '402': Payment required. API-key requests receive the standard error envelope when the team is out of
               credits or a spending budget is exceeded. On x402-priced endpoints, requests without an API key
               receive an x402 payment challenge with tag `X402_PAYMENT_REQUIRED` that describes how to pay.
        '403': ForbiddenResponse
        '429': TooManyRequestsResponse
        '500': InternalServerErrorResponse
        '503': ServiceUnavailableResponse
...
  securitySchemes:
    apiKey:
      type: apiKey
      name: x-api-key
      in: header
      description: Pass your Exa API key in the x-api-key header. You can also authenticate
        with Authorization: Bearer .
    bearer:
      type: http
      scheme: bearer
```

## The page's cURL sample (verbatim)

```
curl -X POST https://api.exa.ai/search \
  -H "x-api-key: $EXA_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
  "query": "<query>",
  "type": "auto",
  "contents": {
    "highlights": true
  }
}'
```

## Request body (SearchRequest) - the fields that bear on a plain search

- `required: [query]` - the only required field.
- `query` - string, required. "The query string for the search." Minimum string length: 1.
- `numResults` - integer | null, default 10. "Number of results to return. Limits vary by search type. The maximum
  public limit is 100 results." Required range: 1 <= x <= 100.
- `type` - string, default `auto`. Values listed: auto, lite, deep-lite, deep, instant, fast, deep-reasoning.
  "auto: The default. A balanced mode that optimizes for both quality and speed and is recommended for most
  applications." "lite: Low-cost, low-latency search ... Accepts only query (a single string), objective,
  userIdentifier, metadata, category, numResults, contents.highlights, contents.text, contents.snapshotAsOf, ...
  A request that sets any other parameter is rejected." instant and fast: "Legacy. Use lite instead."
- `contents` - object | null. "Content options for text, highlights, summary, extras, and freshness controls."
- `includeDomains` / `excludeDomains` - string[] | null, max 1200 entries.
- `startPublishedDate` / `endPublishedDate` - string date-time | null, ISO 8601.
- `moderation` - boolean | null, default false.
- `stream` - boolean | null, default false. "Streaming is currently used only when outputSchema is provided; otherwise
  the endpoint returns the normal JSON search response."
- `context` - deprecated. "Use highlights or text instead."

### ContentsOptions.text

```yaml
text:
  oneOf:
    - type: boolean     # "Simple text retrieval": If true, returns full page text with default settings.
                        # If false, disables text return. default: false
    - type: object      # "Advanced text options"
      properties:
        maxCharacters:  { type: integer, minimum: 1, maximum: 1000000 }  # Maximum character limit for the full page text.
        includeHtmlTags: boolean   # default false
        linkStyle: full | citation # links removed from the text when omitted
        verbosity: compact | standard | full   # default compact
        includeSections / excludeSections: [header, navigation, banner, body, sidebar, footer, metadata]
    - type: 'null'
```

### ContentsOptions.highlights

```yaml
highlights:
  description: Text snippets the LLM identifies as most relevant from each page.
  oneOf:
    - type: boolean     # "Simple highlights retrieval": If true, returns highlights with default settings.
                        # If false, disables highlights. default: false
    - type: object      # "Advanced highlights options"
      properties:
        query: string            # Custom query that guides which highlights the LLM picks.
        maxCharacters: { type: integer, minimum: 1, maximum: 1000000 }
                                 # Controls the total length of highlight text returned per URL.
        verbosity: low|medium|high   # Beta: requires the `Exa-Beta: dynamic-highlights-2026-08-28` header
        dynamic: boolean             # Beta: same header
        numSentences: deprecated ("Use maxCharacters instead")
        highlightsPerUrl: deprecated ("Currently ignored")
      description: Pass highlights: true for the highest-quality default; supply this object only when you need to
        guide selection with your own query.
    - type: 'null'
```

## Response (200, application/json)

`SearchResponse` is `oneOf: [SearchSynthesisResponse, SearchResultsResponse]`. The synthesis form carries a required
`output` object and is "Returned when outputSchema is provided" (rendered page). For a request without `outputSchema`:

```yaml
SearchResultsResponse:
  properties:
    requestId: string        # Unique identifier for the request.
    results: SearchResultOutput[]   # A list of search results containing title, URL, published date, and author.
    costDollars: CostDollarsOutput  # Estimated dollar cost ... not an invoice record.
    searchTime: number       # Server-side processing time in milliseconds.
    decisions: ...           # Returned when decisions is set.
    warnings: [...]          # Log them; do not pass them to a model. Omitted when there are none.
    notices: [...]           # Pass them to your model with the results. Omitted when there are none.
    resolvedSearchType: deprecated
    context: deprecated ("Use results[].highlights or results[].text instead.")
  required: [results]
  additionalProperties: false
```

```yaml
SearchResultOutput:
  properties:
    title:  { type: string }               # The title of the search result.
    url:    { type: string, format: uri }  # The URL of the search result.
    publishedDate:  { type: string, format: date-time }
            # An estimate of the creation date, from parsing HTML content, as an ISO 8601 date-time in UTC
            # (`YYYY-MM-DDTHH:mm:ss.sssZ`). A date known only to the day has the time `00:00:00.000Z`.
    author: string | null                  # If available, the author of the content.
    id:     string                         # The temporary ID for the document. Useful for the /contents endpoint.
    image:  string (uri)                   # ... if available.
    favicon: string (uri)
    text:   string                         # The full content text of the search result.
    highlights: string[]                   # Array of highlights extracted from the search result content.
    summary: string
    subpages: [...]
    entities: [...]
    extras: {...}                          # Each field is returned only when requested via contents.extras.
  required: [title, url]
  additionalProperties: false
```

Response example on the rendered page: `"publishedDate": "2023-11-07T05:31:56Z"`.

## Error envelope (every 4xx/5xx above)

```yaml
ErrorResponse:
  properties:
    requestId: string   # Unique identifier for the request.
    error: string       # Human-readable message describing the error.
    tag: string         # Machine-readable error tag ... The set of tags is open-ended: new tags may be added at any
                        # time, so treat unrecognized tags as a generic error of the response's HTTP status.
  required: [requestId, error, tag]
  description: Standard error envelope returned by the Exa API for failed requests.
```

Response descriptions in the spec: 400 "The request body or query parameters failed validation."; 401 "The API key
is missing or invalid."; 403 "The team is not permitted to use this endpoint (`TEAM_BLOCKED`), or the feature is not
enabled for it (`FEATURE_DISABLED`)."; 429 "A rate limit for this API key, team, or network was exceeded."; 500 "An
unexpected error occurred while processing the request."; 503 "Exa is temporarily over capacity or unavailable. The
request was not processed; retry with exponential backoff."

Response headers: `x-request-id` ("Matches the `requestId` field returned in response bodies that carry one"),
`x-exa-queued` ('true'/'false' - "Whether the request waited in the customer rate-limit queue before being admitted"),
`x-exa-queue-ms` ("Total milliseconds the request waited in the customer rate-limit queue"). The spec's 429 response
lists only `x-request-id`; it does not declare a Retry-After header (S079 and S080 mention one "when present").
