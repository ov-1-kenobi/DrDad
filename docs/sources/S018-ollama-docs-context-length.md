# S018 - Ollama docs: Context length

- URL: https://docs.ollama.com/context-length
- Publisher: Ollama (docs.ollama.com, the project's own documentation site)
- Fetched: 2026-12-13 (ingest_url)
- Published: undated - the page shows no date or version.
- Capture note: the page was HTML; ingest_url extracted the visible text. The site navigation line
  and a keyboard-shortcut glyph were dropped; line breaks were restored. Nothing else was changed.

## Page text

Context length is the maximum number of tokens that the model has access to in memory.

Ollama defaults to the following context lengths based on VRAM:

- < 24 GiB VRAM: 4k context
- 24-48 GiB VRAM: 32k context
- >= 48 GiB VRAM: 256k context

Tasks which require large context like web search, agents, and coding tools should be set to at
least 64000 tokens.

### Setting context length

Setting a larger context length will increase the amount of memory required to run a model. Ensure
you have enough VRAM available to increase the context length.

Cloud models are set to their maximum context length by default.

#### App

Change the slider in the Ollama app under settings to your desired context length.

#### CLI

If editing the context length for Ollama is not possible, the context length can also be updated
when serving Ollama.

    OLLAMA_CONTEXT_LENGTH=64000 ollama serve

### Check allocated context length and model offloading

For best performance, use the maximum context length for a model, and avoid offloading the model to
CPU. Verify the split under PROCESSOR using ollama ps.

    ollama ps

    NAME             ID              SIZE      PROCESSOR    CONTEXT    UNTIL
    gemma4:latest    c6eb396dbd59    9.6 GB    100% GPU     131072     2 minutes from now
