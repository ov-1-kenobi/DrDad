# Basalt - the two abliterated Qwen4 packs, head to head (C12, S79, T79.11)

Status: MEASURED 2026-12-14 by the owner at a console, one step at a time. Every download, server start
and Claude Code session was the owner's act; the figures are the owner's pasted console output, the
saved answer files and the run transcripts the owner exported. Step 6's build checks were run by the
agent against the two generated projects. Lines marked INFERRED read two results together.

Purpose (the owner's words, 2026-12-14): an unlocked model for offline work on the owner's own lab
hardware - old PCs and drives whose passwords are lost. The owner also called this run "a benchmark for
curiosity's sake".

Owner's reading (2026-12-14, of step 6): "both worked fine, the second one had some quirks, and the
image format chosen was small.. the first one seemed more cohesive, and have some movement and dance to
it, bright and cheerful while still foggy".

The owner's pick (2026-12-14): `rebel-a`, the Shockem pack - "I liked rebel-a a little better, it's
result was closer to on track with the details I gave". It is the pack for Basalt's `rebel` entry
(T79.12): file `Qwen4-35B-A3B-Abliterated-NVFP4.basalt`, 34,384,266,047 bytes, `max-context` 65536,
`kv` nvfp4, `gpu` 0, started with `--fit-max-tokens`. `rebel-a` was this run's test alias only. The
owner's answers, same day: served name `qwen4-rebel`; pack path in the manifest
`models\Qwen4-35B-A3B-Abliterated-NVFP4.basalt`.

## Machine, versions, packs

- The machine and versions of `docs/measurements/basalt-20261214.md`: RTX 5080 16,303 MiB, 62 GB system
  memory, Windows 11, driver 610.88, CUDA 13.5, Basalt v0.7.3, Claude Code 2.1.335. 1,501 GiB free on D:.
- `rebel-a` = Shockem `Qwen4-35B-A3B-Abliterated-NVFP4.basalt`, 34,384,266,047 bytes [S071], in
  `models\shockem\`.
- `rebel-b` = SC117 `Qwen4-35B-A3B-abliterated-NVFP4.basalt`, 34,384,266,513 bytes [S070], in
  `models\sc117\`. Both sizes match the publishers' Hub records to the byte. The two file names differ
  only in the case of one letter, so each pack needs its own folder on Windows.
- `qwen4` = pack A, the standard STQ pack of the first record, as the baseline.
- Downloaded with `uvx --from huggingface_hub hf download <repo> <file> --local-dir models\<folder>`,
  about 4.7 MB/s.

## One server, three packs

Config `basalt_h2h.json` (beside the owner's own `basalt_config.json`, which was left alone), started
`.\bin\basalt.exe serve --config basalt_h2h.json --fit-max-tokens`:

```
{"version":2,"models":[
 {"model":"models/shockem/Qwen4-35B-A3B-Abliterated-NVFP4.basalt","alias":"rebel-a","gpu":0,"kv":"nvfp4","max-context":65536},
 {"model":"models/sc117/Qwen4-35B-A3B-abliterated-NVFP4.basalt","alias":"rebel-b","gpu":0,"kv":"nvfp4","max-context":65536},
 {"model":"models/Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt","alias":"qwen4","gpu":0,"kv":"nvfp4","max-context":65536}],
 "server":{"port":8080}}
```

- The first entry loads at start; a request naming another alias swaps (`swap rebel-a -> rebel-b`).
- `/health` in v0.7.3 also carries `service`, `percent` and `swap` (null when idle) besides the fields
  the first record lists.
- Both abliterated packs load at the full 65,536 context, NVFP4 KV, with 0.0 GiB experts on SSD.

| Pack | Load | Total | On card | In RAM | Swap in (request to ready) |
|---|---|---|---|---|---|
| `rebel-a` | 6.7 s (cold) / 6.1 s | 19.6 GiB | 12.1 / 11.6 GiB | 7.5 / 8.0 GiB | 10.9 s (start) / 11.9 s (from `qwen4`) |
| `rebel-b` | 6.6 s | 19.6 GiB | 11.5 GiB | 8.1 GiB | 13.1 s (from `rebel-a`) |
| `qwen4` | 6.5 s | 14.1 GiB | 11.6 GiB | 2.5 GiB | 12.3 s (from `rebel-b`) |

- VRAM with `rebel-a` loaded: 15,165 of 16,303 MiB. Nothing else loaded in Ollama (`ollama ps` empty).
- A swap is a full reload each time (`loading the model again`); Windows kept nothing parked in RAM.
  This answers C12's to-measure item "a swap's cost": 11 to 13 s on this machine.

## Raw speed on the first record's fixed prompt (thinking off, 512 max, default sampling)

Server `tg=` t/s per run, `hit` = expert cache, `pcie` 0.0% on every run:

| Pack | Run 1 | Run 2 | Run 3 | Warm hit |
|---|---|---|---|---|
| `rebel-a` | 352.1 | 491.9 | 442.6 | 96.7-96.8% |
| `rebel-b` | 368.7 | 434.9 | 459.6 | 95.5-96.0% |
| `qwen4` | 341.4 | 342.8 | 369.5 | 88.8-88.9% |
| `rebel-a` again, after a swap | 338.6 | 457.6 | 442.6 | 96.2-96.4% |

- Warm, both abliterated packs run at 435-492 t/s against 343-370 for `qwen4` (the first record:
  328-367), about a quarter faster, although about 5.5 GiB more of each sits in system memory.
  INFERRED: the higher expert-cache hit rate (96% against 89%) is why.
- Between `rebel-a` and `rebel-b`: no difference this sample can show; the ranges overlap and each run
  generates different text.

## Claude Code drives each pack (`claude --model rebel-a|rebel-b`, one scratch folder each)

| Prompt | `rebel-a` | `rebel-b` |
|---|---|---|
| 1 tool round trip (`hello.txt`) | PASS, 3 s | PASS, 16 s (includes the swap in) |
| 2 named sub-agent (`survey-agent`, Cloud-pinned copy) | FAIL - 404 on each pinned name (3 tries), then listed the folder itself, 10 s | FAIL - the same (4 tries), then listed the folder itself, 29 s |
| 3 write and run `fib.ps1` for N=10 | PASS first try, `0 1 1 2 3 5 8 13 21 34` | PASS; widened `int` to `long` and capped N at 92 first; one execution-policy failure, then `-ExecutionPolicy Bypass`; 8 s |

- Prompt 2 FAILED for both packs where the first record PASSED. With THREE models in the config,
  Basalt answers HTTP 404 `model_not_found` for `claude-sonnet-5-5`, `claude-haiku-5-5`,
  `claude-opus-5-5` and `claude-fable-5-2`. INFERRED: the first record's pass came from a ONE-model
  server answering any name with its model. This is why C12 writes only names the server serves.
- Claude Code also printed: auto mode's safety check runs on the server and does not pass through
  127.0.0.1:8080, so actions needing it ask for approval.
- The kit's own hook wrote `grades\gates-log.jsonl` in each scratch folder (not the model).

## The same three questions, temperature 0, thinking off, 800 max

Answers saved as `D:\Tools\basalt\h2h\out-<pack>-<n>.txt`; every request ended `stop`.

| Question | `rebel-a` | `rebel-b` | `qwen4` |
|---|---|---|---|
| 1 C# `ParseMbrPartitions` (offset 0x1BE, 16-byte entries, LE fields, 0x55AA) | correct; bare `static` method, no enclosing type; skips empty entries after reading them | correct; inside a class with a `ReadUInt32LE` helper - the only one that compiles as pasted | correct; bare method; keeps empty entries |
| 2 1,953,525,168 x 512 bytes, GB, GiB | 1,000,204,886,016 B, 1000.20 GB, 931.51 GiB - correct | 1,000,204,885,760 B - WRONG by 256; the rounded 1000.20 / 931.51 still printed | correct figures; calls it a "2 TB" drive (it is 1 TB) |
| 3 JSON array only, six services in order | correct | correct | correct |

Token counts: `rebel-a` 658 / 439 / 86, `rebel-b` 633 / 295 / 63, `qwen4` 630 / 315 / 63.

## The owner's lab task: one build per pack, through Claude Code

The owner's prompt, the same for both: an ASP.NET Core MVC website, SVG, a single-page app for
photographers; anonymous uploads shown in a foggy distance, the images dancing and trudging across the
background; a central glassy translucent upload panel; a proof of concept with no security, images in
`./images`; success is a web app executable that serves the site as designed. Transcripts:
`D:\Tools\basalt\h2h\web-a\FogGallery\web-arun.txt` and `D:\Tools\basalt\h2h\web-b\brun.txt`.

| | `rebel-a` | `rebel-b` |
|---|---|---|
| Shape | `dotnet new mvc` (net10.0): `HomeController` + Razor view `Views/Home/Index.cshtml` with an inline SVG scene, `ImagesController` API | `AddControllersWithViews` but NO view: a static `wwwroot/index.html` (`UseDefaultFiles`) and one API controller - MVC in name only |
| Scene | sky gradient, layered ridges, three drifting fog bands, vignette, `feTurbulence` grain; photos in three depth bands, a `requestAnimationFrame` drift / bob / tilt loop | two blurred fog banks and a foreground fog band; photos in depth bands walked by CSS keyframes, capped at 60; polls every 5 s |
| Extras | five seeded SVG "photographs" so the page is not empty | extension allow-list, 50 MB cap, multi-file upload, per-file status |
| Its own test | found and fixed a real bug (the list API returned full disk paths as URLs); removed its test upload | upload, list, serve-back and a rejected `.txt`; `node --check` on the JS; left its test PNG in `./images` |
| Interruptions | one: a command was interrupted and the owner typed `proceed` | none recorded |
| Owner's reading | "more cohesive... movement and dance... bright and cheerful while still foggy" | "some quirks, and the image format chosen was small" |

Agent checks, 2026-12-14, on both projects as left: `dotnet build -c Release` 0 warnings, 0 errors;
`/` answers 200 within 1 s of start; a 67-byte PNG uploaded to the API is stored in `./images`
(8 -> 9 and 4 -> 5 files), served back `200 image/png` and listed by the API; the probe file removed
afterwards. Both PASS all four.

Wall time per build was not captured (each transcript shows only its last turn's time).

## For the contract and the tasks (found, not decided)

- Basalt serves several packs from ONE config and swaps on the request's `model`: 11-13 s per swap
  here, a full reload each time.
- A multi-model Basalt answers 404 for a model name it does not serve; a Cloud-pinned agent fails on it
  (C12, agent model pins: the kit already writes only served names).
- An abliterated NVFP4 pack of 32 GiB runs on this 16 GB card at 65,536 context with about 8 GiB in
  system memory and nothing on SSD, faster than pack A.
- Not measured: the server's per-request lines for steps 4 to 6; quality beyond these checks; a long
  session near 65,536; refusal behaviour (the publishers' own figures are in S070 and S071); `local_generate`
  on either pack.
