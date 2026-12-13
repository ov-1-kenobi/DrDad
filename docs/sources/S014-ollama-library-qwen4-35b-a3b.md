# S014 - Ollama library: qwen4:35b-a3b (model page for the tag)

- URL: https://ollama.com/library/qwen4:35b-a3b
- Publisher: Ollama (ollama.com model library)
- Fetched: 2026-12-13 (ingest_url)
- Published: 2026-12-12 - DERIVED. The page prints only relative dates: the model family header says
  "Updated yesterday" (2026-12-12 relative to the fetch), and both runtime variants of this tag say
  "Updated 1 week ago" (about 2026-12-06; the exact day is not printed).
- Capture note: the page was HTML; ingest_url extracted the visible text. Whitespace, navigation and
  the image-upload widget were dropped; long JSON layers are shown on the page TRUNCATED (the page
  itself cuts them) and are reproduced here only as far as the page shows them. Non-ASCII separators
  (middle dots) were replaced with "|". Nothing else was changed.

## Header

- Name: qwen4:35b-a3b
- Downloads: 1.2M
- Updated: yesterday
- Description: "Qwen 4 is Alibaba's newest open model, is fast and efficient, built for long, multi-step
  work like coding, agents and everyday knowledge tasks."
- Capability badges: vision | tools | thinking

## Usage shown

    ollama run qwen4:35b-a3b

    curl http://localhost:11434/api/chat \
      -d '{
        "model": "qwen4:35b-a3b",
        "messages": [{"role": "user", "content": "Hello!"}]
      }'

(Python and JavaScript snippets with the same model name were also shown.)

## Details (the tag has two runtime variants)

### Variant 1 - runtime: mlx

- Updated 1 week ago
- Digest and size: 8669a5d169d3 | 36GB
- Layers listed (name / size; content truncated by the page):
  - json `{"task":"image-text-to-text"}` - 29B
  - json (generation config: bos_token_id 248044, do_sample true, eos_token_id [248046, 248044],
    pad_token_id 248...) - 201B
  - json (`"producer": {"name": "modelopt", "version": "0.49.0rc1.dev69+..."}`, `"quantization": {...`
    - quantization scheme cut off by the page) - 103kB
  - params (`min_p 0, presence_penalty 0, repeat_penalty 1, temperature 1, top...` - cut off) - 92B
  - json (image processor: size longest_edge 16777216, shortest_edge 65536, patch_size 16, ...) - 476B
  - json (`"processor_class": "Qwen4VLProcessor"`, ...) - 132B
  - json (video processor: size longest_edge 25165824, shortest_edge 4096, patch_size 16, ...) - 471B
  - json (tokenizer config, `<|endoftext|>` = 248044, ...) - 7.3kB
  - json (tokenizer, version 1.0, ...) - 13MB
  - license: Apache License Version 2.0, January 2004 - 11kB
  - json (config: architectures ["Qwen4MoeForConditionalGeneration"], image_token_id 248056, ...) - 157kB
- 1466 tensors | 36GB

### Variant 2 - runtime: llamacpp

- Updated 1 week ago
- Digest and size: 2590105c1e3f | 37GB
- Layers listed:
  - model: arch qwen4exp | parameters 56.4B | quantization Q4_K_M - 36GB
  - projector: arch clip | parameters 447M | quantization BF16 - 903MB
  - license: Apache License Version 2.0, January 2004 - 11kB
  - params (`draft_num_predict 4, min_p 0, presence_penalty 0, repeat_penalty 1, ...` - cut off) - 114B

## Readme (as shown on the page)

Qwen4-35B-A3B is a fast, efficient open model from Alibaba, built for long, multi-step work like
coding, agents and everyday knowledge tasks.

### Highlights

- **Efficient architecture:** a hybrid of linear and sparse attention gives faster inference and a
  much smaller cache on long inputs, with a native 1M-token context window.
- **Long, multi-step work:** stronger at sustained tasks across knowledge work, and at coding visual
  and creative work such as frontend development, 3D modeling and games.
- **Token efficiency:** fewer rounds per task and more concise thinking at every effort level.
- **Adjustable thinking:** four reasoning effort levels: xhigh, high (default), low and off.

### Benchmarks

Qwen compares Qwen4-35B-A3B with its Qwen 3.8 models and Inkling2 Mini on coding, agent,
professional-work and reasoning benchmarks. (Shown as an image; not captured.)

### Reference

- **Hugging Face:** [Qwen4-35B-A3B](https://huggingface.co/Qwen/Qwen4-35B-A3B) |
  [Qwen4-35B-A3B-FP8](https://huggingface.co/Qwen/Qwen4-35B-A3B-FP8)
- **License:** Apache 2.0

## Not on this page

- No minimum Ollama version is printed.
- No default context (num_ctx) is visible: the params layers are cut off by the page before any
  num_ctx key would appear, if there is one.
