# S082 - Claude Platform docs - Models overview (excerpt): current lineup, API ids, headline prices

- Title: Models overview - Claude Platform Docs
- Publisher: Anthropic (the vendor's own API documentation at platform.claude.com)
- URL: https://platform.claude.com/docs/en/about-claude/models/overview (fetched as the markdown form
  https://platform.claude.com/docs/en/about-claude/models/overview.md; the page's own front matter gives
  https://platform.claude.com/docs/en/models/overview)
- Fetched: 2026-12-15
- Published: undated - the page carries no date or version.
- Capture note: EXCERPT, ASCII-rendered (curly quotes straightened). Kept: the "Latest models" table rows for
  pricing and ids and the pricing / id footnotes. Left out: thinking, effort, cutoff, retirement detail and the
  rest of the page. The raw ingest was written to
  `docs/web/https---platform-claude-com-docs-en-about-claude-models-over-12176a07.md`.
- Captured for: R-spend-prices - maps the display names on the Pricing page (S081) to the API model ids
  claude-fable-5-2, claude-opus-5-5, claude-sonnet-5-5, claude-haiku-5-5, and cross-checks the headline prices.

---

"Compare the current lineup, find the model ID for every platform ..."

| Feature | Claude Fable 5.2 | Claude Opus 5.5 | Claude Sonnet 5.5 | Claude Haiku 5.5 |
| :---- | :---- | :---- | :---- | :---- |
| Pricing | $8 / input MTok, $40 / output MTok | $4 / input MTok, $20 / output MTok | $2 / input MTok, $10 / output MTok | From $0.10 / input MTok, From $0.50 / output MTok |
| Claude API ID | `claude-fable-5-2` | `claude-opus-5-5` | `claude-sonnet-5-5` | `claude-haiku-5-5` |
| Context window | 1M tokens | 1M tokens | 1M tokens | 1M tokens |
| Claude API alias | `claude-fable-5-2` | `claude-opus-5-5` | `claude-sonnet-5-5` | `claude-haiku-5-5` |
| Amazon Bedrock ID | `global.anthropic.claude-fable-5-2` | `anthropic.claude-opus-5-5` | `anthropic.claude-sonnet-5-5` | `anthropic.claude-haiku-5-5` |

Footnotes on the page:
- "Pricing: Base price per million tokens. Batch API requests are 50% off; prompt cache reads cost 10% of the
  base input price (2.5% on Claude Fable 5.2 and Claude Fable 5.1, 5% on Claude Opus 5.5 and Claude Sonnet 5.5).
  See Pricing for cache writes, long-context, and per-platform pricing."
- "Claude API ID: Every Claude model ID is a pinned snapshot, including the dateless IDs used from the 4.6
  generation on."
- "Claude API alias: ... Dateless IDs are their own pinned snapshot; the alias row repeats them."
