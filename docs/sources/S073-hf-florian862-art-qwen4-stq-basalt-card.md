# S073 - florian862-art/Qwen4-35B-A3B-STQ-Basalt - README, with the publisher's model listing (Hugging Face)

- Title: Qwen4-35B-A3B - High-Speed STQ (PAIR1 v8) Packs for Basalt, 16 GB / 12 GB / 8 GB single-GPU editions (v2)
- Publisher: Hugging Face user `florian862-art` (third party; the pack Basalt's own model page links to, S038)
- URL (README): https://huggingface.co/florian862-art/Qwen4-35B-A3B-STQ-Basalt/raw/main/README.md
- URL (the publisher's model listing): https://huggingface.co/api/models?author=florian862-art
- URL (Hub record, dates): https://huggingface.co/api/models/florian862-art/Qwen4-35B-A3B-STQ-Basalt
- Fetched: 2026-12-14
- Published: 2026-12-13 - the Hub record's `lastModified` (2026-12-13T21:50:31Z); created 2026-12-08T01:33:00Z.
- Capture note: EXCERPT, ASCII-rendered (emoji and decorative marks dropped, en dashes became "-"). The credits section's
  personal names are omitted. Only the parts that bear on the abliterated-pack question are kept; the full card is at the
  URL. Nothing was downloaded.
- Captured for: the 2026-12-14 abliterated-pack question - whether this publisher also offers an abliterated STQ pack, how
  STQ packs are made, and how the official NVFP4 pack behaves on a 16 GB card.

---

## The publisher's model listing (all eight repositories, 2026-12-14)

Qwen4-35B-A3B-STQ-Basalt, DeepSeek-V4.1-Flash-1017-STQ-Basalt, Hy4-flash-STQ-Basalt, Hy4-flash-Hybrid-Q6_K-NVFP4-Basalt,
Hy4-flash-Hybrid-Q4_K-Q3_K-Basalt, ERNIE-5.5-Flash-Preview-STQ-Basalt, ERNIE-5.5-Flash-Preview-Basalt,
Hy4-flash-Hybrid-Q5_K-Q4_K-Basalt. None is tagged or named abliterated or uncensored.

## From the README

- "Official Upstream Basalt v0.7.3+ Support: Native qwen4exp STQ-Trellis (# experts v8) support is officially included in
  Basalt v0.7.3+ (merged via PR #1887). Older Basalt releases (<= v0.7.2) cannot load these files."
- How the packs are made: "Custom GPU-Accelerated STQ Converter: Quantized directly from official pure BF16 weights
  (Qwen/Qwen4-35B-A3B) via a custom Hessian-calibrated STQ quantization pipeline with per-expert mixed-bitrate allocation
  and end-to-end activation error compensation". The card does not say the converter is published.
- On the official NVFP4 pack on a 16 GB card (1x RTX 5070 Ti, Linux, Basalt v0.7.2+, 256K int8 KV): "Official NVFP4 spills
  35% (6.0 GiB) of its experts to RAM on a 16 GB GPU (725.6 tok/s struct / 335.4 tok/s conv)", against 740.6-789.2 struct
  and 333.8-388.5 conv for the STQ packs. Reference row: `Qwen4-35B-A3B-NVFP4.basalt`, experts 16.88 GiB, file 32.0 GiB,
  "65% VRAM (6.0 GiB spill)".
- Pick for 16 GB "(RTX 5060 Ti 16 GB / 5070 Ti / 5080 / 4080)": `3.000bpw-16GB` (97.8% VRAM on Linux), "or 2.750bpw-12GB for
  100% VRAM headroom on Windows WDDM". "Windows WDDM typically reserves ~0.8-1.2 GiB VRAM."
- Licence: Apache 2.0 (LICENSE and NOTICE in the repository).
