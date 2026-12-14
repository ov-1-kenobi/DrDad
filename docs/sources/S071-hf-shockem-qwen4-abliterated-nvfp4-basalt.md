# S071 - Shockem/Qwen4-35B-A3B-Abliterated-NVFP4-Basalt - README and Hub record (Hugging Face)

- Title: Qwen4-35B-A3B Abliterated NVFP4, as a Basalt pack
- Publisher: Hugging Face user/organisation `Shockem` (third party; not the Basalt author, not Qwen)
- URL (README): https://huggingface.co/Shockem/Qwen4-35B-A3B-Abliterated-NVFP4-Basalt/raw/main/README.md
- URL (Hub record with file sizes): https://huggingface.co/api/models/Shockem/Qwen4-35B-A3B-Abliterated-NVFP4-Basalt?blobs=true
- Fetched: 2026-12-14
- Published: 2026-12-08 - the Hub record's `lastModified` (2026-12-08T05:09:29Z); created 2026-12-05T19:13:39Z. The README
  carries no date.
- Capture note: EXCERPT, ASCII-rendered; the parameter table of the ablation is summarised. Facts from the Hub record are
  marked [record]. Nothing was downloaded.
- Captured for: the 2026-12-14 abliterated-pack question (see S068).

---

## What the README states

- "Update. This file replaces the earlier pack in this repo." The earlier one was built from
  satellitedown/Qwen4-35B-A3B-NVFP4-Abliterated; "This pack is a new abliteration of the official BF16 checkpoint
  Qwen/Qwen4-35B-A3B."
- "A Basalt .basalt model file (format version 2) built from that official checkpoint. The refusal direction was removed
  with Heretic 2 (Arbitrary-Rank Ablation), trial 98, on layers 18 through 27. Routed experts are NVFP4, rounded from those
  BF16 weights with no input-calibration file. The n-gram table is IQ4_NL. The pack carries RadixArk's DFlash 2 block
  drafter, the model's updated MTP drafter, and the vision tower."
- Abliteration result (its own): the official checkpoint refused 91 of 100 prompts, this trial 3 of 100, at a KL
  divergence of 0.0482.
- Download: `hf download Shockem/Qwen4-35B-A3B-Abliterated-NVFP4-Basalt Qwen4-35B-A3B-Abliterated-NVFP4.basalt --local-dir models`;
  run `basalt serve models/Qwen4-35B-A3B-Abliterated-NVFP4.basalt`. "Basalt runs this model on NVIDIA Blackwell GPUs."
- "Size 32.023 GiB (34,384,266,047 bytes). The largest pieces are the experts (16.875 GiB) and the gguf section (11.232 GiB,
  most of it the IQ4_NL table)".
- Licence: Apache 2.0, inherited from Qwen/Qwen4-35B-A3B.
- No Basalt version, no card/VRAM target, no capability measurement, no Windows statement.

## Hub record [record]

- One pack: `Qwen4-35B-A3B-Abliterated-NVFP4.basalt`, 34,384,266,047 bytes, LFS sha256 e5c3d61b...
- Licence tag `apache-2.0`; tags include `heretic`; base_model Qwen/Qwen4-35B-A3B and RadixArk/Qwen4-35B-A3B-Dflash2;
  downloads 145,307; likes 25.
