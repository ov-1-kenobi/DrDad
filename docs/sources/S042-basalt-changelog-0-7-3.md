# S042 - Basalt docs/changelog/0.7.3.md - release 0.7.3 (jesdga95/basalt, branch main)

- Title: 0.7.3 (2026-12-10) - a patch release for Qwen4-35B-A3B: STQ packs for 12 and 16 GB cards, peer
  copies, NVFP4 K/V on tensor cores; Windows exit-hang fixes; Upgrading
- Publisher: the jesdga95/basalt repository on GitHub (MIT). Per S041 the same entry is carried by the
  GitHub Release of tag v0.7.3; that release page was not fetched.
- URL: https://raw.githubusercontent.com/jesdga95/basalt/main/docs/changelog/0.7.3.md
- Fetched: 2026-12-13
- Published: 2026-12-10 (the date printed at the top of the entry).
- Capture note: EXCERPT. Reproduced: the opening paragraph, the STQ highlight, the "Qwen4-35B-A3B"
  section's first bullet summarised, the "Server" section's "Start" bullet, and the whole "Upgrading"
  section. Every contributor name and user handle in parentheses has been REMOVED (shown as `[...]`),
  and the closing list of contributors is omitted, per the kit's no-personal-data rule; pull-request
  numbers are kept. Other highlights (parked conversations, peer copies, layer-split chains, 16-bit
  activations, NVFP4 K/V, short prompts, web console, disk tier, config comments, `--health-loading`,
  request fields) are reduced to their headings. ASCII only. The full entry is at the URL above.
- Captured for: Q5 of the 2026-12-12 topic (stability between 0.7 releases; when 16 GB cards got a pack
  sized for them; Windows fixes).

---

# 0.7.3

2026-12-10. Taken from `main`. Build from source: [building](../building.md), or take a release archive ([platforms](../platforms.md#release-archives)). A patch release for Qwen4-35B-A3B: a peer card holds copies of the main card's experts and runs the tensor-core tiles, a layer split on two cards runs two chains of batch windows, resident and streamed NVFP4 and Q4_0 K/V run on the tensor-core attention, and short prompts fold into batched decode windows, and STQ packs bring it to 12 and 16 GB cards (#1887). Conversations parked in RAM are page-locked while they stay parked, the conversation cache's disk tier reports its own figures, the web console speaks Spanish, Russian and Chinese and has a new top bar, a Share card with a built-in Bench and a Chat drawer to try the loaded model, with Salty to ask about the server, and the dashboard's expert map animates the routing on every model (#2197, [...]). The `.basalt` format stays version 2 and the config stays version 2.

## Highlights (headings only, except the STQ item)

- Parked conversations stay in RAM [...] (#2115) - [body omitted; it ends: "On Windows the process's working-set minimum is derived from the bytes locked now, where it grew with every range of every park (#2115)."]
- A peer card holds copies of the main card's experts on Flash-Next and Qwen4-35B-A3B [...]
- Two chains of batch windows on a two-card layer split [...]
- Qwen4-35B-A3B decodes with 16-bit activations on every card. [...]
- Qwen4-35B-A3B's NVFP4 K/V runs on the tensor cores. [...]
- **Qwen4-35B-A3B STQ packs for small cards** (#1887, [...]). Native STQ-Trellis PAIR1 experts with `experts.layout` v8 per-expert support, so the model runs at 256K context on a 16 GB card and 32K on a 12 GB one. Older packs run unchanged.
- Short prompts fold into batched decode windows [...]
- The web console [...]
- The conversation cache's disk tier reports its own figures [...]
- Config files take line comments [...]
- `--health-loading 503` [...]
- Responses and chat requests [...]

## Qwen4-35B-A3B (summarised)

[Four bullets - peers and splits, decode, reads and slots, tests - list kernel and placement changes and
several race fixes: "races in the open-read claim set are fixed (...; #2054)" and "the drafter's last
`from_` read is guarded".]

## Server (one bullet kept)

- Start: a Python without the tokenizer's packages fails the model's checks, not the first request ([...]); Windows exits no longer hang on a `DllMain` deadlock or a zombie pipe, and the engine is not spawned twice ([...]); WSL2 falls back cleanly when `cudaHostAlloc` fails under the pinned budget ([...]); Arm64 reads a physical core from `thread_siblings_list` (#2105, [...]).

[... the other Server bullets, "Other models" and "Engine tools and docs" omitted. The last of those notes
community benchmark runs on v0.7.2, "mostly Qwen4-35B-A3B on RTX 5060 Ti, 5070, 5070 Ti and 5080 cards, an
RTX PRO 6000 and a GB10" ...]

## Upgrading

- **New flag and key:** `--health-loading 200|503` (config `health-loading`); read-only `GET /api/docs/search`, `GET /api/docs/read` and `GET /api/salty/config` for the console's Salty (behind the API key like the other `/api` routes); the request field `thinking_temperature`; `tool_choice` of type `allowed_tools` on `/v1/responses`; `//` line comments in a config file; `context_length` and `reasoning.supported_efforts` in `/v1/models` rows. [configuration](../configuration/index.md)
- **Changed behaviour:** `--conversation-cache-mib` holds parked K/V page-locked where the OS allows, so reclaim falls on the model's page cache and a cold prefill may wait on the disk a little longer; a peer beside Flash-Next or Qwen4-35B-A3B now holds copies and is refused only when its room is gone; MXFP8 experts are accepted on a peer; `--kv-resident` slots with `int8`, `k8v5`, `q4_0` and `nvfp4` K/V share batch windows.
- **`basalt-probe` is removed in the next release.** What it suggested is now picked by the engine (pool workers, the auto expert cache, swaps sized from the probed link) or measured by `basalt-bench`; the server's own link probes at start stay.
- **Removed:** the one-slot guess-ahead pipeline on a layer split; DeepSeek-V4.1-Flash's Q6_K proxy head (#1824), which was never a flag. No flag or config key is removed or renamed, and no pack changes version.

[... the list of contributors omitted ...]
