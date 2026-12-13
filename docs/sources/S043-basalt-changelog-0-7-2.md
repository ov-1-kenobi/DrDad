# S043 - Basalt docs/changelog/0.7.2.md - release 0.7.2 (jesdga95/basalt, branch main)

- Title: 0.7.2 (2026-12-08) - the 8-bit Qwen4-35B-A3B pack, faster decode with experts in RAM, kernel and
  stability fixes, Windows items; Upgrading (`--max-running` defaults to 1) and Known issues
- Publisher: the jesdga95/basalt repository on GitHub (MIT). Per S041 the same entry is carried by the
  GitHub Release of tag v0.7.2; that release page was not fetched.
- URL: https://raw.githubusercontent.com/jesdga95/basalt/main/docs/changelog/0.7.2.md
- Fetched: 2026-12-13
- Published: 2026-12-08 (the date printed at the top of the entry).
- Capture note: EXCERPT. Reproduced: the opening paragraph, the highlights on the 8-bit pack (first and
  last sentence) and on a lone request with experts in RAM, the "Kernels and stability" bullet, the
  Windows bullets, and the whole "Upgrading" and "Known issues" sections. Every contributor name and user
  handle in parentheses has been REMOVED (shown as `[...]`) and the closing list of contributors is
  omitted, per the kit's no-personal-data rule; pull-request and issue numbers are kept. A plus-minus sign
  was rendered `+/-`. Everything else is omitted. The full entry is at the URL above.
- Captured for: Q5 of the 2026-12-12 topic (stability between 0.7 releases: breaking changes, fixes,
  open issues; Windows items).

---

# 0.7.2

2026-12-08. Taken from `main`. Build from source: [building](../building.md), or take a release archive ([platforms](../platforms.md#release-archives)). A patch release with a new pack: Qwen4-35B-A3B has an 8-bit pack (MXFP8 routed experts, Q8_0 projections) published beside the NVFP4 one, its prompt path and its batched decode run more kernels and more K/V formats, a lone request on a card with experts in RAM decodes faster (#1248), parked conversations can go to disk without stopping the other slots, and Qwen4-35B-A3B's layer split gets an elastic KV and adaptive expert swaps. Contributors added DeepSeek-V4.1-Flash's STQ packs, Windows on Arm64 and the DMTP drafter. `--max-running` now defaults to 1 on every model (Upgrading). The `.basalt` format stays version 2 and the config stays version 2.

## Highlights (excerpt)

- **The 8-bit Qwen4-35B-A3B pack.** `Qwen4-35B-A3B-MXFP8.basalt` is published beside the NVFP4 pack on [Hugging Face](https://huggingface.co/jesdga/Qwen4-35B-A3B-Basalt). [...] Quality suite v2, all kinds: KLD 0.0390 +/- 0.0020 and top-1 95.37% against 0.0711 and 93.67% for the NVFP4 pack. [...] A 5090 holds about 86% of the pack's experts; a 96 GB card holds all of them. [...] It runs on one card: a peer card or a layer split is refused at start for MXFP8 experts.
- **A lone request with experts in RAM decodes faster** (#1248, [...]). On a card without a peer, every batch window sent a share of the missed experts over PCIe beside the CPU pool and lost: the copy waited on the routing and the experts waited on the copy. Flash-Next with experts in RAM decoded 8 to 18% slower alone and about 10% slower with two or three requests; the pool now computes every miss. A first slot's solo window graphs also have their room in the start's plan, not the reserve, so a `--kv-resident` start no longer runs batch windows of one without a line saying so.

[... the other highlights omitted ...]

## Qwen4-35B-A3B (one bullet kept)

- Kernels and stability: the fp16 decode attention issues its loads before its stores (#1489, [...]); barrier, claim-slot and combine-order races found by review are fixed ([...]); a sticky CUDA error names where it first surfaced; the cache regrows after the KV maps on paged drivers (#1775, [...]).

[... the section's other bullets, including "Fix: a pack with native (GGUF) dense projections and an int8
indexer copy read an unfilled activation plane" (seen in a test pack; "neither published pack has it"),
omitted ...]

## Other models (one bullet kept)

- **Inkling 2 Mini:** expert placement is replanned when the start's KV budget falls short (#1698, [...]); a WDDM out-of-memory from `cuMemSetAccess` no longer wedges the load (#1728, [...]).

## Engine, tools and docs (one bullet kept)

- **Windows and Arm64:** Windows on Arm64 packages (#1477); a pipe wait polls every millisecond; the loading watchdog names the memory source (#1924, [...]); the frozen decode hashes have a second set for MSVC's draws ([...]); an integrated GPU's free memory is the host's available memory, cgroup limit included ([...]); the FFmpeg runtime libraries are in the Docker image (#1837, [...]); `convert.py --drafter` runs on Windows (#1741, [...]).

## Upgrading

- **`--max-running` defaults to 1 on every model.** A server that served several requests at once by default now needs `--max-running N` (config `"max-running"`, up to the model's most, 64 on most); a start pays only for the slots it is given, so 8 slots reserve less than 64. `--max-running 1` is the same as leaving it out. [running](../running.md)
- **Qwen4-35B-A3B: the 8-bit pack is a new download** (`Qwen4-35B-A3B-MXFP8.basalt`), for a card with the VRAM for it; the NVFP4 pack is unchanged and still the default. Build it yourself with the command above.
- New flags: `--script-filter`, `--thinking-max-codeblocks`, `--conversation-cache-disk-queue-mib`, `--conversation-cache-disk-min-tokens`, `--conversation-cache-prefault-mib`, `--vision-exe`, `--drafter dmtp`; `--kv-resident` and `--mtp-window` now name Qwen4-35B-A3B. No flag or config key is removed or renamed. [configuration](../configuration/index.md)
- Packs with `experts.layout` v8 (STQ) or a `dmtp` section are refused or ignored by an older engine as the [file changes](../basalt-file-changelog.md) say; every older pack runs unchanged.

## Known issues

- **Qwen3.8-Flash-Next with experts in RAM** ([#1587](https://github.com/jesdga95/basalt/issues/1587)): the staged share that cost 8 to 18% alone is gone ([#1248](https://github.com/jesdga95/basalt/issues/1248) is fixed), and the AVX-2 tile fix landed in 0.7.1, but a verify window of a pack without `dense_i8` or `hc_fp8` still costs more than on 0.6.2 at the same expert residency (about 1 ms of a 43 ms window, in the dense kernels' native forms), and the issue stays open.
- **MXFP8 experts run on one card only:** a peer card (`--gpu-mode peer`) or a layer split is refused at start, and the prompt path streams every expert from 4,096 tokens on a card that cannot hold them all.

[... the list of contributors omitted ...]
