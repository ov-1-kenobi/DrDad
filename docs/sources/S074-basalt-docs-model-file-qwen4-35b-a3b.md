# S074 - Basalt docs/model-file/qwen4-35b-a3b.md - Qwen4-35B-A3B pack (jesdga95/basalt, branch main)

- Title: Qwen4-35B-A3B pack - how the published NVFP4 pack, the 8-bit pack and an EXL3 pack are converted
- Publisher: the jesdga95/basalt repository on GitHub (MIT)
- URL: https://raw.githubusercontent.com/jesdga95/basalt/main/docs/model-file/qwen4-35b-a3b.md
- Fetched: 2026-12-14
- Published: undated. The page has no date or version of its own; read from branch `main` on 2026-12-14, so it may describe
  a converter newer than v0.7.3.
- Capture note: EXCERPT. The conversion commands are reproduced verbatim; the prose is shortened. The "Sections" list is
  summarised in one line; the EXL3 notes are reduced to their commands. The full page is at the URL.
- Captured for: the 2026-12-14 abliterated-pack question - can a user convert an abliterated checkpoint or GGUF into a
  `.basalt` pack, with which command and which inputs.

---

`Qwen4-35B-A3B-NVFP4.basalt` is built from Qwen's official BF16 checkpoint (Qwen/Qwen4-35B-A3B) and RadixArk's DFlash 2
block drafter (RadixArk/Qwen4-35B-A3B-Dflash2). Five steps, each reading what the one before wrote:

```sh
hf download Qwen/Qwen4-35B-A3B --local-dir Qwen4-35B-A3B
hf download RadixArk/Qwen4-35B-A3B-Dflash2 --local-dir Qwen4-35B-A3B-Dflash2

# 1. statistics of the inputs each routed expert sees (vLLM over calibration conversations)
python3 tools/convert/qwen4_expert_stats.py --model Qwen4-35B-A3B --data DATA_DIR --out stats.npz

# 2. the pack: calibrated NVFP4 experts, an IQ4_NL n-gram table, the vision tower, the MTP drafter and its draft vocabulary
python3 tools/convert/convert.py --checkpoint Qwen4-35B-A3B --out BASE.basalt \
    --expert-stats stats.npz --expert-device cuda --ple-q iq4_nl

# 3. the dense projections as int8 rows, the only copy of them
python3 tools/convert/convert.py --checkpoint Qwen4-35B-A3B --dense-i8 only --splice BASE.basalt --out I8.basalt

# 4. the output head's int8 rows, the hyper-connections' FP8 rows and the DFlash 2 drafter; every other section is copied
python3 tools/convert/convert.py --checkpoint Qwen4-35B-A3B --splice I8.basalt --head-i8 --hc-fp8 \
    --drafter Qwen4-35B-A3B-Dflash2 --out HEAD.basalt

# 5. every tensor in one form: the copies the int8 and FP8 sections replace leave the other sections
python3 tools/convert/convert.py --one-copy --splice HEAD.basalt --out Qwen4-35B-A3B-NVFP4.basalt
```

- "Without `--expert-stats` the experts are rounded without calibration data (per 16 values the UE4M3 scale of least squared
  error); `--expert-device cpu` (the default) runs the same rule on the CPU workers, much slower with error feedback."
- "`--expert-device cuda` needs PyTorch with CUDA in the converter's environment; `uv.lock` covers only the CPU path."
- `--splice PACK --ple-q q8_0` rebuilds the n-gram table as Q8_0 (about 10 GB larger). `--splice PACK --experts-mxfp8 0-39`
  rounds the routed experts to MXFP8 (33.2 GB for all 40 layers). `--splice PACK --mtp --checkpoint DIR` re-converts only
  the MTP draft layer for a checkpoint revision that changes only its MTP weights.

## The 8-bit pack

```sh
python3 tools/convert/convert.py --checkpoint Qwen4-35B-A3B --experts-mxfp8 0-39 --dense-q8-0 --ple-q q8_0 --head-i8 \
    --drafter Qwen4-35B-A3B-Dflash2 --out Qwen4-35B-A3B-MXFP8.basalt
```

"(CPU only; the routed experts take most of the time)".

## Sections (summary)

experts + experts.layout (NVFP4), dense_i8, gguf (IQ4_NL n-gram table, Q8_0 token embedding), hc_fp8, head_i8, dense,
mtp/*, dflash2, vision/*, tokenizer/*, meta (incl. the Apache License 2.0).

## Qwen4-35B-A3B EXL3 pack - the GGUF route (commands only)

```sh
hf download unsloth/Qwen4-35B-A3B-GGUF --include "Q8_0/*" --local-dir gguf
python3 tools/convert/convert.py --gguf gguf/Q8_0/Qwen4-35B-A3B-Q8_0-00001-of-00002.gguf --compat-bf16 \
    --sections-from Qwen4-35B-A3B-NVFP4.basalt --name "Qwen4-35B-A3B Q8_0" --out Qwen4-35B-A3B-Q8_0.basalt
python3 tools/convert/convert.py --sections-from Qwen4-35B-A3B-Q8_0.basalt --exl3 exl3-608 --ngram-from-base \
    --out Qwen4-35B-A3B-EXL3-6.08.basalt
```

In the GGUF route the published pack's DFlash 2 drafter and vision come in through `--sections-from`, and "the pack drafts
with DFlash 2 only" (the MTP layer cannot run without `hc_fp8`). The page mentions no STQ conversion.
