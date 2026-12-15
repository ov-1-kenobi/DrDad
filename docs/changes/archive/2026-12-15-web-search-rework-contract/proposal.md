# Change: web-search-rework-contract
Status: APPLIED 2026-12-15 (human)
Design: docs/DESIGN.md
Created: 2026-12-15

## Why
R61 has stood OPEN since 2026-12-06 and S81 (T81.1) is blocked on it: no S81 code may be written on a guess. The owner decided (a)-(d) on 2026-12-15 and Exa's request/response shape is now cited (S078-S080); this change pins them as one contract so T81.2-T81.10 can be built.

## What changes

### ADDED C13

````
### C13: R61 web grounding - the search provider, the capture folder, the provenance header, committed, no cache
- **Status: DECIDED 2026-12-15 (human, `/design` session; this contract by change
  `web-search-rework-contract`).** Not yet implemented (S81).
- **Owner's decisions (2026-12-15):** (a) provider: NONE by default; Exa when the environment variable
  `EXA_API_KEY` is set. (b) ONE capture folder: `docs/sources`. (c) captures are COMMITTED, not ignored.
  (d) NO direct-link cache. Existing captures: pages already under `docs/web` in a project are LEFT IN
  PLACE, still indexed, read-only; only NEW captures go to `docs/sources`.
- **PROPOSED, not decided by the owner:** every string, name and format marked **[P]** below. They are the
  drafter's choice so two developers cannot diverge; the owner approves or edits each one when applying.
- **Evidence:** `docs/sources/S078-exa-api-reference-search-openapi.md` (endpoint, auth, request, response,
  error envelope), `S079-exa-api-reference-error-codes.md` (status handling), `S080-exa-docs-rate-limits-plans.md`
  (free tier, 10 QPS). Fetched 2026-12-15 from Exa's own pages; the pages are undated and "subject to change".
  Today's code: `local-tools\Rag.cs` `WebDir` (`<docs root>\web`), `IngestUrlAsync` (`# Source: <url>` header
  only, a PDF written raw), `WebSearchAsync` (scrapes `https://html.duckduckgo.com/html/`).

- **(a) The provider.**
  - **Selection.** The provider is `exa` when the environment variable `EXA_API_KEY` is set and non-empty, else
    `none`. No other selector exists **[P]** (no provider-name variable). The variable is read at call time and
    held by NAME only: its value is never written to a file, a log, an exception text or a tool answer.
  - **Provider `none` (the default, and always offline-safe).** `web_search` makes NO network call and answers
    exactly this one line **[P]**:
    `web_search: no search provider configured - give a link to ingest_url. (EXA_API_KEY is not set.)`
    The phrase `no search provider configured - give a link to ingest_url` is the pinned part a case matches.
  - **Provider `exa`.** One request per call, no paging:
    `POST <LOCALTOOLS_SEARCH_URL>` with headers `x-api-key: <the value of EXA_API_KEY>` and
    `Content-Type: application/json`, body (compact JSON, this key order)
    `{"query":"<query>","numResults":<k>,"contents":{"highlights":true}}` [S078]. `LOCALTOOLS_SEARCH_URL`
    defaults to `https://api.exa.ai/search`. **The variable is OUR test seam [P]: Exa documents no base-URL
    override** (S078 lists one server), so a case points it at a local `HttpListener` stub; production leaves it
    unset. `k` is the tool's existing `k` (default 5) clamped to 1..10 **[P]** (S078 allows 1..100).
  - **A 200 answer** [S078]: `results[]`, each with `title` and `url` (required) and optional `publishedDate`
    (ISO 8601, estimated) and `highlights` (string array). Every other field is ignored. The tool prints one
    block per result, in the provider's order **[P]**:
    ```
    1. <title> - <url>
       published: <YYYY-MM-DD>            (only when publishedDate is present; the date part only)
       <first highlight, cut at 200 characters, whitespace collapsed>   (only when a highlight is present)
    ```
    No other header or footer. Zero results: `No results for "<query>".` **[P]**.
  - **Errors** (the key's value never appears in any of these). One retry only, for the retryable statuses
    [S079]: 429 waits `Retry-After` seconds when the header is present, capped at 10 s, else 2 s; 500, 503
    and 504 wait 2 s. The retry's failure is final. 400, 401, 402 and 403 are never retried. Answers **[P]**:
    - 400: `web_search: the search provider rejected the request (HTTP 400).`
    - 401, 402, 403: `web_search: the search provider refused the key in EXA_API_KEY (HTTP <code>) - check the key and its credit; meanwhile give a link to ingest_url.`
    - 429: `web_search: the search provider's rate limit was hit (HTTP 429) - try again shortly, or give a link to ingest_url.`
    - 500, 503, 504: `web_search: the search provider failed (HTTP <code>) - try again, or give a link to ingest_url.`
    - not reachable (DNS, connect, timeout): `web_search: could not reach the search provider (are you online?) - give a link to ingest_url.`
    No error answer carries the response body or any request header.
  - **DuckDuckGo is gone.** No source file names `html.duckduckgo.com`. The `web_search` tool description
    **[P]**: `ONLINE ONLY. Search the web through the configured provider (Exa when EXA_API_KEY is set; otherwise it says none is configured). When you know the link, call ingest_url instead.`
  - **Worked example.** `EXA_API_KEY` unset: `web_search("claude code context")` -> the one `none` line above,
    no request sent. `EXA_API_KEY` set, stub answering `{"results":[{"title":"Model configuration","url":"https://code.claude.com/docs/en/model-config","publishedDate":"2026-11-02T10:00:00.000Z","highlights":["Set CLAUDE_CODE_MAX_CONTEXT_TOKENS to the window size"]}]}`
    -> `1. Model configuration - https://code.claude.com/docs/en/model-config` / `   published: 2026-11-02` /
    `   Set CLAUDE_CODE_MAX_CONTEXT_TOKENS to the window size`. Stub answering 429 with `Retry-After: 1`, then 200
    -> the results (one retry after 1 s). Stub answering 401 -> the 401 line with `HTTP 401`, no key text.

- **(b) The capture folder and the provenance header.**
  - **Folder.** Every capture `ingest_url` makes lands in `docs/sources` of the project (the first docs root's
    `sources` folder; today's `WebDir` becomes `<docs root>\sources`). For a corpus root,
    `local-tools.exe --ingest <url> <root>` writes `<root>\sources\<file>` **[P]** (today `<root>\web\`);
    `dad corpus ingest` follows (its own `web\` mention in `corpus.ps1` is updated by S81). `research-agent`
    already writes `docs/sources` and is unchanged.
  - **File name.** The same slug as today: the URL with every run of non-alphanumerics replaced by `-`, then
    `-` and the first 8 hex digits of the URL's hash, then `.md` (or `.pdf`). It starts with the scheme
    (`https---...`), so it can NEVER equal a ledger name `S<nnn>-<slug>`.
  - **A `.md` capture** (an HTML page or any text) begins with exactly these lines, a blank line, then the text:
    ```
    # Source: <the URL as given>
    Fetched: <YYYY-MM-DD>
    ```
    The first line is unchanged from today. `Fetched:` is the UTC date of the fetch, ISO `YYYY-MM-DD` **[P]**.
  - **A `.pdf` capture** is written byte for byte as fetched (a header would corrupt it). Its provenance is a
    SIDECAR file next to it, `<slug>.pdf.source.md`, holding exactly three lines **[P]**:
    ```
    # Source: <the URL as given>
    Fetched: <YYYY-MM-DD>
    File: <slug>.pdf
    ```
    The sidecar is a `.md`, so it is indexed and searchable. (A ledger row was rejected: the ledger is owned by
    `research-agent`; `ingest_url` never writes `docs/SOURCES.md`.)
  - **The answer line** names the new folder: `Ingested <url> -> sources/<file>. <index result>` (today
    `web/<file>`). A fetch failure keeps today's `Could not fetch <url> (are you online?): <reason>`.
  - **`source-stats` (a CONSEQUENCE of this folder - decide it).** Today `source-stats.ps1` WARNs once per file in
    `docs\sources` that is not named `S<nnn>-*`, and ONE aggregated WARN for unnamed pages in `docs\web`. With
    captures landing in `docs\sources`, a page named like the slug above counts into ONE aggregated WARN, never
    a per-file one **[P]**: `<n> capture(s) in docs\sources\ (written by ingest_url) are not named S<nnn>-<slug> so they are not in the ledger - rename the ones you keep and add a row`.
    A file not named `S<nnn>-*` and not starting `https---` keeps today's per-file WARN. The legacy
    `docs\web` rule is unchanged (those pages stay where they are).
  - **Worked example.** `ingest_url("https://code.claude.com/docs/en/model-config")` on 2026-12-15 in a project
    -> `docs/sources/https---code-claude-com-docs-en-model-config-1c56a930.md` starting `# Source: https://code.claude.com/docs/en/model-config`
    / `Fetched: 2026-12-15` / blank line / the text; answer
    `Ingested https://code.claude.com/docs/en/model-config -> sources/https---code-claude-com-docs-en-model-config-1c56a930.md. <index result>`.
    A PDF at `https://example.com/spec.pdf` -> `docs/sources/https---example-com-spec-pdf-<8hex>.pdf` and
    `docs/sources/https---example-com-spec-pdf-<8hex>.pdf.source.md`. Corpus:
    `local-tools.exe --ingest https://example.com/a C:\corp` -> `C:\corp\sources\https---example-com-a-<8hex>.md`.

- **(c) Committed.** Captures in `docs/sources` are COMMITTED (not ignored), as the research captures already
  are. NO `.gitignore` line is added: neither this kit's `.gitignore` nor the one `new-project.ps1` writes
  ignores `docs/sources` today, and that stays true (T81.5 pins it with a case). The secret rules still apply:
  a capture is a public page, never a credential; `scan-secrets.ps1` covers `docs\`.

- **(d) No cache.** There is no link -> answer cache and no cache file. The capture folder is the memory: a page
  already captured is found by `search_datasheets`. A second `ingest_url` of the SAME URL maps to the SAME slug,
  so it OVERWRITES that file (and its sidecar) and refreshes `Fetched:` - never a second file **[P]**.
  Worked example: `ingest_url` of the URL above on 2026-12-15 and again on 2026-12-20 leaves ONE file whose
  `Fetched:` reads `2026-12-20`.

- **Existing captures.** Pages already in a project's `docs/web` are left in place, read-only, still indexed;
  nothing moves or deletes them, and no tool writes there again. `search_datasheets` and `--reindex` keep
  reading every folder under the docs root.

- **Offline.** With no `EXA_API_KEY`, `web_search` makes no request. With the network unreachable, `web_search`
  and `ingest_url` say so (the lines above and today's `Could not fetch`) and the server keeps running; the
  kit works offline exactly as today. Nothing in this contract changes the rule that web tools are the
  `local-tools` ones and not the built-in WebSearch / WebFetch.

- **Cases S81 must hold (stub server, never the real network):** a `none` answer and zero requests; an Exa
  request's method, URL (from `LOCALTOOLS_SEARCH_URL`), headers and body bytes; the 200 rendering; each error
  line and the one retry; no answer or log carries the key's value; `ingest_url` writes ONE file with the two
  header lines, and a PDF its sidecar; a repeat overwrites; the answer line says `sources/`; no `web/` write;
  the advertised tool list names `web_search` and `ingest_url` and no built-in web tool.
````

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: C13 (added)
Stories citing them: none
Tasks citing them: none
DONE work to review: none
No story covers: C13
<!-- change-impact:end -->
