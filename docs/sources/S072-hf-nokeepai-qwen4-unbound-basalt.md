# S072 - nokeepai/Qwen4-35B-A3B-Unbound-Basalt - README and Hub record (Hugging Face)

- Title: Qwen4 Unbound 1.4 - Basalt (NVFP4 packs of an uncensored Qwen4-35B-A3B fine-tune)
- Publisher: Hugging Face organisation `nokeepai` ("nokeep labs"; third party; not the Basalt author, not Qwen)
- URL (README): https://huggingface.co/nokeepai/Qwen4-35B-A3B-Unbound-Basalt/raw/main/README.md
- URL (Hub record with file sizes): https://huggingface.co/api/models/nokeepai/Qwen4-35B-A3B-Unbound-Basalt?blobs=true
- Fetched: 2026-12-14
- Published: 2026-12-13 - the Hub record's `lastModified` (2026-12-13T14:48:19Z); created 2026-12-05T09:25:30Z. The README
  carries no date; it documents release v1.4.
- Capture note: EXCERPT, ASCII-rendered (a middle dot became "-"; the Cyrillic word in the test list is omitted). The
  upstream Unbound card (what the fine-tune changes, its benchmarks) was NOT read. Facts from the Hub record are marked
  [record]. Nothing was downloaded.
- Captured for: the 2026-12-14 abliterated-pack question (see S068). Note: this is an uncensored FINE-TUNE tagged
  `abliterated`, not a plain abliteration of the stock weights.

---

## What the README states

- "Choose one NVFP4 pack for Basalt (link: release v0.7.3) on NVIDIA Blackwell. Each pack includes the vision tower, 1207
  MTP and DFlash 2."
- "Unbound v1.4 is Qwen4-35B-A3B, uncensored, with the stock model's rough edges fixed: fewer wrong-language replies,
  steadier tool calls and room to answer after thinking."
- Packs: `Qwen4-35B-A3B-Unbound-NVFP4.basalt` (IQ4_NL embedding table) 34.38 GB with `basalt_IQ4_NL.json`;
  `Qwen4-35B-A3B-Unbound-NVFP4-PLE-Q8_0.basalt` 44.62 GB with `basalt_Q8_0.json`.
- Download and run: `hf download nokeepai/Qwen4-35B-A3B-Unbound-Basalt Qwen4-35B-A3B-Unbound-NVFP4.basalt basalt_IQ4_NL.json
  --revision v1.4 --local-dir ./unbound-basalt-1.4`, then `../bin/basalt serve --config basalt_IQ4_NL.json` (one GPU, INT8
  KV, 8,192-token context, port 8090).
- Verified: "Both packs returned 391, Berlin and [a Russian answer] ... on an RTX PRO 6000 Blackwell Server Edition, using
  Basalt 0.7.3 on Linux ... We tested text generation. We did not measure vision, drafting speed or the maximum usable
  context." Built with Basalt's converter at commit 2a1335883 from the Unbound 1.4 BF16 revision.
- Benchmarks quoted are for the BF16 checkpoint (Tool-Eval-Bench 87.0% -> 91.7%, MMLU 233 -> 244 of 300), not the pack.
- "Safety notice - Unbound can answer harmful requests." Licence: Apache 2.0, with a NOTICE file carrying a "hosted-use
  attribution term" (NOTICE not read).
- No 16 GB statement, no Windows statement.

## Hub record [record]

- `Qwen4-35B-A3B-Unbound-NVFP4.basalt` 34,384,265,959 bytes (32.02 GiB); `Qwen4-35B-A3B-Unbound-NVFP4-PLE-Q8_0.basalt`
  44,624,659,119 bytes; SHA256SUMS.txt, NOTICE, LICENSE, docs/UPGRADE.md, two config JSONs.
- Licence tag `apache-2.0`; base_model nokeepai/Qwen4-35B-A3B-Unbound, relation `quantized`; downloads 570,469; likes 180.
