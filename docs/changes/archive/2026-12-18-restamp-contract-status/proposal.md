# Change: restamp-contract-status
Status: APPLIED 2026-12-18 (human)
Design: docs/DESIGN.md
Created: 2026-12-18

## Why
The status lines of C4e, C12, C13 and C14 still read "Not yet implemented" or PROPOSED, but S86, S79, S81 and S85 are DONE and graded. Each MODIFIED item below changes ONE status line and nothing else; the text is copied unchanged from the design. Still undecided and NOT touched here: every string marked [P] in C13 and C14 (the design says they are PROPOSED, not decided by the owner) - they stay open questions for the owner.

## What changes

### MODIFIED C4e
Base: 80a852521cb9
````
#### C4e: Tokens from SUBAGENT transcripts - the files read, the dedupe, what is printed (extends C4a)
- Added 2026-12-15 (human), change run-summary-subagent-tokens.
- **Status: IMPLEMENTED in S86 (proposed 2026-12-15, change `run-summary-subagent-tokens`).** It EXTENDS C4a and
  supersedes it in ONE place only: C4a says the script "streams the session transcript" (one file); from this
  contract on it reads the main transcript AND the subagent files below. Everything else in C4a stands: the
  per-`message.id` MAX counting rule, the mixed-and-foreign-transcript rules, the three printed fields (in / out /
  cache read) and every fallback line. C4b (session discovery) and C4c (scope boundary) are unchanged.
- **Evidence (measured, one session):** `docs/measurements/spend-log-20261215.md`, Claude Code 2.1.335. Subagent
  assistant messages are NOT in the main session file. They are in `<session-id>\subagents\agent-<agentId>.jsonl`,
  next to a `agent-<agentId>.meta.json` (the measured session: 45 agents, 90 files, 1309 assistant entries across the
  subagent files against 443 in the main file). Every subagent entry has `isSidechain: true`, an `agentId`, the same
  `message.usage` shape as C4a, the same `version` / `sessionId` stamp, and a top-level `attributionAgent` naming
  the agent (1309 of 1309). The `<session-id>` folder name equals the main transcript's file name without `.jsonl`.
  Stamp: MEASURED 2026-12-15 against Claude Code 2.1.335 (the layout fact; see "Stamps and drift" below).
  Not measured: any layout of an older Claude Code, and a subagent that launches another subagent.
- **Files read [P].** `M` = the main transcript C4b records (or `-TranscriptPath`). The subagent files are
  `<directory of M>\<M's file name without .jsonl>\subagents\agent-*.jsonl`, every one of them, no recursion. A
  `.meta.json` is never read. A subagent folder that does not exist, or holds no `agent-*.jsonl`, is NOT an error.
  If `M` itself is missing, C4a's missing-file line stands and the subagent files are NOT read on their own (a
  total built from subagents alone would pass as the whole).
- **Counting.** C4a's rule applied across ALL the files read together: usage is the per-field MAX over each
  `message.id`, whichever file the entry sits in, so an id found in two files merges and counts once. The
  printed entry count is the number of DEDUPED messages over all files. The window is C4b/C4c's start, applied to
  every entry's own timestamp in every file. C4a's skip rules (a model that is neither `claude-*` nor a `-cc` name,
  `<synthetic>`, no usage, no `version`/`sessionId`) apply entry by entry in every file, and the skipped count is
  named as C4a requires.
- **What is printed [P].** The C4a line keeps its three fields, its provenance and its version stamp
  (`$MeasuredClaudeCodeVersion`, unchanged); only the source text names the extra files. With subagent files:
  ```
  [run-summary] tokens: 3,900 in / 800 out / 150,000 cache read
                (source: transcript main.jsonl + 2 subagent file(s), 5 assistant entries, Claude Code 2.1.285)
  [run-summary] tokens by source: main 2 entries 1,500 in / 300 out / 50,000 cache read; subagents 3 entries 2,400 in / 500 out / 100,000 cache read
  ```
  The second line is printed only when at least one subagent entry was counted. An entry's "source" is `subagents`
  when its file is an `agent-*.jsonl`, else `main`; after the merge, an id present in both counts under `main`.
  When no subagent file was read the output is exactly what C4a printed before this change, with the note
  `(no subagents folder: main transcript only)` added inside the source parentheses so the gap is visible:
  ```
  [run-summary] tokens: 1,500 in / 300 out / 50,000 cache read
                (source: transcript main.jsonl (no subagents folder: main transcript only), 2 assistant entries, Claude Code 2.1.285)
  ```
  A subagent file that cannot be opened is skipped and counted: `, <n> subagent file(s) unreadable` after the
  entry count; a line in it that is not JSON is skipped silently, as in the main file. The per-agent breakdown
  (`attributionAgent`) is NOT printed here; it belongs to the spend journal (C14).
- **Worked example.** Main file: `msg_a` (1,000 in / 200 out / 50,000 cache read) and `msg_b` (500 / 100 / 0).
  `agent-1.jsonl`: `msg_c` (2,000 / 400 / 100,000) in two content-block entries with the same usage, and `msg_d`
  twice with `output_tokens` 50 then 80 and input 300. `agent-2.jsonl`: `msg_e` (100 / 20 / 0). Merged by `message.id`
  with the per-field MAX: main = 2 messages, 1,500 in / 300 out / 50,000 cache; subagents = 3 messages (`msg_c`,
  `msg_d` at 80 out, `msg_e`), 2,400 in / 500 out / 100,000 cache; total 5 messages, 3,900 / 800 / 150,000 - the
  first example above. With the folder `main\subagents` deleted the same main file prints the second example.
- **Stamps and drift.** The stamp above is the LAYOUT fact (where subagent messages are written). It is NOT the
  version `dad-run-summary.ps1` prints and does not change `$MeasuredClaudeCodeVersion` (2.1.285, the C4a cloud
  stamp) or `$MeasuredLocalClaudeCodeVersion` (2.1.191): those tie the usage FIELD names, which this contract does
  not alter. The two existing drift cases ("R40 AC7: measured-version stamp is locked ..." and the C4a stamp case)
  read the FIRST `MEASURED <date> against Claude Code <v>` line at the start of a line, and the C4a section only;
  this contract's stamp is written mid-line and sits after C4a, so neither case is affected and neither needs the
  new stamp. A NEW case pins the layout fact with a fixture instead (see below). The local backend's subagent
  layout is UNMEASURED; a local-model session still reads whatever files exist and the local stamp is unchanged.
- **C14 consistency.** `dad spend-log` (C14) reads the SAME file set with the SAME dedupe and window; for one
  window, the cloud totals of its raw lines equal this script's total. `dad run-summary` stays read-only.
- **Cases the story must hold:** the worked example's two outputs on a fixture (counts-only transcripts, no prompt
  text); an id in two files counts once; a missing subagents folder prints the note and the C4a numbers; a missing
  main file prints C4a's line and reads no subagent file; an unreadable subagent file is counted not fatal; the window
  excludes a subagent entry older than the start; the two drift cases still pass unchanged; seeds: read only the
  main file (the total and the by-source line fail), sum instead of MAX (the merged id double-counts).
````

### MODIFIED C12
Base: fd9f1d4914a0
````
### C12: R65-R67 Basalt as a named local server - the servers manifest, selection, the readiness check, the generated config, teardown
- Amended 2026-12-17 (human), change c12-long-session-measured.
- **Status: DECIDED 2026-12-14 (human, `/design`; `-WithOllamaModels` by change
  `basalt-ollama-models-switch`); IMPLEMENTED in S79.**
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

### MODIFIED C13
Base: 35e1c404df81
````
### C13: R61 web grounding - the search provider, the capture folder, the provenance header, committed, no cache
- Added 2026-12-15 (human), change web-search-rework-contract.
- **Status: DECIDED 2026-12-15 (human, `/design` session; this contract by change
  `web-search-rework-contract`); IMPLEMENTED in S81.**
- **Owner's decisions (2026-12-15):** (a) provider: NONE by default; Exa when the environment variable
  `EXA_API_KEY` is set. (b) ONE capture folder: `docs/sources`. (c) captures are COMMITTED, not ignored.
  (d) NO direct-link cache. Existing captures: pages already under `docs/web` in a project are LEFT IN
  PLACE, still indexed, read-only; only NEW captures go to `docs/sources`.
- **PROPOSED, not decided by the owner:** every string, name and format marked **[P]** below. They are the
  drafter's choice so two developers cannot diverge; the owner approves or edits each one when applying.
- **Evidence:** `docs/sources/S078-exa-api-reference-search-openapi.md` (endpoint, auth, request, response,
  error envelope), `S079-exa-api-reference-error-codes.md` (status handling), `S080-exa-docs-rate-limits-plans.md`
  (free tier, 10 QPS). Fetched 2026-12-15 from Exa's own pages; the pages are undated and "subject to change".
  Today's code: `local-tools\Rag.cs` `WebDir` (`<docs root>\web`), `IngestUrlAsync` (`# Source: <url>` header
  only, a PDF written raw), `WebSearchAsync` (scrapes `https://html.duckduckgo.com/html/`).

- **(a) The provider.**
  - **Selection.** The provider is `exa` when the environment variable `EXA_API_KEY` is set and non-empty, else
    `none`. No other selector exists **[P]** (no provider-name variable). The variable is read at call time and
    held by NAME only: its value is never written to a file, a log, an exception text or a tool answer.
  - **Provider `none` (the default, and always offline-safe).** `web_search` makes NO network call and answers
    exactly this one line **[P]**:
    `web_search: no search provider configured - give a link to ingest_url. (EXA_API_KEY is not set.)`
    The phrase `no search provider configured - give a link to ingest_url` is the pinned part a case matches.
  - **Provider `exa`.** One request per call, no paging:
    `POST <LOCALTOOLS_SEARCH_URL>` with headers `x-api-key: <the value of EXA_API_KEY>` and
    `Content-Type: application/json`, body (compact JSON, this key order)
    `{"query":"<query>","numResults":<k>,"contents":{"highlights":true}}` [S078]. `LOCALTOOLS_SEARCH_URL`
    defaults to `https://api.exa.ai/search`. **The variable is OUR test seam [P]: Exa documents no base-URL
    override** (S078 lists one server), so a case points it at a local `HttpListener` stub; production leaves it
    unset. `k` is the tool's existing `k` (default 5) clamped to 1..10 **[P]** (S078 allows 1..100).
  - **A 200 answer** [S078]: `results[]`, each with `title` and `url` (required) and optional `publishedDate`
    (ISO 8601, estimated) and `highlights` (string array). Every other field is ignored. The tool prints one
    block per result, in the provider's order **[P]**:
    ```
    1. <title> - <url>
       published: <YYYY-MM-DD>            (only when publishedDate is present; the date part only)
       <first highlight, cut at 200 characters, whitespace collapsed>   (only when a highlight is present)
    ```
    No other header or footer. Zero results: `No results for "<query>".` **[P]**.
  - **Errors** (the key's value never appears in any of these). One retry only, for the retryable statuses
    [S079]: 429 waits `Retry-After` seconds when the header is present, capped at 10 s, else 2 s; 500, 503
    and 504 wait 2 s. The retry's failure is final. 400, 401, 402 and 403 are never retried. Answers **[P]**:
    - 400: `web_search: the search provider rejected the request (HTTP 400).`
    - 401, 402, 403: `web_search: the search provider refused the key in EXA_API_KEY (HTTP <code>) - check the key and its credit; meanwhile give a link to ingest_url.`
    - 429: `web_search: the search provider's rate limit was hit (HTTP 429) - try again shortly, or give a link to ingest_url.`
    - 500, 503, 504: `web_search: the search provider failed (HTTP <code>) - try again, or give a link to ingest_url.`
    - not reachable (DNS, connect, timeout): `web_search: could not reach the search provider (are you online?) - give a link to ingest_url.`
    No error answer carries the response body or any request header.
  - **DuckDuckGo is gone.** No source file names `html.duckduckgo.com`. The `web_search` tool description
    **[P]**: `ONLINE ONLY. Search the web through the configured provider (Exa when EXA_API_KEY is set; otherwise it says none is configured). When you know the link, call ingest_url instead.`
  - **Worked example.** `EXA_API_KEY` unset: `web_search("claude code context")` -> the one `none` line above,
    no request sent. `EXA_API_KEY` set, stub answering `{"results":[{"title":"Model configuration","url":"https://code.claude.com/docs/en/model-config","publishedDate":"2026-11-02T10:00:00.000Z","highlights":["Set CLAUDE_CODE_MAX_CONTEXT_TOKENS to the window size"]}]}`
    -> `1. Model configuration - https://code.claude.com/docs/en/model-config` / `   published: 2026-11-02` /
    `   Set CLAUDE_CODE_MAX_CONTEXT_TOKENS to the window size`. Stub answering 429 with `Retry-After: 1`, then 200
    -> the results (one retry after 1 s). Stub answering 401 -> the 401 line with `HTTP 401`, no key text.

- **(b) The capture folder and the provenance header.**
  - **Folder.** Every capture `ingest_url` makes lands in `docs/sources` of the project (the first docs root's
    `sources` folder; today's `WebDir` becomes `<docs root>\sources`). For a corpus root,
    `local-tools.exe --ingest <url> <root>` writes `<root>\sources\<file>` **[P]** (today `<root>\web\`);
    `dad corpus ingest` follows (its own `web\` mention in `corpus.ps1` is updated by S81). `research-agent`
    already writes `docs/sources` and is unchanged.
  - **File name.** The same slug as today: the URL with every run of non-alphanumerics replaced by `-`, then
    `-` and the first 8 hex digits of the URL's hash, then `.md` (or `.pdf`). It starts with the scheme
    (`https---...`), so it can NEVER equal a ledger name `S<nnn>-<slug>`.
  - **A `.md` capture** (an HTML page or any text) begins with exactly these lines, a blank line, then the text:
    ```
    # Source: <the URL as given>
    Fetched: <YYYY-MM-DD>
    ```
    The first line is unchanged from today. `Fetched:` is the UTC date of the fetch, ISO `YYYY-MM-DD` **[P]**.
  - **A `.pdf` capture** is written byte for byte as fetched (a header would corrupt it). Its provenance is a
    SIDECAR file next to it, `<slug>.pdf.source.md`, holding exactly three lines **[P]**:
    ```
    # Source: <the URL as given>
    Fetched: <YYYY-MM-DD>
    File: <slug>.pdf
    ```
    The sidecar is a `.md`, so it is indexed and searchable. (A ledger row was rejected: the ledger is owned by
    `research-agent`; `ingest_url` never writes `docs/SOURCES.md`.)
  - **The answer line** names the new folder: `Ingested <url> -> sources/<file>. <index result>` (today
    `web/<file>`). A fetch failure keeps today's `Could not fetch <url> (are you online?): <reason>`.
  - **`source-stats` (a CONSEQUENCE of this folder - decide it).** Today `source-stats.ps1` WARNs once per file in
    `docs\sources` that is not named `S<nnn>-*`, and ONE aggregated WARN for unnamed pages in `docs\web`. With
    captures landing in `docs\sources`, a page named like the slug above counts into ONE aggregated WARN, never
    a per-file one **[P]**: `<n> capture(s) in docs\sources\ (written by ingest_url) are not named S<nnn>-<slug> so they are not in the ledger - rename the ones you keep and add a row`.
    A file not named `S<nnn>-*` and not starting `https---` keeps today's per-file WARN. The legacy
    `docs\web` rule is unchanged (those pages stay where they are).
  - **Worked example.** `ingest_url("https://code.claude.com/docs/en/model-config")` on 2026-12-15 in a project
    -> `docs/sources/https---code-claude-com-docs-en-model-config-1c56a930.md` starting `# Source: https://code.claude.com/docs/en/model-config`
    / `Fetched: 2026-12-15` / blank line / the text; answer
    `Ingested https://code.claude.com/docs/en/model-config -> sources/https---code-claude-com-docs-en-model-config-1c56a930.md. <index result>`.
    A PDF at `https://example.com/spec.pdf` -> `docs/sources/https---example-com-spec-pdf-<8hex>.pdf` and
    `docs/sources/https---example-com-spec-pdf-<8hex>.pdf.source.md`. Corpus:
    `local-tools.exe --ingest https://example.com/a C:\corp` -> `C:\corp\sources\https---example-com-a-<8hex>.md`.

- **(c) Committed.** Captures in `docs/sources` are COMMITTED (not ignored), as the research captures already
  are. NO `.gitignore` line is added: neither this kit's `.gitignore` nor the one `new-project.ps1` writes
  ignores `docs/sources` today, and that stays true (T81.5 pins it with a case). The secret rules still apply:
  a capture is a public page, never a credential; `scan-secrets.ps1` covers `docs\`.

- **(d) No cache.** There is no link -> answer cache and no cache file. The capture folder is the memory: a page
  already captured is found by `search_datasheets`. A second `ingest_url` of the SAME URL maps to the SAME slug,
  so it OVERWRITES that file (and its sidecar) and refreshes `Fetched:` - never a second file **[P]**.
  Worked example: `ingest_url` of the URL above on 2026-12-15 and again on 2026-12-20 leaves ONE file whose
  `Fetched:` reads `2026-12-20`.

- **Existing captures.** Pages already in a project's `docs/web` are left in place, read-only, still indexed;
  nothing moves or deletes them, and no tool writes there again. `search_datasheets` and `--reindex` keep
  reading every folder under the docs root.

- **Offline.** With no `EXA_API_KEY`, `web_search` makes no request. With the network unreachable, `web_search`
  and `ingest_url` say so (the lines above and today's `Could not fetch`) and the server keeps running; the
  kit works offline exactly as today. Nothing in this contract changes the rule that web tools are the
  `local-tools` ones and not the built-in WebSearch / WebFetch.

- **Cases S81 must hold (stub server, never the real network):** a `none` answer and zero requests; an Exa
  request's method, URL (from `LOCALTOOLS_SEARCH_URL`), headers and body bytes; the 200 rendering; each error
  line and the one retry; no answer or log carries the key's value; `ingest_url` writes ONE file with the two
  header lines, and a PDF its sidecar; a repeat overwrites; the answer line says `sources/`; no `web/` write;
  the advertised tool list names `web_search` and `ingest_url` and no built-in web tool.
````

### MODIFIED C14
Base: 75c587c26062
````
### C14: spend journal - raw lines in `_tmp/spend/`, a committed summary in `grades/spend-summary.jsonl`, estimated cost from a price file; counts only, append-only
- Amended 2026-12-15 (human), change spend-log-tmp-summary.
- **Status: IMPLEMENTED in S85 (proposed 2026-12-15, change `spend-log-journal`, amended by change `spend-log-tmp-summary`).**
- **Owner's request (2026-12-15):** record where each token came from and went, keep the raw detail in scratch
  and purge it like `_tmp`, and keep a SUMMARY at each close - tokens in and out by model and backend, plus an
  estimated dollar cost ("as close as we can get; trends matter more than exact values"). **Only the files, their
  line formats and their writers are pinned here; the report / query verb is a LATER story.**
- **PROPOSED, not decided by the owner:** every name, field and rule marked **[P]**.
- **Evidence:** C4a (the transcript's `message.usage` fields and the per-`message.id` MAX counting rule,
  MEASURED 2026-09-30); `local-tools\Rag.cs` `LocalGenerateAsync` (the one place a local call is made; the
  Basalt/OpenAI-compatible answer is expected to carry `usage.prompt_tokens` / `completion_tokens` - UNMEASURED
  here, the first task measures it); `close-unit.ps1`'s `_tmp` sweep (a story close deletes `_tmp` files
  untouched for an hour, never anything git tracks) and `.gitignore` (`_tmp/` is ignored). Nothing in this
  contract changes C4: `dad run-summary` stays read-only and keeps printing its one total.

- **(a) Three files, three jobs [P].**
  1. **Raw journal** - `_tmp/spend/spend-raw.jsonl`: one JSON line per measured cloud message or local call,
     APPENDED only. It is scratch: gitignored, swept with `_tmp`, and nothing may depend on it surviving. A
     missing file is an empty journal.
  2. **Summary** - `grades/spend-summary.jsonl`: one line per CLOSED UNIT and, at a story-level close, one
     line for the STORY. COMMITTED with the project, appended by `close-unit` BEFORE its commit so each unit's
     line lands in that unit's own commit (no dirty tree after a close). Append-only, never rewritten.
  3. **Prices** - `grades/spend-prices.json`: the owner's own price table (USD per million tokens), committed.
     The kit ships it with every price `null` and never invents one (see (e)).
  All three hold COUNTS and NAMES only: never a prompt, a reply, a file path from a prompt, a command line or
  any credential value (CLAUDE.md's secret rules apply; `scan-secrets.ps1` covers `grades\`). UTF-8 without
  BOM, LF, ASCII only.
- **(b) Raw line shapes [P]** (key order as shown; a reader ignores keys it does not know):
  ```
  {"v":1,"ts":"2026-12-15T10:42:07Z","kind":"cloud","session":"<id>","msg":"<message.id>","model":"claude-sonnet-5-5","agent":"main","in":1200,"out":340,"cache_read":98000,"cache_create":0}
  {"v":1,"ts":"2026-12-15T10:43:11Z","kind":"local","model":"qwen4","server":"basalt","ok":true,"in":210,"out":488,"ms":1730}
  ```
  - `ts` is UTC, `Z`, whole seconds. `cloud`: one line per DEDUPED message (C4a's per-`message.id` MAX rule),
    `agent` is the subagent's name when the transcript says which one made the message, `main` for the
    orchestrating session and `unknown` when it cannot be told - whether the transcript carries the subagent
    name is UNMEASURED, so until measured every line says `main` or `unknown`, never a guess.
  - `local`: one line per `local_generate` call, written by the server. `in`/`out` are the answer's token
    counts when it reports them and `null` when it does not (never an estimate from text length). `ok` is
    false when the call failed (then `out` is `null`). `server` is `basalt` or `ollama` from
    `DRDAD_LOCAL_SERVER` (`ollama` when unset).
  - There is NO `unit` in a raw line: attribution is done by the roll-up in (c), from the timestamps.
- **(c) The summary line, and who writes what [P].**
  1. `dad spend-log` (new, `spend-log.ps1`) reads the session transcript the way `dad run-summary` finds it
     (C4b/C4c) and appends one raw `cloud` line for every message whose `msg` id is not already in the raw
     journal. Idempotent by `msg`; never edits a line. A missing transcript or non-Claude-Code harness appends
     nothing and says why on one line (C4a's wording), exit 0. It creates `_tmp/spend/` when `_tmp` exists, and
     does nothing when the project has no `_tmp` folder (a corpus root, a non-kit project).
  2. The `local-tools` server appends the raw `local` line itself, to `<project>\_tmp\spend\spend-raw.jsonl`
     (`<project>` = the parent of the first docs root) ONLY when `<project>\_tmp` already exists; it never
     creates `_tmp`. A failed write is silent to the caller: the draft is still returned.
  3. `close-unit`, for every unit it closes, calls `dad spend-log`, then ROLLS UP: it totals every raw line
     with `ts` later than the previous summary line's `ts` (or all of them, for the first), and appends ONE
     summary line to `grades/spend-summary.jsonl` before its commit. At a story-level close it also appends
     one `"kind":"story"` line summing the story's unit lines. Any failure of this step is a WARN and NEVER
     fails or blocks the close (a journal gap is a warning, not a gate).
  4. The summary line [P]:
     ```
     {"v":1,"ts":"2026-12-15T11:00:00Z","kind":"unit","id":"T81.3","story":"S81","cloud":{"claude-sonnet-5-5":{"msgs":40,"in":48000,"out":13600,"cache_read":3920000,"cache_create":0}},"local":{"basalt/qwen4":{"calls":2,"ok":2,"in":420,"out":900,"ms":3400}},"usd":{"cloud_est":1.23,"local_would_have_cost_est":0.01,"prices_as_of":"2026-12-15"}}
     ```
     `cloud` is keyed by the transcript's model id; `local` by `<server>/<model>`. `in`/`out` of a local entry
     are sums of the non-null values, with `"unknown_calls":<n>` added when any call had `null`. `kind` is
     `unit` or `story`; a `story` line carries `"id":"S81"` and no `story` key.
  No other script or tool writes these files. No hook, gate or finding reads the raw journal to block
  anything; `dad-guard` never counts `_tmp\spend\` or `grades\spend-summary.jsonl` as unverified work.
- **(d) The purge.** The raw journal is scratch: `_tmp` sweeps (an hour, at a story close; `dad tidy`) may
  delete it at any time, and deleting it loses detail, not function. Because the roll-up reads the raw lines
  at EVERY unit close, the summary has already been written for every closed unit before any sweep can reach
  the lines. Only the not-yet-closed unit's raw lines can be lost to a sweep, and then that unit's summary
  line says `"partial":true`.
- **(e) The estimated cost [P].** `grades/spend-prices.json`:
  ```
  {"v":1,"as_of":null,"note":"ESTIMATES - trends matter more than exact values; fill from your own price list","reference_model":null,"models":{"claude-sonnet-5-5":{"in":null,"out":null,"cache_read":null,"cache_create":null}}}
  ```
  Each price is USD per million tokens, or `null` = unknown. The kit ships every price `null` and NEVER fills
  one from memory; the owner enters them. `usd.cloud_est` is the sum over cloud models of tokens x price / 1e6;
  when any needed price is `null` the field is `null` (never a partial sum presented as a total), and a
  `"missing_prices":["<model>", ...]` key names which. `usd.local_would_have_cost_est` prices the LOCAL
  tokens at `reference_model`'s prices - what the cloud would have charged - and is `null` when
  `reference_model` or its prices are `null`. Local compute is counted as $0 (no electricity estimate).
  `prices_as_of` copies `as_of`. A summary line's number is only as good as the owner's table; the file says so.
- **(f) The close documentation [P].** At a story-level close, `close-unit` adds one line to
  `grades/<story>_EVIDENCE.md`: `Spend (estimate, <prices_as_of or "no prices">): cloud in/out <n>/<n> tokens,
  ~$<x or n/a>; local in/out <n>/<n> tokens (<k> calls), would-have-cost ~$<y or n/a>.` taken from the
  story's `grades/spend-summary.jsonl` line.
- **(g) What the later report may rely on.** `kind`, `id`, `story`, the `cloud` and `local` maps and `usd`
  are enough to total by model, by backend (cloud vs Basalt vs Ollama), by task and by story, and to compare
  projects by their `grades/spend-summary.jsonl`. The report is a later story; it must not need a field not
  listed here without a `/change`.
- **(h) Worked example.** Closing T81.3 after 40 new cloud messages and two `local_generate` calls: the raw
  journal holds 42 lines (written as they happened), `close-unit` appends the one unit line above to
  `grades/spend-summary.jsonl` before its commit, so `git status` is clean afterwards. With every price `null`
  the `usd` entry reads `{"cloud_est":null,"local_would_have_cost_est":null,"prices_as_of":null,"missing_prices":["claude-sonnet-5-5"]}`.
  After the owner fills the table the next close shows numbers; earlier lines are not rewritten. With no
  `_tmp` folder, nothing is written raw and the unit line carries empty maps. A raw journal swept to nothing
  between two closes gives a unit line with `"partial":true` and empty maps.
- **(i) Cases the story must hold:** idempotence of `dad spend-log` by `msg`; the MAX-per-`message.id` rule
  gives the same totals `dad run-summary` prints for the same window; the roll-up writes ONE unit line per
  close and none twice; the summary lands in the unit's own commit and the tree is clean after a close; a stub
  server answering with and without `usage`; no `_tmp` means no raw write and no new folder; a failed append
  or roll-up changes neither `local_generate`'s answer nor a close's exit code; no line contains prompt or
  reply text (seed: a prompt string, then search all three files for it); all `null` prices give `null` costs
  and name the missing models; a filled table gives the pinned arithmetic on a fixture; the story-level close
  writes the story line and the EVIDENCE line; files are ASCII, LF, no BOM.

## Components
````

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: C4e (modified), C12 (modified), C13 (modified), C14 (modified)
Stories citing them: S81 (DONE) cites C13, S85 (DONE) cites C14, S86 (DONE) cites C4e
Tasks citing them: none
DONE work to review: S81, S85, S86
No story covers: none
<!-- change-impact:end -->

## Follow-up
- 2026-12-18 S81: no rework - status line only
- 2026-12-18 S85: no rework - status line only
- 2026-12-18 S86: no rework - status line only
