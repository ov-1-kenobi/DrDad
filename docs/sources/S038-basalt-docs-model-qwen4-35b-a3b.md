# S038 - Basalt docs/models/qwen4-35b-a3b.md - Qwen4-35B-A3B (jesdga95/basalt, branch main)

- Title: Qwen4-35B-A3B - the pack and its forms, the community STQ packs for 16/12/8 GB cards, settings,
  memory and cards
- Publisher: the jesdga95/basalt repository on GitHub (MIT)
- URL: https://raw.githubusercontent.com/jesdga95/basalt/main/docs/models/qwen4-35b-a3b.md
- Fetched: 2026-12-13
- Published: undated. The page carries no date or version of its own; read from branch `main` on
  2026-12-13. It quotes a measurement "on v0.7.2" and describes the STQ packs that the 0.7.3 changelog
  (S042, 2026-12-10) introduces, so it is at least as new as 0.7.3.
- Capture note: EXCERPT. The sections "Pack", "Community STQ packs", "Settings" and "Memory and cards"
  are reproduced verbatim, with two ASCII renderings (an en dash in "11.5-13.6" and "20-39" became `-`).
  One link to a contributor's personal fork at the end of "Memory and cards" is replaced by a note.
  The sections "Architecture", "Chat", "Images and video", "Drafting", "Speed" and "KV cache formats" are
  omitted except for one sentence of the last (kept below). The text extraction also dropped every
  angle-bracketed token on the page (the control-token names in "Chat"), which is one more reason that
  section is not reproduced. The full page is at the URL above.
- Captured for: Q5 of the 2026-12-12 topic (whether a 16 GB card runs a Qwen4-35B-A3B pack, at which
  quantisation, and what happens to the experts that do not fit).

---

# Qwen4-35B-A3B

Qwen's first Qwen4 release, on the Qwen4-Exp architecture (`qwen4exp`, the one [Flash-Next](qwen38-flash-next.md) runs) at its own
widths. Runs on one Blackwell GPU with the same command as any model: `basalt serve PACK`. What it supports next to the others:
[models](index.md). Rounding and quality: [precision](../precision/qwen4-35b-a3b.md).

## Pack

One `.basalt` file, built from the official BF16 checkpoint ([Qwen/Qwen4-35B-A3B](https://huggingface.co/Qwen/Qwen4-35B-A3B))
and RadixArk's DFlash 2 drafter:

- Download: [Hugging Face](https://huggingface.co/jesdga/Qwen4-35B-A3B-Basalt) (`hf download jesdga/Qwen4-35B-A3B-Basalt Qwen4-35B-A3B-NVFP4.basalt --local-dir models`).
- For cards with room for it (a 96 GB card holds every expert): `Qwen4-35B-A3B-MXFP8.basalt` in the same repository, MXFP8 experts and Q8_0 dense projections, closer to BF16 (KLD 0.0390 against 0.0711) and slower ([precision](../precision/qwen4-35b-a3b.md#8-bit-packs-on-one-ruler)).
- Build it: [model file](../model-file/qwen4-35b-a3b.md).

Routed experts are NVFP4, rounded against statistics of the inputs each expert sees (weighted scales with error feedback); the
dense projections are int8 rows with one FP32 scale each, and the decode windows' output head an int8 copy of the same kind; the
hyper-connections are read as FP8 rows (E4M3, one BF16 scale each); the n-gram table is IQ4_NL, which is most of the file and is read from the
SSD (or from RAM with `--ple-io ram`); the vision tower, the MTP drafter with its draft vocabulary and the DFlash 2 drafter are
inside. Every stage and its quality cost: [precision](../precision/qwen4-35b-a3b.md).

Other sources convert with `convert.py --checkpoint`: RadixArk's NVFP4 checkpoint
([RadixArk/Qwen4-35B-A3B-NVFP4](https://huggingface.co/RadixArk/Qwen4-35B-A3B-NVFP4), calibrated expert scales) keeps its expert codes
and scales, and Qwen's FP8 checkpoint ([Qwen/Qwen4-35B-A3B-FP8](https://huggingface.co/Qwen/Qwen4-35B-A3B-FP8), block FP8 experts)
is dequantized and rounded to NVFP4 once.

EXL3 packs are converted locally from ExLlamaV3's EXL3 quants and not published: [model file](../model-file/qwen4-35b-a3b.md#qwen4-35b-a3b-exl3-pack), [precision](../precision/exl3.md).

### Community STQ packs

STQ-Trellis (`PAIR1`, `experts.layout` v8) packs quantize each routed expert individually between 1.50 and 4.00 bpw directly from BF16 while keeping the published pack's `dense_i8`, `head_i8`, `hc_fp8`, `IQ4_NL` PLE, DFlash 2, MTP and vision tower. Published on [Hugging Face](https://huggingface.co/florian862-art/Qwen4-35B-A3B-STQ-Basalt) ([precision](../precision/qwen4-35b-a3b.md#stq-packs)):

| Pack | Routed experts avg bpw | Experts VRAM | File size | Target GPU tier |
|---|---:|---:|---:|---|
| `Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt` | 3.00 | 11.39 GiB | 26.56 GiB | 16 GB |
| `Qwen4-35B-A3B-STQ-2.750bpw-12GB.basalt` | 2.75 | 10.46 GiB | 25.62 GiB | 12 GB |
| `Qwen4-35B-A3B-STQ-2.500bpw-8GB.basalt` | 2.50 | 9.52 GiB | 24.68 GiB | 8 GB |

Fixed non-expert VRAM overhead is about 4.5 GiB with DFlash 2 or 4.0 GiB with `--drafter mtp` before KV cache; experts that do not fit on the card stay in host RAM. With `--ple-io direct` (the default), host RAM stays around 11.5-13.6 GiB; `--ple-io ram` locks an additional 10.73 GiB for the n-gram table.

EXL3/STQ packs run on one GPU only (`--gpu-mode peer` and `split` are refused at start):

```sh
bin/basalt serve Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt --kv nvfp4 --max-context 262144 --ple-io direct --vision dynamic
bin/basalt serve Qwen4-35B-A3B-STQ-2.750bpw-12GB.basalt --kv nvfp4 --max-context 131072 --ple-io direct --vision dynamic
bin/basalt serve Qwen4-35B-A3B-STQ-2.500bpw-8GB.basalt --kv nvfp4 --max-context 32768 --drafter mtp --ple-io direct --vision dynamic
```

[... sections "Architecture", "Chat" and "Images and video" omitted ...]

## Settings

Given on the command line or in a config file ([configuration](../configuration/index.md)):

| Setting | What it does here |
| --- | --- |
| `--ple-io direct` or `ram` | `direct` (the default) reads the n-gram table's rows from the SSD, so it takes no RAM of its own; `ram` locks the table in RAM at start and reads its rows faster. A rotational disk needs `ram`. |
| `--kv` | `fp16` (default), `int8` (recommended) or `nvfp4` (7.0 KB a token against int8's 11.8; opt-in, [KV cache](#kv-cache-formats)). `k8v4` and `k8v5` are accepted as on Flash-Next and are not measured on this model. |
| `--max-context` | Default 8,192, up to 1,048,576. |
| `--drafter`, `--spec` | `dflash2` (the default on one card and beside a peer) or `mtp`; `--spec` default 8, `0` turns drafting off ([drafting](#drafting)). |
| `--max-running` | The most requests that run at once, 1 to 64, default 1 (continuous batching: every slot's cells and state come from the KV pool; the batch windows are sized for N). |
| `gpu`, `gpu-mode`, `gpu-share` | Cards and what they do together: `peer` and `split` as on Flash-Next, and the server's `pool` (one engine per card). One card by default. |
| `--vision`, `--video-max-tokens` | Images and video ([images and video](#images-and-video)). |

```sh
bin/basalt serve Qwen4-35B-A3B-NVFP4.basalt --kv int8 --max-context 262144 --ple-io ram --vision dynamic
```

## Memory and cards

- **One card:** on a 32 GB card every expert is resident, and the n-gram table's rows are read from the SSD as they
  are needed (`--ple-io ram` locks the table in RAM instead, which reads its rows faster and takes the RAM).
- **16 GB cards:** the experts that do not fit stay in RAM in the shared expert tier, with the adaptive swaps placing the
  ones a conversation uses. On an RTX 5060 Ti alone (`"gpu": "1"`) drafting, images, video, tools and parallel slots all
  run. The shipped profile (`data/profiles/qwen4exp-40x256.prof`) was learned on that card.
- **Context:** `--max-context`, default 8,192, up to 1,048,576. `--kv` default `fp16`; `int8` (recommended) or `nvfp4`. At 1,048,576 cells every expert stays in VRAM with `--kv nvfp4` (RTX 5090, NVFP4 pack).
  `--kv-resident N` keeps N cells in VRAM and the rest in pinned RAM ([KV cache formats](#kv-cache-formats)).
- **Slots:** one request runs at a time unless `--max-running N` asks for up to 64, each slot's cells and recurrent state
  from the KV pool ([running](../running.md#concurrent-requests)). Requests beyond the slots queue
  and are admitted as the pool has room. `--kv-pool N` or `full` holds that much of the pool's KV from the end of the start.
- **Several cards:** the engine is Flash-Next's, so `gpu-mode peer` (experts and prompt layers over up to 4 cards) and `split`
  (up to 8) take the same flags as there. A peer also takes the experts the elastic KV pushes off the
  main card: its room past the experts the main card lacks holds copies of the main card's coldest experts, so a long context's KV does not
  move those experts to the CPU ([GPUs](../configuration/gpus.md#peer-mode)). The DFlash 2 drafter runs beside a peer as on one card
  (the main card runs the whole stack); with a layer split the MTP drafts, as the block drafter does not run there. The server's
  `gpu-mode pool` runs one single-card engine per card, each needing room for the model and its KV cache, with `--max-running`
  per card ([GPUs](../configuration/gpus.md#request-pooling)).

On two 16 GiB RTX 5070 Ti cards at 250 W each, the stock NVFP4 pack on v0.7.2 read a 519,647-token cold prompt at
13,389 tok/s when the worker logged `do not fit CUDA1's slots; read on CUDA0`. With more expert slots on the peer,
the worker assigned it layers 20-39 and read the same prompt at 24,067 tok/s. Median time to first content fell
from 39.27 to 21.75 s across three paired runs at the same 524,288-token capacity. GPU order, expert placement,
n-gram residency and drafting settings changed together. In a separate native decode comparison, conversation and
structured output gained 4.0% and 15.2%, while prose lost 2.6%.
[link to both configurations and their measurements, in a contributor's fork, omitted]

[... sections "Drafting" and "Speed" omitted ...]

### KV cache formats (one sentence kept)

`--kv nvfp4` (E2M1 codes, an E4M3 scale per 16 values, Hadamard-rotated) runs on the tensor-core attention for verify and batch windows, so it takes batch windows and all 64 slots (`tools/batch_identity.py` holds at 2, 16 and 64 slots). It is opt-in: about +0.004 to +0.008 KLD against int8 on quality suite v2 ([precision](../precision/qwen4-35b-a3b.md#kv-cache)).

[... the KV benchmark table and the paragraph on `--kv-resident` streaming omitted ...]
