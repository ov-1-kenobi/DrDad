# S075 - Basalt docs/model-file.md - the .basalt model file (jesdga95/basalt, branch main)

- Title: `.basalt` model file - layout, format version, building a pack from a GGUF, index of per-model pack pages
- Publisher: the jesdga95/basalt repository on GitHub (MIT)
- URL: https://raw.githubusercontent.com/jesdga95/basalt/main/docs/model-file.md
- Fetched: 2026-12-14
- Published: undated. No date or version on the page; read from branch `main` on 2026-12-14.
- Capture note: EXCERPT. The top of the page and the "Build a pack from a GGUF" section are reproduced verbatim; the index of
  per-model pages is reduced to its Qwen4 entry.
- Captured for: the 2026-12-14 abliterated-pack question - the generic conversion command, its inputs, and the pack-format
  version the engine reads.

---

# `.basalt` model file

One file holds everything the engine, the server and the vision sidecar load: weights, tokenizer and chat template, MTP or
DSpark drafter, 8-bit hyper-connection copies, vision projector, and the GGUF metadata with default sampling. Flags and the
expert profile are not in it.

- **Layout:** a 64 KiB header (magic `BASALTMF`, version 2, up to 511 named sections with offset, size and SHA-256), then
  sections aligned to 2 MiB. Authoritative: model_format.hpp.
- **Versions:** the engine reads version 2 only. Version 1 files convert with tools/migrations/basalt_v1_to_v2.py, without a
  download. What changed: file format changes.

## Build a pack from a GGUF

```sh
python3 tools/convert/convert.py --gguf MODEL-00001-of-0000N.gguf --mmproj MMPROJ.gguf --out MODEL.basalt \
    [--mtp-source DIR [--mtp-dense FILE]] [--draft-vocab FILE] [--compat-bf16] [--name NAME]
```

`--help` describes every input. `--compat-bf16` converts GGUF projections stored as BF16 in another type. A pack built this
way without the official tuned drafter is slower than the official file.

Each pack's sections, inputs and converter command are on the page for its model.

[... index of other models' pack pages omitted ...]

## Qwen4-35B-A3B pack

Sections, the calibrated experts and the int8 dense copy: Qwen4-35B-A3B pack (docs/model-file/qwen4-35b-a3b.md, S074). The
published pack: Hugging Face (jesdga/Qwen4-35B-A3B-Basalt); how to run it: guide (S038).
