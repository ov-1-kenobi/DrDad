# S070 - SC117/Qwen4-35B-A3B-abliterated-Basalt - README and Hub record (Hugging Face)

- Title: SC117 abliterated release - Qwen4 35B A3B Basalt (NVFP4 live, MXFP8 pending)
- Publisher: Hugging Face user/organisation `SC117` (third party; not the Basalt author, not Qwen)
- URL (README): https://huggingface.co/SC117/Qwen4-35B-A3B-abliterated-Basalt/raw/main/README.md
- URL (Hub record with file sizes): https://huggingface.co/api/models/SC117/Qwen4-35B-A3B-abliterated-Basalt?blobs=true
- Fetched: 2026-12-14
- Published: 2026-12-14 - the Hub record's `lastModified` (2026-12-14T14:33:07Z, the day of the fetch); created
  2026-12-07T11:55:46Z. The README carries no date of its own except the "2026-12-07 MTP update" patch name.
- Capture note: EXCERPT. The README is an HTML-styled page; its text was flattened by the fetch and is paraphrased here,
  ASCII-rendered (arrows became "->"). TECHNICAL.md (the methods document the README links to) was NOT read, so the
  abliteration method is known only from the tags. Facts from the Hub record are marked [record]. Nothing was downloaded.
- Captured for: the 2026-12-14 abliterated-pack question (see S068).

---

## What the README states

- "Each complete .basalt file already includes the main model, PLE, vision, MTP, and DFlash 2 data."
- Files: `abliterated-NVFP4.basalt` 34.38 GB, "recommended for Basalt >= 0.7.1 on Blackwell"; `abliterated-MXFP8.basalt`
  61.87 GB, "experimental MXFP8 track for Basalt >= 0.7.2; runtime validation pending".
- "Blackwell (sm_120/121) required. MXFP8 runtime validation pending. File checks and successful patch reconstruction do not
  verify inference."
- "Research release ... This variant changes refusal behavior. Review important answers before relying on them."
- Checks (its own): NVFP4 refusals, thinking off 4/40 (10%), high 0/40, "n=40 per mode on RTX 5070 Ti with Basalt 0.7.1";
  "NVFP4 basic checks 3/3 passed - too few checks to quantify overall capability change". No MXFP8 on-device results.
- Already have the official files: "Official NVFP4 -> this release: delta/basalt-p3-delta.bin with apply_basalt_delta.py";
  an MXFP8 delta likewise; "Older abliterated NVFP4 -> 2026-12-07 MTP update: mtp_patch/basalt-mtp-20261207.bin with
  apply_mtp_patch.py". "Verify downloads with SHA256SUMS.txt."
- Run: "use basalt serve from a compatible Basalt install. Select the .basalt file directly."
- Base: jesdga/Qwen4-35B-A3B-Basalt / Qwen/Qwen4-35B-A3B. Apache-2.0, upstream licence and notices retained.
- No download command, no 16 GB memory statement, no pack-format version, no Windows statement.

## Hub record [record]

- `Qwen4-35B-A3B-abliterated-NVFP4.basalt` - 34,384,266,513 bytes (32.02 GiB), LFS sha256 75c5399d...
- `Qwen4-35B-A3B-abliterated-MXFP8.basalt` - 61,871,688,510 bytes (57.62 GiB)
- `delta/basalt-p3-delta.bin` 4,171,827,519 bytes; `delta/basalt-p3-mxfp8-delta.bin` 7,458,197,892 bytes;
  `delta/apply_basalt_delta.py`; `mtp_patch/basalt-mtp-20261207.bin` 283,067,636 bytes; `mtp_patch/apply_mtp_patch.py`;
  SHA256SUMS.txt; TECHNICAL.md and README in English and Chinese; LICENSE.
- Tags include `abliterated`, `uncensored`, `tensor-transplant`, `delta-patch`, `red-teaming`; licence `apache-2.0`;
  base_model jesdga/Qwen4-35B-A3B-Basalt, relation `finetune`; downloads 673,692; likes 100.
