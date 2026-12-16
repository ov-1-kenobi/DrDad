# Change: run-summary-subagent-tokens
Status: APPLIED 2026-12-15 (human)
Design: docs/DESIGN.md
Created: 2026-12-15

## Why
`dad run-summary` reads ONE transcript file (C4a), but Claude Code 2.1.335 writes every subagent's messages to separate files (`<session-id>/subagents/agent-<agentId>.jsonl`), so on a `/build` run - where dev, qa, grade and hygiene are subagents - the printed token total leaves out most of the spend (measured: 443 main entries against 1309 subagent entries, `docs/measurements/spend-log-20261215.md`). This change adds one sub-contract that pins which files are read, the dedupe, and what is printed, and keeps `dad spend-log` (C14) on the same file set.

## What changes

### ADDED C4e
````
#### C4e: Tokens from SUBAGENT transcripts - the files read, the dedupe, what is printed (extends C4a)
- **Status: PROPOSED 2026-12-15 (change `run-summary-subagent-tokens`).** Not yet implemented. It EXTENDS C4a and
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

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: C4e (added)
Stories citing them: none
Tasks citing them: none
DONE work to review: none
No story covers: C4e
<!-- change-impact:end -->
