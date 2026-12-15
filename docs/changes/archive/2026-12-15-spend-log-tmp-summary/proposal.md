# Change: spend-log-tmp-summary
Status: APPLIED 2026-12-15 (human)
Design: docs/DESIGN.md
Created: 2026-12-15

## Why
C14 as applied keeps every raw token line in a tracked journal that grows by one line per message and changes after every commit. The owner's call (2026-12-15): keep the raw lines in scratch (`_tmp/spend/`, purged like the rest of `_tmp`), roll them up at each close into a small committed summary of tokens in and out by model and backend, and add an estimated dollar cost - trends matter more than exact values. S85 is not built yet, so this change lands before any code follows C14.

## What changes

### MODIFIED C14
Base: 7e07a8b187ee
````
### C14: spend journal - raw lines in `_tmp/spend/`, a committed summary in `grades/spend-summary.jsonl`, estimated cost from a price file; counts only, append-only
- **Status: PROPOSED 2026-12-15 (change `spend-log-journal`, amended by change `spend-log-tmp-summary`).** Not yet implemented (S85).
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
````

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: C14 (modified)
Stories citing them: S85 (open) cites C14
Tasks citing them: T85.1 (open) cites C14, T85.2 (open) cites C14, T85.3 (open) cites C14, T85.4 (open) cites C14, T85.5 (open) cites C14, T85.6 (open) cites C14
DONE work to review: none
No story covers: none
<!-- change-impact:end -->
