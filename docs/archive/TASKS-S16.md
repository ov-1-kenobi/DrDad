# Archived tasks - story S16
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T16.1 - MEASURE whether current Claude Code still runs the kit's local `-cc` models (feeds /design and Story S17's smoke check)   [research]   (Story S16)
- **Goal:** Produce a version-stamped MEASURED-FACTS RECORD of what the installed Claude Code does with the
  kit's local Ollama models (R1), why 2.1.285 rejected `--model qwen3-14b-cc`, and end with a recommendation
  for `/design`.
- **Touches:** NO kit code changes. The record is returned in the completion report / grade card and
  appended to Story S16's Dev notes in `docs/STORIES.md` only if the human asks. `docs/DESIGN.md` is NOT
  edited. Scratch files live under `_tmp/` (gitignored) only.
- **Do:**
  1. **Stamp (AC1):** run `claude --version`; record the exact string and the OS. Say whether it differs
     from 2.1.285 (T10.6's failing run) and 2.1.191 (older transcripts where `-cc` models worked; C4a's
     MEASURED-LOCAL note in `docs/DESIGN.md`).
  2. **Read the kit setup (no changes):** `models.json` maps aliases to `-cc` names (dev=devstral-cc,
     coder=qwen3-coder-30b-cc, oss=gpt-oss-20b-cc, gemma=gemma4-cc, quality=qwen3-coder-next-cc,
     fast=qwen3-14b-cc); `sync-models.ps1` generates each Modelfile (`FROM <base>` + `PARAMETER num_ctx`);
     `use-model.ps1` only edits `env.ANTHROPIC_MODEL` in `%USERPROFILE%\.claude\settings.json`, and local
     mode = an Ollama `env.ANTHROPIC_BASE_URL` there. READ the user's settings.json and `ollama list` to
     record (names only, no values that look like secrets) which `-cc` models exist and whether the base URL
     is set. Do NOT run `use-model`, `install`, or `sync-models` (they write user-level state).
  3. **Headless matrix (per-process env vars only):** from a scratch dir under `_tmp/`, run with forward-slash
     paths and `< /dev/null` (RECIPES.md capture recipe), one row per attempt, using a model that exists in
     `ollama list` (prefer `qwen3-14b-cc`): (a) `ANTHROPIC_BASE_URL=<the Ollama URL from step 2>
     ANTHROPIC_MODEL=qwen3-14b-cc claude -p "Reply with the single word: pong" --max-turns 1 < /dev/null`;
     (b) same env plus `--model qwen3-14b-cc`; (c) same with the tag used by the Modelfile's base. Record per
     row: the exact command (env values redacted), exit code, the verbatim error or reply, and which model
     the transcript/output says answered. Also test whether `ANTHROPIC_MODEL` is overridden (the 2.1.285
     symptom).
  4. **Configuration attempt (smallest first):** the error text names `modelOverrides` / `modelPicker`. Read
     `claude --help` and the error text; try a PROJECT-level `.claude/settings.json` in the scratch dir
     (and `--settings <scratch file>` or `--setting-sources` if the CLI offers them) before anything
     user-level. Record the smallest config that makes a local model load and answer one prompt, where it
     lives (user vs project settings), and whether the kit's installer could write it. If no route works,
     say plainly that no route exists on this version.
  5. **Version bisect (only if broken and cheap):** state the newest version known to work without config
     (2.1.191 is known from transcripts; do not install other versions globally - if bisecting needs
     `npm install -g`, STOP and report the exact command). Otherwise write "unknown".
  6. **Interactive:** an interactive session (`use-model` then `claude`, and `/model qwen3-14b-cc` inside it)
     cannot be scripted. Say exactly which of the headless results transfer, and mark every interactive
     row "NEEDS HUMAN" with the exact keystrokes/commands for the human to run and what to report.
  7. **Present a measured table** (C2/T9.5 style: item, observed, evidence/command) covering: version, `-cc`
     models present, the route via `use-model.cmd` (its own name), env var, `--model`, `/model` (NEEDS HUMAN), config route, newest known
     good version. End with a **Recommendation for /design** (contract amendment vs new story vs "not
     broken"; what "local model resolves" should mean for R40's smoke check) and a final line naming which
     rows feed S17.
  8. **Revert and confirm (AC3):** delete the scratch dir contents; confirm `%USERPROFILE%\.claude\
     settings.json` and the machine PATH are byte-identical / unchanged (compare a hash taken before step 2
     with one after), and no global model config changed.
  9. **CONSENT GUARD (R35):** scratch runs under `_tmp/` with per-process env vars only. Do NOT change global
     model configuration, `%USERPROFILE%\.claude` settings, or the machine PATH. If a configuration attempt
     needs a user-level write, STOP that attempt and report the EXACT file and write needed and why. No
     secret (token, auth header) goes into the record.
- **Acceptance:** a record exists (in the completion report/grade card) that (AC1) states the exact
  `claude --version` and OS; (AC2) states plainly whether a local `-cc` model can answer a prompt headless
  and (marked NEEDS HUMAN if untested) interactively, by what exact command or config, OR that no route
  exists on this version; (AC3) confirms `%USERPROFILE%\.claude\settings.json` hash and PATH unchanged and
  scratch removed; and ends with a recommendation for `/design`. Any attempt blocked by the consent guard
  lists the exact write it needs.
- **Depends on:** none
- **Refs:** Story S16 (Behavior, AC1-AC3); `docs/DESIGN.md` R1, R34, R35, R40 and C4a's MEASURED-LOCAL note
  (T10.6 finding: 2.1.285 rejected `--model qwen3-14b-cc`, "isn't described by this version's model
  catalog", and overrode `ANTHROPIC_MODEL`); `docs/RECIPES.md` (the `claude -p` capture recipe: forward-slash
  paths, `< /dev/null`); `models.json`, `use-model.ps1`, `sync-models.ps1`; T9.5 and T14.1 (same measurement
  shape).
- **Context:** READ Story S16 directly. Spike: no kit code, no DESIGN edit; if local is broken the outcome
  is a proposal for `/design`, not a fix here. Do this before Story S17's smoke check is finalized. Kit
  text stays ASCII.

