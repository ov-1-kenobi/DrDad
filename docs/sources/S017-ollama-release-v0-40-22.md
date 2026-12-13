# S017 - Ollama release v0.40.22 (GitHub release notes)

- URL: https://github.com/ollama/ollama/releases/tag/v0.40.22
- Publisher: Ollama (ollama/ollama repository, GitHub release created by the project's release
  automation)
- Fetched: 2026-12-13 (ingest_url)
- Published: 2026-12-05 - the page says "released this 05 Dec 16:41" with no year; the year 2026 is
  inferred (it follows v0.40.21 of 04 Dec, and the fetch is 2026-12-13). Marked "Latest" at fetch
  time.
- Capture note: the page was HTML; ingest_url extracted the visible text. GitHub chrome and the
  list of people who reacted were REMOVED on purpose (personal data). Line breaks inside bullets
  were rejoined. Nothing else was changed.

## Release notes (body)

### Conversation paging

Ollama's MLX runtime now pages inactive conversations to disk and restores them when you come back.
Returning to a long chat after the model was unloaded, another model was used, or Ollama restarted,
picks up from the last saved checkpoint instead of reprocessing the prompt.

Paging is automatic and bounded: unused conversations expire after 24 hours and can use up to 10% of
the filesystem, while Ollama keeps at least 5% of the disk free. To change the size, expiration, or
location, or to turn paging off, see the FAQ.

### DeepSeek V4.1 Flash

DeepSeek's deepseek-v4.1-flash is now supported locally in Ollama on Apple hardware. It is a
multimodal mixture-of-experts model with a one-million-token context window, and requires at least
300 GB of VRAM. (512G Mac Studio recommended)

    ollama run deepseek-v4.1-flash

### What's Changed

- Inkling 2 Mini performance improvements on MLX
- Improved concurrency performance for drafting models on MLX
- MLX models now honor stop sequences, ending generation at the first match with done reason stop
- The Go SDK and desktop app report an interruption when a chat or generate stream ends before done,
  instead of showing a truncated reply as complete
- ollama run now sets thinking levels from the model's capabilities, so Qwen4 offers off, low, high,
  and xhigh
- ollama launch with Claude now uses the context size Ollama allocated for automatically sized local
  models
- EmbeddingGemma 2 image embeddings now use the reference 280-token budget, improving their
  similarity to the original model
- Malformed registry responses can no longer crash the server during pull or push
- Molmo 3 ends the turn instead of generating to the token limit when a chat reply starts a pointing
  response
- The desktop app's chat sidebar opens immediately with long histories
- Added B300 (sm103) support to the Windows CUDA build, and updated MLX and llama.cpp

Full Changelog: v0.40.21...v0.40.22

## Other facts on the page

- Commit: e6d2dbc (signed, verified)
- 11 commits to main since this release (at fetch time)
- Assets: 18 (not listed)
