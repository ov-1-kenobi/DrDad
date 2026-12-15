# S081 - Claude Platform docs - Pricing (excerpt): model prices, prompt caching, batch, long context

- Title: Pricing - Claude Platform Docs
- Publisher: Anthropic (the vendor's own API documentation at platform.claude.com)
- URL: https://platform.claude.com/docs/en/about-claude/pricing (fetched as the markdown form
  https://platform.claude.com/docs/en/about-claude/pricing.md)
- Fetched: 2026-12-15
- Published: undated - the page carries no date or version. It says: "For the most current pricing
  information, see the Claude pricing page" (https://claude.com/pricing), which was NOT fetched.
- Capture note: EXCERPT, ASCII-rendered (curly apostrophes straightened). Kept: the model pricing table
  rows for the four current models (plus the rows their footnotes name), the footnotes and definitions, the
  prompt-caching multipliers, the batch rows for the four models, long-context, data-residency and
  fast-mode wording. Left out: older-model rows, cloud-platform/CCU billing, tool-use token counts,
  Managed Agents, FAQ. The raw ingest (whole page) was written to
  `docs/web/https---platform-claude-com-docs-en-about-claude-pricing-md-eb689466.md`.
- Captured for: R-spend-prices - Anthropic's current API prices (USD per MTok: input, output, cache read,
  5m and 1h cache write) for claude-fable-5-2, claude-opus-5-5, claude-sonnet-5-5, claude-haiku-5-5.
  The page names models by display name (Claude Fable 5.2, ...); the id mapping is in S082.

---

"This page provides detailed pricing information for Anthropic's models and features. All prices are in USD."

## Model pricing (excerpt of the table)

| Model | Base input tokens | 5m cache writes | 1h cache writes | Cache hits and refreshes | Output tokens |
| :---- | :---- | :---- | :---- | :---- | :---- |
| Claude Fable 5.2 | $8 / MTok | $10 / MTok | $16 / MTok | $0.20 / MTok(1) | $40 / MTok |
| Claude Mythos 5.2 (limited availability) | $8 / MTok | $10 / MTok | $16 / MTok | $0.20 / MTok(1) | $40 / MTok |
| Claude Opus 5.5 | $4 / MTok | $5 / MTok | $8 / MTok | $0.20 / MTok(2) | $20 / MTok |
| Claude Sonnet 5.5 | $2 / MTok | $2.50 / MTok | $4 / MTok | $0.10 / MTok(2) | $10 / MTok |
| Claude Haiku 5.5 (for prompts up to 100,000 tokens) | $0.10 / MTok | $0.125 / MTok | $0.20 / MTok | $0.01 / MTok | $0.50 / MTok |
| Claude Haiku 5.5 (for prompts over 100,000 tokens) | $0.50 / MTok | $0.625 / MTok | $1 / MTok | $0.05 / MTok | $2.50 / MTok |

"(1) Cache hits and refreshes on Claude Fable 5.2, Claude Mythos 5.2, Claude Fable 5.1, and Claude Mythos 5.1
are priced at 0.025x the base input price."

"(2) Cache hits and refreshes on Claude Opus 5.5 and Claude Sonnet 5.5 are priced at 0.05x the base input price."

"All other models use the standard 0.1x multiplier."

Definitions on the page:
- "MTok: Million tokens. $5 / MTok is $5 for every million tokens."
- "5m cache writes: Writing a prompt prefix to the 5-minute prompt cache."
- "1h cache writes: Writing a prompt prefix to the 1-hour prompt cache."
- "Cache hits and refreshes: Reading a prompt prefix from the prompt cache, which also refreshes it."

"Claude 4.7 and later models and Claude Mythos Preview use a newer tokenizer ... This tokenizer produces
approximately 30% more tokens for the same text."

## Prompt caching (excerpt)

| Cache operation | Multiplier | Duration |
| ----- | ----- | ----- |
| 5-minute cache write | 1.25x base input price | Cache valid for 5 minutes |
| 1-hour cache write | 2x base input price | Cache valid for 1 hour |
| Cache read (hit) | 0.1x base input price on most models | Same duration as the preceding write |

| Model | Cache hit multiplier | Cache hit price per million tokens |
| ----- | ----- | ----- |
| Claude Fable 5.2 and Claude Mythos 5.2 | 0.025x | $0.20 USD |
| Claude Opus 5.5 | 0.05x | $0.20 USD |
| Claude Sonnet 5.5 | 0.05x | $0.10 USD |
| All other models | 0.1x | See Model pricing |

"These multipliers stack with other pricing modifiers, including the Batch API discount and data residency."

## Data residency (excerpt)

"For Claude 4.6 and later models, specifying US-only inference through the inference_geo parameter incurs a
1.1x multiplier on all token pricing categories, including input tokens, output tokens, cache writes, and cache
reads. On Claude Haiku 5.5, the multiplier also applies to the higher prices for prompts over 100,000 tokens
... Global routing (the default) uses standard pricing."

## Fast mode (excerpt)

Available for Claude Fable 5.2, Claude Mythos 5.2, Claude Opus 5.5 and Claude Opus 5. "Fast mode pricing
applies across the full context window, including requests over 200k input tokens."

| Model | Input | Output |
| ----- | ----- | ----- |
| Claude Fable 5.2 | $16 USD / MTok | $80 USD / MTok |
| Claude Opus 5.5 | $8 USD / MTok | $40 USD / MTok |

"Prompt caching multipliers apply on top of fast mode pricing." "Fast mode is not available with the Batch API."

## Batch processing (excerpt)

"The Batch API allows asynchronous processing of large volumes of requests with a 50 percent discount on both
input and output tokens."

| Model | Batch input | Batch output |
| :---- | :---- | :---- |
| Claude Fable 5.2 | $4 / MTok | $20 / MTok |
| Claude Opus 5.5 | $2 / MTok | $10 / MTok |
| Claude Sonnet 5.5 | $1 / MTok | $5 / MTok |
| Claude Haiku 5.5 (for prompts up to 100,000 tokens) | $0.05 / MTok | $0.25 / MTok |
| Claude Haiku 5.5 (for prompts over 100,000 tokens) | $0.25 / MTok | $1.25 / MTok |

## Long context pricing (excerpt)

"Claude 4.6 and later models (except Claude Haiku 5.5) and Claude Mythos Preview include the full 1M token
context window at standard pricing. (A 900k-token request is billed at the same per-token rate as a 9k-token
request.) Prompt caching and batch processing discounts apply at standard rates across the full context window."

"Claude Haiku 5.5 is priced by prompt length: a request whose prompt is over 100,000 tokens pays higher prices.
A request's prompt length counts all of its input tokens, including cache reads and cache writes. Each request
is priced on its own: a request over the threshold pays the higher prices even when part of its prompt is a
cache hit, and earlier requests keep the prices they were billed at."

## Discount stacking (FAQ, excerpt)

"Batch API and prompt caching discounts can be combined."
