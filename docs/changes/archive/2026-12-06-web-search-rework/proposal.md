# Change: web-search-rework
Status: APPLIED 2026-12-06 (human)
Design: docs/DESIGN.md
Created: 2026-12-06

## Why
`web_search` scrapes DuckDuckGo's HTML today, which is exposed to rate limits and returns result pages rather than the source that answers the question; the owner wants direct source links fetched directly instead of a search on every request, and wants an AI search service such as Exa considered. The same change settles two items deferred from T46.7: the two capture folders (`docs/web` and `docs/sources`) and whether captured pages are committed or ignored. This proposal carries the requirement only; the provider, the capture folder and the contracts are decisions for `/design` (see the open decisions in R61).

## What changes

### ADDED R61
- [ ] R61: **Web grounding reaches the source directly and does not depend on scraping a search page.**
      `web_search` and `ingest_url` (the `local-tools` server's only online tools) are reworked so that a
      question whose answer lives at a known source is answered by fetching that source's link, not by a
      search on every request, and so that a search, when one is needed, does not rest on scraping
      DuckDuckGo's HTML. A search provider other than DuckDuckGo (Exa or similar) is considered; any
      provider that needs a credential holds it by NAME only (an environment variable, never a file in
      the repository), and the kit works offline without it, as today. Captured pages land in ONE folder
      with provenance (source, date), and the design states whether that folder is committed or ignored.
      OPEN, to be decided in `/design` before any build: (a) the provider, or none; (b) the capture
      folder, `docs/web` or `docs/sources`; (c) committed or ignored; (d) what a direct-link answer cache
      looks like, if any. Nothing in this requirement changes the rule that web tools are the
      `local-tools` ones and not the built-in WebSearch / WebFetch.

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: R61 (added)
Stories citing them: none
Tasks citing them: none
DONE work to review: none
No story covers: R61
<!-- change-impact:end -->
