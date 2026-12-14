# S069 - Le-Labs/Qwen4-35B-A3B-Abliterated-NVFP4-Basalt - model card and Hub record (Hugging Face)

- Title: LeLabs Qwen4-35B-A3B Abliterated, NVFP4 Basalt pack
- Publisher: Hugging Face organisation `Le-Labs` (third party; not the Basalt author, not Qwen)
- URL (card): https://huggingface.co/Le-Labs/Qwen4-35B-A3B-Abliterated-NVFP4-Basalt
- URL (Hub record with file sizes): https://huggingface.co/api/models/Le-Labs/Qwen4-35B-A3B-Abliterated-NVFP4-Basalt?blobs=true
- Fetched: 2026-12-14
- Published: 2026-12-10 - the Hub record's `lastModified` (2026-12-10T04:46:08Z); created 2026-12-10T04:38:46Z. The card
  carries no date.
- Capture note: EXCERPT, ASCII-rendered (a plus-minus sign became "+/-"). The refusal and capability tables are summarised.
  The original was found on huggingface.co itself; the mirror-site listing the caller mentioned was not used. Facts from
  the Hub record are marked [record]. Nothing was downloaded.
- Captured for: the 2026-12-14 abliterated-pack question (see S068).

---

## What the card states

- "Our abliterated Qwen4-35B-A3B (Le-Labs/Qwen4-35B-A3B-NVFP4-Abliterated) as a Basalt model file."
- "Runs on one NVIDIA Blackwell GPU (RTX 50-series, DGX Spark); on a 16 GB card the experts that don't fit stay in system
  RAM. Needs Basalt 0.7.0 or later. Tested on a DGX Spark with Basalt 0.7.2."
- Download and run:
  `hf download Le-Labs/Qwen4-35B-A3B-Abliterated-NVFP4-Basalt Qwen4-35B-A3B-Abliterated-NVFP4.basalt --local-dir models`
  then `basalt serve models/Qwen4-35B-A3B-Abliterated-NVFP4.basalt`.
- What is in the file: the official Basalt NVFP4 pack (jesdga/Qwen4-35B-A3B-Basalt, revision 4fb875b2: calibrated NVFP4
  experts, MTP and DFlash 2 drafters, vision) "with only our edit changed". The edit is "a projection removed from 70 dense
  matrices: attention outputs and shared-expert down projections. The routed experts, router, embeddings, drafters and
  vision tower are untouched." The edited matrices were rebuilt into `dense_i8` "with Basalt 0.7.2's own converter code"
  at the same offsets, and the section SHA-256 was updated; "Every other byte of the file is the official pack's."
- Results (card's own, greedy decoding, refusals graded by a separate model): on 357 held-out harmful-request prompts,
  thinking off: 260 answered, 82 deflected, 15 refused; the unedited official pack refused 39 of the first 40. Capability:
  MMLU-Pro 99/200, GSM8K 96/100, HumanEval 153/164, against 105/98/153 for the original under vLLM; "within the noise of
  these sample sizes (about +/-7 on MMLU-Pro)".
- Licence: "Apache 2.0, from Qwen/Qwen4-35B-A3B. A modified form of Qwen's weights; not an official Qwen release."
- No 16 GB measurement, no Windows statement, no pack-format version.

## Hub record [record]

- One pack: `Qwen4-35B-A3B-Abliterated-NVFP4.basalt`, 34,384,266,513 bytes (32.02 GiB), LFS sha256 61a7ebfb...
- Also LICENSE (11,544 bytes) and README.md. Licence tag `apache-2.0`; base_model Qwen/Qwen4-35B-A3B, relation `finetune`;
  downloads 6,247.
