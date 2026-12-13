# S015 - Ollama library: qwen4 tags (all tags, sizes, context, input)

- URL: https://ollama.com/library/qwen4/tags
- Publisher: Ollama (ollama.com model library)
- Fetched: 2026-12-13 (ingest_url)
- Published: 2026-12-12 - DERIVED. The page prints only relative dates: "Updated yesterday" for the
  model family (2026-12-12 relative to the fetch); the newest tag (dflash2-nvfp4) says "yesterday",
  the other seven "1 week ago" (about 2026-12-06; the exact day is not printed).
- Capture note: the page was HTML; ingest_url extracted the visible text, which repeats every row
  twice (desktop and mobile layouts). Shown here once per tag, as a table. Non-ASCII separators
  (bullets, middle dots) were dropped. Nothing else was changed. The model overview page
  https://ollama.com/library/qwen4 (fetched the same day) shows the same eight rows and the same
  readme as S014; it was not kept as a separate source.

## Header

- Name: qwen4 | 1.2M downloads | Updated yesterday
- Description: "Qwen 4 is Alibaba's newest open model, is fast and efficient, built for long, multi-step
  work like coding, agents and everyday knowledge tasks."
- Capability badges: vision | tools | thinking

## Tags ("8 models")

| tag | digest | size | context | input | runtime badge | updated |
|-----|--------|------|---------|-------|---------------|---------|
| qwen4:latest | 459a8d86cc84 | 36GB - 37GB | 1M | Text, Image | (none) | 1 week ago |
| qwen4:35b-a3b | 459a8d86cc84 | 36GB - 37GB | 1M | Text, Image | (none) | 1 week ago |
| qwen4:35b-a3b-dflash2-nvfp4 | 43527c09f44f | 37GB | 1M | Text, Image | MLX | yesterday |
| qwen4:35b-a3b-q4_K_M | 2590105c1e3f | 37GB | 1M | Text, Image | (none) | 1 week ago |
| qwen4:35b-a3b-bf16 | bf3b630c1161 | 114GB | 1M | Text, Image | (none) | 1 week ago |
| qwen4:35b-a3b-gguf-bf16 | 4e15af4fac86 | 114GB | 1M | Text, Image | (none) | 1 week ago |
| qwen4:35b-a3b-mlx-bf16 | c1783596f440 | 114GB | 1M | Text, Image | MLX | 1 week ago |
| qwen4:35b-a3b-nvfp4 | 3586b16b4539 | 36GB | 1M | Text, Image | MLX | 1 week ago |

Each row is labelled on the page as "<digest> - <size> - 1M context window - Text, Image input -
<updated>". `latest` and `35b-a3b` share one digest. The digest of the llamacpp variant of
`35b-a3b` on its own page (S014) is 2590105c1e3f, the same as `35b-a3b-q4_K_M` here.
