# Change: c12-long-session-measured
Status: APPLIED 2026-12-17 (human)
Design: docs/DESIGN.md
Created: 2026-12-17

## Why
T79.10 observed the long Local (Basalt) session near 65536 tokens (record `docs/measurements/basalt-local-fishtank-20261216.md`, ticked by the owner 2026-12-17), so C12 states the result and drops it from UNMEASURED. The record also measured how Basalt recomputes the output cap per request and the failure form of an image read without `--vision`. T79.8 (an unpinned kit sub-agent completing a unit) and a T79.9-setting second run stay unmeasured.

## What changes

### MODIFIED C12
Base: 8b83f9b7d579

````
### C12: R65-R67 Basalt as a named local server - the servers manifest, selection, the readiness check, the generated config, teardown
- Amended 2026-12-14 (human), change basalt-ollama-models-switch.
- Amended 2026-12-17 (human), change c12-long-session-measured.
- **Status: DECIDED 2026-12-14 (human, `/design`; `-WithOllamaModels` by change
  `basalt-ollama-models-switch`).** Not yet implemented.
- **Evidence:** `docs/measurements/basalt-20261214.md` (the owner's verdict WORKS, 2026-12-14). Measured
  versions: Basalt v0.7.3 (`basalt-v0.7.3-windows-x64.zip`), Ollama 0.40.22, Claude Code 2.1.335, NVIDIA
  driver 610.88, CUDA toolkit 13.5 (cuBLAS 13), uv 0.11.6, CPython 3.12.13; RTX 5080 16 GB, 62 GB system
  memory, Windows 11 (R65 (h)). Pack A `Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt` served as `qwen4`.
  Nothing here holds for another card or another Basalt version until measured.
- **Decision - Basalt is NEVER chosen automatically.** The owner withdrew the automatic default of R65 (d):
  Basalt answers only where it was NAMED. C6's three modes do not change; the server is a choice INSIDE
  Local and Hybrid.
  - `install.ps1 -Local -Server Basalt` and its shortcut `install.ps1 -LocalBasalt` (exactly equal; NOT a
    fourth mode - the mode is Local). `install.ps1 -Hybrid -Server Basalt` makes Basalt answer
    `local_generate`. `-Server Ollama` names Ollama.
  - No server named: the RECORDED server if one is recorded, else Ollama. A machine where Basalt was never
    named never gets it. A re-install with no server named keeps the recorded server, as C6 keeps the mode
    (so `-Local` typed after an earlier `-LocalBasalt` stays on Basalt and the install line says so;
    `-Server Ollama` switches back).
  - Usage errors (non-zero exit, nothing changed): `-Server` or `-LocalBasalt` with `-Cloud`;
    `-LocalBasalt` with `-Hybrid` or with `-Server Ollama`. A Cloud install does not change the recorded
    server. `-WithOllamaModels` with `-Cloud` is a usage error too.
  - `-WithOllamaModels` (the owner, 2026-12-14) is an optional install switch for a comprehensive
    install: on a Basalt selection (`-LocalBasalt`, `-Local -Server Basalt`, `-Hybrid -Server Basalt`,
    or a recorded Basalt with no server named) the install ALSO pulls and builds the Ollama chat models,
    as a Local or Hybrid install on Ollama does today. Without it, a Basalt selection pulls and builds NO
    Ollama chat model; the embedding and vision models are pulled in every selection. It changes what is
    pulled, never what is selected: the server, the env values and the generated config are the same
    bytes with it or without it. It is NOT recorded: each install does what was typed, and an install
    without it removes no model an earlier install pulled. On an Ollama selection it changes nothing and
    one NOTE line says so.
  - `-Server` is install-time only. `use-model` does not take it; it switches among the models the
    recorded server serves and names the server it talks to. An alias that server does not serve is an
    error naming the aliases it does serve.
- **Where it is recorded** (installed `settings.json` `env`, as C6 reads the mode back from there):
  `DRDAD_LOCAL_SERVER` = `basalt` (absent = Ollama, so an existing install behaves as today, R67 (b));
  `DRDAD_BASALT_DIR` = the folder given by `-BasaltDir <folder>` (kept on re-install; `-BasaltDir` is
  required the first time Basalt is named); `DRDAD_BASALT_PACK` only when `-BasaltPack <file>` overrides
  the manifest's pack (a path relative to `DRDAD_BASALT_DIR`, or absolute).
- **The readiness check (the stand-in for `doctor`; v0.7.3 has none).** Two stages; every check is from the
  record.
  - INSTALL-TIME (static; the server need not be running), in this order, the first failure is the
    reason: (1) `DRDAD_BASALT_DIR` is set and the folder exists; (2) `<dir>\bin\basalt.exe` exists;
    (3) `<dir>\bin\basalt.exe --version` exits 0 and prints `v<major>.<minor>.<patch>` that is >= the
    manifest's `minVersion` (0.7.3) - a failure here names cuBLAS 13 on `PATH` as the likely cause (record
    step 1); (4) `<dir>\.venv\Scripts\python.exe` exists; (5) the pack file exists. A version newer than
    `measuredVersion` passes with one INFO line. The card is not checked separately.
  - RUN-TIME (`dad doctor`, `use-model`): `GET <baseUrl>/health` answers within 5 s with `loaded` true,
    `model` equal to the configured served name, and `max_context` >= the configured `maxContext`. The
    exact JSON shape of `/health` is taken from the record's reading and is verified in the first wiring
    story.
  - A NAMED Basalt (on this install or recorded from an earlier one) that fails the install-time check is
    REFUSED: one line with the reason, a non-zero exit, nothing written. There is NO fallback to Ollama;
    the refusal line says `-Server Ollama` switches.
- **Who starts it (R67 (h)):** the owner. The kit expects Basalt running and never starts a server. The
  install line, `use-model` and `dad doctor` print the exact start command when needed:
  `Set-Location "<dir>"; .\bin\basalt.exe serve --config "<config>" --fit-max-tokens` (the measured form;
  load about 7 s).
- **The generated config (R67 (e): ONE place, from the manifest).** The install writes
  `%USERPROFILE%\.claude\drdad\basalt_config.json` (UTF-8, no BOM) from the selected server's manifest
  entry: the absolute pack path, `alias` = the served name, `gpu`, `kv`, `max-context`,
  `"fit-max-tokens": true`, and `server.port` taken from `baseUrl`. The kit never writes Basalt's own
  `basalt_config.json`. If the first wiring story shows that a config outside the Basalt folder or an
  absolute pack path does not work, the kit writes `<dir>\drdad_basalt_config.json` instead and the
  install line SAYS so; that is the only file the kit ever writes into the owner's folder.
- **The output cap:** Basalt refuses prompt + max_tokens > context and never truncates (record step 5;
  the kit's own `CLAUDE_CODE_MAX_OUTPUT_TOKENS` is 64000). The generated config sets `fit-max-tokens` AND the
  start command passes `--fit-max-tokens`; the kit does not lower `CLAUDE_CODE_MAX_OUTPUT_TOKENS`.
  Measured 2026-12-16 (`docs/measurements/basalt-local-fishtank-20261216.md`): Basalt recomputes the cap on
  every request ("answer-room auto", about window - prompt - 8): `thinking budget 35558 tokens, output cap
  47431` at pp=18097, and cap 72 (thinking budget 20, `end=length`) at pp=65456.
- **The context:** Claude Code assumes 1M for the unknown name `qwen4` and will not compact before the
  server's 65536 (record). The kit STATES this in the install line and the README; it sets no Claude Code
  context setting (none is known from a source - a to-measure item).
  Measured 2026-12-16 (Claude Code 2.1.335, Basalt v0.7.3, kit 0.66.3; `docs/measurements/basalt-local-fishtank-20261216.md`):
  compaction fires AT or AFTER the window, not before it - 5 automatic compactions at 65,704 / 65,719 / 67,222 /
  65,938 / 47,529 tokens and 1 manual at 65,717. Basalt refused 22 requests with
  `engine reported request exceeds the context window: prompt (N tokens) leaves no room to answer in the context (65536); requests are never truncated`
  (N repeats at 65588-65590 and otherwise runs to 72924, so it is not a precise size; refusals come in pairs or
  triples as Claude Code retries). The largest prompt answered was 65,527. The refusals and retries are the measured
  cost of Claude Code assuming 1M; the session still finished.
- **What install writes, per selection** (beside what C6 and C10 already write; C10's pins are unchanged -
  Local writes none):
  - Local + Basalt: `ANTHROPIC_BASE_URL` = Basalt's `baseUrl`; the conversation model (where Local writes
    it today) AND `ANTHROPIC_SMALL_FAST_MODEL` = the served name of the server's `defaultModel`; the same
    dummy auth token Local writes today; `DRDAD_LOCAL_SERVER`, `DRDAD_BASALT_DIR`.
  - Hybrid + Basalt: the agent loop stays Cloud; `LOCALTOOLS_DRAFT_URL` = `<baseUrl>/v1/chat/completions`
    and `LOCALTOOLS_DRAFT_MODEL` = the served name (where Hybrid writes `LOCALTOOLS_HYBRID` today);
    `DRDAD_LOCAL_SERVER`, `DRDAD_BASALT_DIR`. No Ollama draft model is loaded (R67 (g)).
  - `local-tools`: `LOCALTOOLS_DRAFT_URL` absent = today's `OLLAMA_HOST` + `/api/chat`. Present =
    OpenAI-style POST with `reasoning_effort: "none"` (thinking off), the shape the record measured with
    curl. `local_generate` against Basalt is NOT measured: the first Hybrid wiring story measures it as an
    acceptance item, and the fence of R34 (c) is unchanged.
  - Ollama keeps embeddings and vision in every selection (`/v1/embeddings` on Basalt: HTTP 501).
  - What is pulled from Ollama on a Basalt selection: the embedding and vision models always; the chat
    models (the `-cc` builds, and for Hybrid the draft model) only with `-WithOllamaModels`. The install
    prints one line saying which was done, after the mode line:
    `ollama: embedding and vision models only - chat models not pulled (-WithOllamaModels pulls them).`
    or `ollama: embedding, vision and chat models pulled (-WithOllamaModels).` With the switch on a
    Hybrid (Basalt) install the draft model is pulled and still not used: `local_generate` stays on
    Basalt (R67 (g)). On an Ollama selection:
    `NOTE: -WithOllamaModels changes nothing on an Ollama selection - the chat models are pulled already.`
- **The same aliases on every server, and a second Basalt model (the owner, 2026-12-14).** A model
  keeps ONE alias whichever server serves it: `quality` is Qwen4-35B-A3B on Ollama (a `-cc` model) and
  on Basalt (a pack); `rebel` is the abliterated Qwen4 on Ollama today and MAY be a second entry of
  Basalt's `models` list. `use-model` with no argument prints the recorded server, then one line per
  alias it serves - `<alias> -> <served name>  <what it is>`, the default marked - then one line
  `not served here (<other server> only): <aliases>`. `use-model <alias>` on Basalt writes the served
  name where Local writes the model today; Basalt loads ONE model at a time and swaps when a request
  names another [S035], so no second server and no re-install is involved. The generated config lists
  every Basalt entry whose pack file exists; an entry whose pack is absent is left out and `use-model`
  names it as `not downloaded`.
  The listing's exact lines (shown to the owner 2026-12-14): `server: Basalt (http://127.0.0.1:8080)`,
  then per alias two spaces, the alias, ` -> `, the served name, two spaces, the entry's `label` (a new
  short manifest field per server model; on Ollama the `-cc` name stands as the served name and the
  first clause of `role` up to ` - ` as the label), and ` [default]` after the server's default model;
  an absent pack prints ` [not downloaded]` in the same place; last, when the other server serves
  aliases this one does not, `not served here (Ollama only): dev, coder, ...` in manifest order - the
  line is omitted when that list is empty, and on an install where Basalt was never named the listing
  is today's output with the `server: Ollama (<baseUrl>)` line added first.
  The `rebel` entry on Basalt is NOT listed until a pack is MEASURED on the owner's machine (R65 (f)):
  no abliterated pack sized for a 16 GB card is published - the five found are NVFP4 packs of about
  32 GiB or more whose experts partly stay in system RAM [S068-S072], and the STQ method of pack A is
  not a published converter [S073]; none is reported on v0.7.3 with Windows and this card. The owner
  downloads the pack (the kit never does); the record names it, its publisher and its speed beside
  pack A's; the entry's role text says what the manifest's Ollama `rebel` entry says today - a
  third-party upload with refusal behaviour reduced, opt-in, never a default, no agent mapped to it -
  and the documents give its purpose in the owner's words: offline work on the owner's own lab
  hardware. A swap's cost (load seconds, and whether Windows can keep the other model parked in
  RAM [S035] - the v0.7.3 zip's own configuration page says `model-cache-mib` is Linux only, which no
  captured source holds yet) is a to-measure item of that record.
- **Thinking level (R66 (c)):** through Claude Code, the server's default; the kit sets none. For
  `local_generate`, off (`reasoning_effort: "none"`).
- **Agent model pins:** the kit relies on no INFERRED behaviour (the record infers that Basalt answered a
  Cloud-pinned name with its loaded model). Every model name the kit writes for a Basalt selection is a
  name the server serves.
- **Invariants (`dad doctor` checks them):** (I1) the mode line is `Cloud`, `Local (Ollama)`,
  `Local (Basalt)`, `Hybrid (Ollama)` or `Hybrid (Basalt)`, read from the installed env; (I2) Local (Basalt):
  `ANTHROPIC_BASE_URL` equals Basalt's `baseUrl`, and the conversation model and
  `ANTHROPIC_SMALL_FAST_MODEL` are served names of that server; Hybrid (Basalt): `LOCALTOOLS_DRAFT_URL`
  equals `<baseUrl>/v1/chat/completions`; (I3) the generated config exists and regenerating it from the
  manifest and env gives the same bytes; (I4) when Basalt is recorded, the install-time check passes and
  the run-time check runs - if `/health` does not answer, the start command is printed (a WARNING, not
  a failure); (I5) Ollama's embedding and vision models are checked as before. Crash rule: an install
  writes the generated config first and the env values last, so an interrupted install is repaired by
  re-running it; a refused install writes nothing.
- **Idempotence:** a second install with the same selection changes no byte of the generated config or
  of the env values.
- **Teardown (R67 (f), R37 (e)):** `uninstall.ps1` removes `DRDAD_LOCAL_SERVER`, `DRDAD_BASALT_DIR`,
  `DRDAD_BASALT_PACK`, `LOCALTOOLS_DRAFT_URL`, the `LOCALTOOLS_DRAFT_MODEL` value the install wrote for
  Basalt, and the generated config (the kit path, or
  `<dir>\drdad_basalt_config.json` if the fallback was used - that one file only). It never removes the
  Basalt folder, its `.venv`, a pack, CUDA or anything else the owner installed. Tested against a sandbox.
- **Worked example:** the `servers` section added to `models.json`:
  ```json
  "_serversComment": "Local model servers. Ollama serves the 'models' list above; Basalt is used only when named at install (C12).",
  "servers": [
    {"id": "ollama", "baseUrl": "http://localhost:11434", "baseUrlEnv": "OLLAMA_HOST",
     "models": "models", "draftPath": "/api/chat"},
    {"id": "basalt", "baseUrl": "http://127.0.0.1:8080", "homeEnv": "DRDAD_BASALT_DIR",
     "exe": "bin\\basalt.exe", "python": ".venv\\Scripts\\python.exe",
     "minVersion": "0.7.3", "measuredVersion": "0.7.3", "health": "/health",
     "draftPath": "/v1/chat/completions", "configFile": "basalt_config.json",
     "startArgs": "serve --config {config} --fit-max-tokens",
     "measured": {"date": "2026-12-14", "record": "docs/measurements/basalt-20261214.md"},
     "defaultModel": "quality",
     "models": [{"alias": "quality", "serverName": "qwen4",
       "pack": "models\\Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt",
       "maxContext": 65536, "kv": "nvfp4", "gpu": 0, "fitMaxTokens": true}]}
  ]
  ```
  Ollama's default model stays the `models` entry marked `"default": true`; `measured` is an evidence
  pointer and nothing branches on it.
  `install.ps1 -LocalBasalt -BasaltDir D:\Basalt` (Basalt v0.7.3 with its `.venv` and pack A in place)
  writes `C:\Users\<you>\.claude\drdad\basalt_config.json`, exactly:
  `{"version":2,"models":[{"model":"D:\\Basalt\\models\\Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt","alias":"qwen4","gpu":0,"kv":"nvfp4","max-context":65536,"fit-max-tokens":true}],"server":{"port":8080}}`
  sets `ANTHROPIC_BASE_URL=http://127.0.0.1:8080`, the model and `ANTHROPIC_SMALL_FAST_MODEL` to `qwen4`,
  `DRDAD_LOCAL_SERVER=basalt`, `DRDAD_BASALT_DIR=D:\Basalt`, exits 0 and prints:
  `mode: Local (Basalt) - Basalt v0.7.3 at http://127.0.0.1:8080, model qwen4 [quality]. Start it: Set-Location "D:\Basalt"; .\bin\basalt.exe serve --config "C:\Users\<you>\.claude\drdad\basalt_config.json" --fit-max-tokens. Context 65536: Claude Code assumes 1M and will not compact before it.`
  Then `install.ps1 -Hybrid -Server Basalt` (the folder is kept; on a machine where Basalt was never
  named, `-BasaltDir` is required here too) writes the SAME config bytes and prints:
  `mode: Hybrid (Basalt) - local_generate answered by Basalt v0.7.3 at http://127.0.0.1:8080/v1/chat/completions, model qwen4. Start it: <the same command>`
  On a fresh machine, `install.ps1 -Local` prints `mode: Local (Ollama) - model devstral-cc [dev].` and
  writes no `DRDAD_*` value.
  Refused: `install.ps1 -LocalBasalt -BasaltDir D:\Basalt` without cuBLAS 13 on `PATH` prints
  `install refused: Basalt not ready - D:\Basalt\bin\basalt.exe --version failed (cuBLAS 13 DLLs on PATH?). Nothing was changed; -Server Ollama selects Ollama.`
  and exits non-zero; the settings and the generated config are as they were.
  Newer version: `INFO: Basalt v0.7.4 is newer than the measured v0.7.3 (docs/measurements/basalt-20261214.md).`
  Run time, `dad doctor` with Basalt recorded and not started: `mode: Local (Basalt)` then
  `WARNING: Basalt not answering at http://127.0.0.1:8080/health - start it: Set-Location "D:\Basalt"; .\bin\basalt.exe serve --config "C:\Users\<you>\.claude\drdad\basalt_config.json" --fit-max-tokens`.
- **UNMEASURED (stated as such wherever the documents mention them):** `local_generate` against Basalt;
  the config-file `fit-max-tokens` switch alone (the CLI flag is measured); a config outside the Basalt
  folder and an absolute pack path; a Claude Code setting that declares the model's context; the thinking
  level through Claude Code (pinned as "the server's default; the kit sets none"); quality between pack A
  and Ollama's q4_K_M; working vision on Basalt (`images=off`; measured 2026-12-16 only as the failure form
  without `--vision`: `API Error: 400 this server was started without image input (--vision), so it cannot read images`);
  pack B (the official NVFP4); `max-running` above 1; Basalt beside an Ollama draft model; any Basalt version but
  v0.7.3; any card but the RTX 5080 16 GB.
- **Out of scope:** the kit installs Basalt, CUDA, Python or a pack, or starts or stops a server; an
  automatic choice of Basalt; Basalt in Cloud mode; embeddings or vision on Basalt; OpenCode (R68, R69).
````

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: C12 (modified)
Stories citing them: none
Tasks citing them: T79.1 (DONE) cites C12, T79.2 (DONE) cites C12, T79.3 (DONE) cites C12, T79.4 (DONE) cites C12, T79.5 (DONE) cites C12, T79.6 (DONE) cites C12, T79.7 (DONE) cites C12, T79.8 (open) cites C12, T79.9 (DONE) cites C12, T79.10 (DONE) cites C12, T79.11 (DONE) cites C12, T79.12 (DONE) cites C12, T79.13 (open) cites C12
DONE work to review: T79.1, T79.2, T79.3, T79.4, T79.5, T79.6, T79.7, T79.9, T79.10, T79.11, T79.12
No story covers: none
<!-- change-impact:end -->
