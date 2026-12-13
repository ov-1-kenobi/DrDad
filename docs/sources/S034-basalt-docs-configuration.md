# S034 - Basalt docs/configuration/index.md - Configuration reference (jesdga95/basalt, branch main)

- Title: Configuration reference - how settings are given, server options (host, port, api-key,
  grammar), context and KV cache, slots
- Publisher: the jesdga95/basalt repository on GitHub (MIT)
- URL: https://raw.githubusercontent.com/jesdga95/basalt/main/docs/configuration/index.md
- Fetched: 2026-12-13
- Published: undated. The page carries no date or version; read from branch `main` on 2026-12-13.
- Capture note: EXCERPT. The sections reproduced below are verbatim (ASCII rendering: a multiplication
  sign became `x`). Omitted: automatic settings, the sampling-default rows of the Server table after
  `force-call-on-reopen` (except the reasoning rows), the RoPE/YaRN rows, Model and GPUs, Expert cache
  and memory, Prompt processing, Drafting (except `suffix-draft` and `relaxed-drafting`), Stalled
  requests, Conversation cache, Vision and Control vectors. The full page is at the URL above.
- Captured for: Q4 of the 2026-12-12 topic (Basalt's server: default host and port, the API key,
  how the context limit is set and what it costs in memory, how a tool call is constrained).

---

# Configuration reference

Every setting: server options, engine flags, and the sampling fields.

## How settings are given

```sh
bin/basalt serve --config basalt_config.json [options]
bin/basalt serve MODEL.basalt [--python PY] [options]
```

- **Server options** (the Python server): model, address, port, slots, vision, logging. `--name value` on the command line.
- **Engine flags** (`bin/basalt --help`): context, KV, expert cache, prefill, speculation. Given like any flag; the server passes them
  on in order and asks the engine which it accepts.

A config file is one JSON object. Outside a quoted string, `//` starts a comment that runs to the end of the line.
`models` lists the models; `engine` applies to every model that takes it; `server` is shared:

```json
{ "version": 2, "models": [{ "model": "model.basalt", "kv": "int8" }],
  "engine": { "resident-experts": true }, "server": { "port": 8080 } }
```

- Where a setting goes in a config file: `server` is the `server` block, `entry` a model entry or the top-level `engine`,
  `engine` (an engine flag) the same places, `model entry` a model entry only.
- **Flash-Next** in the rows below names the `qwen4exp` engine, which also runs Qwen4-35B-A3B: a row for Flash-Next applies to both unless it names a value for one.
- Keys are flag names without dashes. Switches are `true`. A repeatable option (`allowed-host`, `cors-origin`, `image-url-host`,
  `image-dir`) takes a list. `model` paths are relative to the file.
- Numbers are strict. An integer flag or config value takes a whole number only: `8k`, `1e9`, `0x10` and `32768.0` are refused
  with `--X needs an integer within range`. A real-valued flag refuses `nan` and `inf`.
- [`basalt_config.schema.json`](basalt_config.schema.json) is the file's JSON Schema: the keys of each block and the type of each
  value, for an editor's completion and checks. The server's own checks of a value stay the server's.
- Precedence: command line, then config file, then defaults; `--model` and `--alias` do not go with `--config` (its entries name the models).
  A wrong block or an unknown name stops the start. `api-key` cannot be in a file.
- The defaults are the fastest settings that need no knowledge of the machine. The keys that change output or memory (8,192 context,
  fp16 KV) are kept for you to set.

## Server (excerpt)

| Setting | Where | Type, values | Default | What it does |
| --- | --- | --- | --- | --- |
| `model` | model entry | path | required | The `.basalt` file: weights, tokenizer, chat template, drafter, vision projector and default sampling. |
| `alias` | model entry | string | name in the file | The model name the API reports. |
| `host` | server | address | `127.0.0.1` | Listen address. `0.0.0.0` serves the network; never without `api-key`. |
| `port` | server | integer | `8080` | TCP port. |
| `web-host` | server | address | `127.0.0.1` | The page's listen address. Needs `web-port`. |
| `web-port` | server | integer, not `port` | none (one port) | The page's own port. The page, its data, `/status` and the model controls listen on `web-host`/`web-port` and the client APIs (`/v1/*`, Anthropic, Kobold, `/metrics`) on `host`/`port`; each answers 404 for the other's routes, `/health` answers on both, and `api-key` guards both. Omitted: one port serves everything. |
| `api-key` | command line | string | none | Require this key on `/v1/*` (`Authorization: Bearer` or `x-api-key`). Command line only. |
| `api-key-file` | command line | path | none | Read that key from the first line of this file, which keeps it out of the process list. Not with `api-key`. Command line only. |
| `allowed-host` | server | string, repeatable | none | Also answer to this `Host` name; `"*"` turns the check off. |
| `cors-origin` | server | string, repeatable | none | Let web pages from this origin call `/v1/*`. |
| `fit-max-tokens` | entry | switch | off | Clamp `max_tokens` to the remaining context instead of a 400. |
| `lazy` | server | switch | off | Start unloaded; load on the first request. Drops a sidecar encoder. |
| `max-payload-mib` | server | MiB | `256` | Largest request body the server reads; a bigger one gets a 413. |
| `grammar` | entry | switch (`--no-grammar`) | on | Hold tool calls and JSON formats (`json_object`, `json_schema`) to their schema inside the engine. Without it, other JSON formats are refused with 400. |
| `health-loading` | server | `200` or `503` | `200` | The answer of `GET /health` while a model loads (the start-up load, a swap, a wake): `200` answers 200 with `"loaded": false` and the load's percent; `503` answers 503 with the same fields plus `progress` (0..1) and `message`, for a proxy in front that takes any 200 as ready. |
| `gbnf-grammar` | server | `on`, `off` | off | `on`: a request on any generation API may hold its text to its own `grammar` (GBNF) or `grammar_schema` (a JSON schema); off: such a request gets a 400. The grammar of tools and response formats is `grammar`'s either way. |
| `session-headers` | server | comma-separated header names | none | HTTP headers read first for a request's session id, before the built-in list (`x-opencode-session-id`, `x-session-id`, `x-claude-code-session-id` and others); the request body's `session_id` comes last. The id picks the slot that keeps the conversation. |
| `force-call-on-reopen` | server | switch | off | For a model that thinks in blocks: when tools are offered and it opens a second thinking block before saying anything or calling a tool, close the block and force a call, as `tool_choice` `required` would. Off: the model decides. |
| `reasoning-effort` | entry | `none`, `low`, `medium`, `high`, `xhigh` or `max` | unset (the template's default) | Reasoning effort for requests that name no effort, thinking switch or budget. |
| `reasoning-budget-tokens` | entry | integer | `0` | Thinking budget for requests that name none. A request's own value wins. |

### Allowed tools in Responses requests

`/v1/responses` accepts `tool_choice` with `type: "allowed_tools"` and `mode: "auto"` or `"required"`.
List names and types of function or custom tools declared in the same request. For a tool in a
namespace, supply its `namespace` alongside its `name`. The server offers only these tools to the model.

## Context and KV cache (excerpt)

| Setting | Where | Type, values | Default | What it does |
| --- | --- | --- | --- | --- |
| `max-context` | engine | tokens | 8192 | Longest context. Every slot reaches it. The KV cache grows with it. |
| `kv` | engine | Flash-Next and Qwen4-35B-A3B: `fp16`, `int8`, `nvfp4`, `k8v4`, `k8v5` (experimental); DeepSeek: `fp8`, `fp16`; Qwen3.8-27B: `fp16`, `int8`, `nvfp4`, `k8v5` (experimental); Qwen3.6-35B-A3B: `fp16`, `int8`, `nvfp4`, `k8v5` (experimental); Hy4-flash: `fp16`, `fp8`, `f32`; Inkling 2 Mini: `fp16`, `fp8`, `int8`, `nvfp4`; ERNIE-5.5-Flash: `fp8`, `fp16` | Flash-Next `fp16`, Qwen4-35B-A3B `fp16`, DeepSeek `fp8`, Qwen3.8-27B `fp16`, Hy4-flash `fp16`, Inkling 2 Mini `fp16`, ERNIE-5.5-Flash `fp8` | KV storage. Qwen3.8-27B: `int8` takes about half of `fp16`'s memory per position, `nvfp4` about a quarter, on one card and not with `kv-resident`. Flash-Next and Qwen4-35B-A3B: `int8` halves VRAM (recommended for Qwen4-35B-A3B; `fp16`, `int8` and `nvfp4` are the measured values, [guide](../models/qwen4-35b-a3b.md#memory-and-cards)); `nvfp4` is 4-bit after rotation (E2M1 codes with an E4M3 scale per 16 values), about half of `int8`'s memory, and shares windows resident or streamed; `k8v4` keeps K int8 and V 4-bit (816 bytes per cell against `int8`'s 1,056); `k8v5` rotates both sides and packs K as Q8_0 and V as Q5_1 (Flash-Next 928 bytes per cell, 45.3% of fp16; Qwen3.8-27B 29 KiB per position against `int8`'s 33; Qwen3.6-35B-A3B 9.1 KiB against 10.3); `k8v4` does not run with `kv-resident`, and `k8v5` keeps every cell on one card. [... DeepSeek, Hy4-flash, Inkling 2 Mini and ERNIE-5.5-Flash details omitted ...] A model refuses the other's values. |
| `kv-resident` | engine | cells (Flash-Next and Qwen4-35B-A3B: min 20,480) or `0` | 0 | Qwen3.8-Flash-Next, Qwen4-35B-A3B and Qwen3.8-27B. Keep N cells of KV in VRAM and the rest in pinned RAM. Flash-Next and Qwen4-35B-A3B: each slot streams its own K/V this way; `int8`, `k8v5` and `nvfp4` slots share batch windows, and the output is bitwise the resident cache's. [... Qwen3.8-27B detail omitted ...] |

## Drafting (excerpt)

| Setting | Where | Type, values | Default | What it does |
| --- | --- | --- | --- | --- |
| `suffix-draft` | engine | tokens | 3 (`0` = the drafter only) | Every model but GLM. Prompt lookup: fill a window from an earlier repeat of at least N tokens. Its index takes host RAM by `max-context`: 64 MiB per slot at 262,144 tokens. |
| `relaxed-drafting` | engine (`[P]`) | `true` or 0 to 1 | off | Flash-Next only. **Changes output.** Under sampling, keeps a draft the model gives probability P or more. Greedy, `logit_bias`, JSON and tool calls stay exact. |

## Slots

| Setting | Where | Type, values | Default | What it does |
| --- | --- | --- | --- | --- |
| `max-running` | entry | 1..64 | 1 | The most requests that run at once, vLLM's `max_num_seqs` (running.md). 1 given is the same as leaving it out, on every model. The batch windows and the slots' shared buffers are sized for it at start, so more slots reserve more memory. Slots come from the model's KV pool, made beside one conversation of the whole `max-context`, on one card or several: a card that cannot hold them all beside it gets fewer (the start log says how many), never a smaller context. GLM and ERNIE run one slot and refuse it. |
| `kv-pool` | entry | true, `"full"` or a token count | true | A model with a KV pool backs every slot's cells from one pool, each slot reaching the whole `max-context`. `true`: it grows and shrinks with the conversations. A count (`300000`, `"300k"`, `"1M"`): that many tokens of KV held from start, a floor; above it the pool grows and shrinks as with `true`. `"full"`: each of `max-running` slots holds its whole `max-context`, all allocated at start and never trimmed (`max-running` 1 holds one). A floor that does not fit is refused with the largest count that does. |

## Conversation cache (one paragraph)

Each idle batch slot keeps its own conversation in RAM outside the `conversation-cache-mib` budget, one image per slot (and up to `conversation-cache-slots` images when the RAM is there), so a host sizing the cache needs the budget plus those images. In all, parked RAM stays under `conversation-cache-mib` plus the larger of `conversation-cache-mib` and one image per batch slot (`max-running` x the largest image): twice the budget when images are small, the budget plus those images when they are not.
