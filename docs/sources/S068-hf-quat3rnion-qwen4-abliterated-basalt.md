# S068 - Quat3rnion/Qwen4-35B-A3B-abliterated-Basalt - model card and Hub record (Hugging Face)

- Title: Qwen4-35B-A3B-abliterated-Basalt - five text-only NVFP4 packs for Basalt v0.7.0 built from an abliterated BF16 edit
- Publisher: Hugging Face user/organisation `Quat3rnion` (third party; not the Basalt author, not Qwen)
- URL (card): https://huggingface.co/Quat3rnion/Qwen4-35B-A3B-abliterated-Basalt
- URL (Hub record, files and dates): https://huggingface.co/api/models/Quat3rnion/Qwen4-35B-A3B-abliterated-Basalt
- Fetched: 2026-12-14
- Published: 2026-12-07 - the Hub record's `lastModified` (2026-12-07T23:58:12Z); repository created 2026-12-06. The card
  itself carries no date.
- Capture note: EXCERPT and paraphrase of the card, ASCII-rendered; the quality tables are summarised, not reproduced. Facts
  from the Hub record are marked [record]. Nothing was downloaded.
- Captured for: the 2026-12-14 question "is there a published abliterated Qwen4-35B-A3B .basalt pack that Basalt v0.7.3
  serves on one 16 GB Blackwell card, and what exactly is it?"

---

## What the card states

- "This repository contains five text-only packs for Basalt v0.7.0. All five use NVFP4 routed experts and embed the
  per-layer embedding (PLE) table." None contains a vision tower or an imported drafter; all bundle Qwen's 1207 MTP layer.
- Source weights: `Quat3rnion/Qwen4-35B-A3B-BF16-abliterated` @ e8f9b99f... (trunk edit ef7fef2 plus Qwen's 1207 MTP
  tensors). "Qwen/Qwen4-35B-A3B is the original model. This pack is not a merge and does not quantize the stock checkpoint
  directly." "The BF16 weight edit was made with Model Brewery." The abliteration method itself is not described.
- Converter: "Basalt v0.7.0, commit bf55f01d...". No pack-format version is stated.
- Files and sizes (bytes):
  - `Qwen4-35B-A3B-edited-ef7fef2-NVFP4-IQ4_NL.basalt` - 34,212,341,713 (baseline; the card's "Baseline download")
  - `Qwen4-35B-A3B-edited-ef7fef2-NVFP4-IQ4_NL-one-copy-dense-i8-fp32.basalt` - 32,912,056,654
  - `Qwen4-35B-A3B-edited-ef7fef2-NVFP4-Q8_0.basalt` - 44,452,734,903
  - `Qwen4-35B-A3B-edited-ef7fef2-GPTQ-NVFP4-IQ4_NL.basalt` - 34,212,342,077 (calibrated GPTQ experts)
  - `Qwen4-35B-A3B-edited-ef7fef2-NVFP4-IQ4_NL-one-copy-dense-i8-fp16.basalt` - 32,909,965,172 - "requires a patched reader.
    Stock Basalt v0.7.0 silently misreads these FP16 dense scales"; patch file `dense-i8-fp16-v0.7.0.patch` in the repo.
- Quality (card's own sample: 12 WikiText-2 windows, 384 rows, `--spec 0`, FP16 KV): baseline mean KL 0.107 nats from the
  edited BF16, top-1 agreement 86.98%. "These results describe this sample only."
- Hardware: smoke tests on an NVIDIA GeForce RTX 5070 Ti (16 GB). "A speed benchmark on this 16 GB card was not completed:
  loading the 34 GB pack with MTP pushed the host past our memory limit, so no decode speeds are reported." The host's RAM
  size is not stated.
- No refusal-rate measurement is reported.
- Download command: none given on the card.

## Hub record [record]

- licence tag `apache-2.0`; `base_model`: Quat3rnion/Qwen4-35B-A3B-BF16-abliterated and Qwen/Qwen4-35B-A3B, relation
  `quantized`; library `basalt`; downloads 5,625; created 2026-12-06T03:39:39Z; lastModified 2026-12-07T23:58:12Z.
