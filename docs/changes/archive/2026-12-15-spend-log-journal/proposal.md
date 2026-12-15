# Change: spend-log-journal
Status: APPLIED 2026-12-15 (human)
Design: docs/DESIGN.md
Created: 2026-12-15

## Why
The owner wants to see, at the end of a project, where the tokens went: what the cloud spent and what the local model (Basalt, Ollama) did instead. C4 prints a run total and keeps nothing, and `local_generate` leaves no count at all, so two projects cannot be compared. This change pins ONE append-only journal, `grades/spend-log.jsonl`, with its line format and its writers, so a report can be built on it later.

## What changes

### ADDED C14
````
### C14: spend journal - `grades/spend-log.jsonl`, one line per measured message or local call, counts only, append-only
- **Status: PROPOSED 2026-12-15 (change `spend-log-journal`).** Not yet implemented.
- **Owner's request (2026-12-15):** a read-only journal of where each token came from and went, kept in
  `grades/spend-log.jsonl`, so a report can be queried and built from it later. **Only the journal and its
  writers are pinned here; the report (a query verb) is a LATER story and is out of this contract.**
- **PROPOSED, not decided by the owner:** every name, field and rule marked **[P]**; the owner approves or
  edits each when applying.
- **Evidence:** C4a (the transcript's `message.usage` fields and the per-`message.id` MAX counting rule,
  MEASURED 2026-09-30); `local-tools\Rag.cs` `LocalGenerateAsync` (the one place a local call is made; the
  Basalt/OpenAI-compatible answer is expected to carry `usage.prompt_tokens` / `completion_tokens` - UNMEASURED
  here, the first task measures it). Nothing in this contract changes C4: `dad run-summary` stays read-only
  and keeps printing its one total.

- **(a) The journal.** One file per project, `grades/spend-log.jsonl`, UTF-8 without BOM, LF, ASCII only,
  ONE JSON object per line, appended, never rewritten, never sorted, never truncated by a kit script
  **[P]**. It is COMMITTED with the project (not ignored) **[P]**, so a project's history travels with it.
  It holds COUNTS and NAMES only: never a prompt, a reply, a file path from a prompt, a command line or any
  credential value (the secret rules of CLAUDE.md apply; `scan-secrets.ps1` covers it).
- **(b) The two line shapes [P]** (key order as shown; a reader ignores keys it does not know):
  ```
  {"v":1,"ts":"2026-12-15T10:42:07Z","kind":"cloud","session":"<id>","msg":"<message.id>","model":"claude-sonnet-5-5","agent":"main","unit":"T81.3","in":1200,"out":340,"cache_read":98000,"cache_create":0}
  {"v":1,"ts":"2026-12-15T10:43:11Z","kind":"local","model":"qwen4","server":"basalt","ok":true,"in":210,"out":488,"ms":1730,"unit":"T81.3"}
  ```
  - `ts` is UTC, `Z`, whole seconds. `kind` is `cloud` or `local`. `v` is 1.
  - `cloud`: one line per DEDUPED message (C4a's per-`message.id` MAX rule), `msg` is that id, `model` the
    transcript's model id, `in`/`out`/`cache_read`/`cache_create` its `usage` numbers (0 when absent).
    `agent` is the subagent's name when the transcript says which one made the message, `main` for the
    orchestrating session, and `unknown` when it cannot be told **[P]** - whether the transcript carries the
    subagent name is UNMEASURED; until measured every line says `unknown` or `main`, never a guess.
  - `local`: one line per `local_generate` call, written by the server. `in`/`out` are the answer's token
    counts when it reports them and `null` when it does not (never an estimate from text length). `ms` is
    the elapsed milliseconds. `ok` is false when the call failed (then `out` is `null`). `server` is `basalt`
    or `ollama`, taken from `DRDAD_LOCAL_SERVER` (`ollama` when unset).
  - `unit` is the task id the line is attributed to, `""` when none **[P]**. A cloud line is attributed to
    the unit a `close-unit` closes: every not-yet-logged message since the previous journal line belongs to
    that unit. A local line carries the unit only if the caller says so; else `""`.
- **(c) The writers [P].**
  1. `dad spend-log` (new, `spend-log.ps1`): reads the session transcript the way `dad run-summary` finds it
     (C4b/C4c), and appends one `cloud` line for every message whose `msg` id is not already in the journal.
     Running it twice appends nothing the second time (idempotent by `msg`). It never edits an existing
     line. A missing transcript or a non-Claude-Code harness appends nothing and says why on one line (C4a's
     wording), exit 0.
  2. `close-unit` calls it after a successful close, with the unit id, and its failure NEVER fails the close
     (a journal gap is a warning, not a gate).
  3. `local-tools` `local_generate` appends the `local` line itself, to `<project>\grades\spend-log.jsonl`
     where `<project>` is the parent of the first docs root, and ONLY when that `grades` folder already
     exists (so the server never creates folders in a project that is not a kit project). Its write failing
     is silent to the caller: the draft is still returned.
  No other script or tool writes the journal. No hook, gate or finding reads it to block anything.
- **(d) Read-only means.** Writers only APPEND the lines above. `dad run-summary` stays read-only and
  unchanged. The journal changes no state that any gate, grade or finding reads; deleting it loses history,
  not function.
- **(e) What the later report may rely on.** `kind`, `model`, `server`, `agent`, `unit` and `ts` are enough to
  total by model, by backend (cloud vs Basalt vs Ollama), by agent, by task, and (via `docs/TASKS.md`
  headings) by story. The report is a later story and may add a query verb; it must not need a field that
  is not listed here without a `/change`.
- **(f) Worked example.** Closing T81.3 writes, for the 40 new cloud messages since the previous line, 40
  `cloud` lines with `"unit":"T81.3"`; two `local_generate` calls made during the unit (each already
  journaled by the server, with `"unit":""`) stay as they are. Running `dad spend-log` again appends nothing.
  With no `grades` folder (a corpus root), `local_generate` appends nothing and still answers. With
  Ollama and an answer carrying no usage, the line is `...,"server":"ollama","ok":true,"in":null,"out":null,"ms":2100,...`.
- **(g) Cases the story must hold:** idempotence by `msg`; the MAX-per-`message.id` rule gives the same
  numbers `dad run-summary` prints for the same window; a stub server answering with and without `usage`;
  no `grades` folder means no write and no new folder; a failed append does not change `local_generate`'s
  answer or a close's exit code; no line contains prompt or reply text (seed: a prompt string, then search
  the journal for it); the file is ASCII, LF, no BOM; `close-unit` still closes when `spend-log.ps1` is
  missing or throws.
````

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: C14 (added)
Stories citing them: none
Tasks citing them: none
DONE work to review: none
No story covers: C14
<!-- change-impact:end -->
