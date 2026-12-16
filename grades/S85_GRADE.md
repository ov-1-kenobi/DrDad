# Story S85 - The spend journal (raw lines in _tmp/spend, committed summary, owner price file) : report card

**Current grade: B+**  (as of 2026-12-16, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-15        | B+    | initial implementation (T85.1-T85.9); no cap; held below A by the unevidenced -Full close of a C# story and a silent-drop edge in the roll-up |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-15): tests exit 0, 54 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S85: 0; grade cap: none

Re-resolved 2026-12-16 after the hygiene pass. Every file:line below was re-read against the current files. That pass removed the duplicate escaper and renamed Format-SpendDollar2 (spend-log.ps1 is now 149 lines). close-unit.ps1 also gained a re-run guard, `$script:taskAlreadyTicked` (close-unit.ps1:1135, :1158, :1311). The grade is unchanged, so there is no new history row.

Task commits read from grades/S85_EVIDENCE.md `## Task commits` (c9940a6, 95f9a2a, 9bbb6bb, 3608bbe, 6090f65, 7bc9bd8, 0f02149, eb021e4; T85.6 = cd00651). The evidence file has no `Spend (estimate` line yet. That line and the story line are written by the story-level close (close-unit.ps1:1210-1265), which has not run.

- Correctness: matches C14 (docs/DESIGN.md:3763-3865).
  - Raw cloud lines: spend-log.ps1:98-149. C4a per-message.id MAX at spend-log.ps1:115-117. attributionAgent / isSidechain -> agent at spend-log.ps1:119-121. C14 (b) key order at spend-log.ps1:137-140, through spend-lib.ps1's ConvertTo-SpendJsonString (dot-sourced at spend-log.ps1:58). Append-only, UTF-8 no BOM, LF at spend-log.ps1:146.
  - Local line: local-tools/Rag.cs:937-963. It writes only when `<project>\_tmp` exists (local-tools/Rag.cs:945), its catch is silent (local-tools/Rag.cs:962), and ok=false gives in/out null (local-tools/Rag.cs:925).
  - Roll-up: close-unit.ps1:1136-1269, run before `git add -A` (close-unit.ps1:1577-1578). It fails open through a whole-body try (close-unit.ps1:1267) and zeroes LASTEXITCODE (close-unit.ps1:1268). A failed commit is undone by Restore-SpendSummary (close-unit.ps1:1272-1282, called at close-unit.ps1:1683).
  - Arithmetic is pure, in spend-lib.ps1: Get-SpendRollup at spend-lib.ps1:59-99, and Get-SpendUsd at spend-lib.ps1:137-184, which never presents a partial sum. missing_prices is added only when non-empty (spend-lib.ps1:182).
  - Live check: grades/spend-summary.jsonl lines 1-4 show the shape working in this repo (all-null prices -> null usd plus missing_prices).
- Acceptance:
  - AC1 - test-kit.ps1:29570-29732: T85.2 not-available / shape / append-only, and T85.3 [e2e] totals equal run-summary on the MAIN file and a second run is idempotent.
  - AC2 - test-kit.ps1:14511-14602: T85.5 basalt usage, no usage / HTTP 500, no _tmp.
  - AC3 - test-kit.ps1:29782-29937 (T85.4: unit line, since-previous none-twice, partial, fail-open with five seeded breakages, failed commit) and test-kit.ps1:29943-30092 (T85.9: story line, evidence line, partial plus read-only evidence, failed story commit).
  - AC4 - test-kit.ps1:30094-30262: T85.7 worked example (cloud_est 1.144 / local 0.0222), null prices, zero-is-not-null; T85.8 shipped-null template, new-project, upgrade-project never overwrites.
  - AC5 - T85.3 counts-only (test-kit.ps1:29711), T85.4 counts-only plus dad-guard (test-kit.ps1:29905), and T85.5 local AC5 (test-kit.ps1:14576, which also checks the kit's own _tmp\spend is unchanged).
  - AC6 - T85.6 docs case (test-kit.ps1:30264).
  - Gaps: AC1 equality is proven on the main file only, because run-summary reads no subagent files until S86/C4e; the case name says so. The new re-run guard at close-unit.ps1:1158 has NO Test-Case: a grep of test-kit.ps1 for `already [x]` / `taskAlreadyTicked` finds nothing.
- Design: no scope creep (no report verb, and no gate reads the files). No divergence from C14 (b)/(c)4/(e)/(f) in the code I read. Stale text: docs/DESIGN.md:3765 still says "PROPOSED ... Not yet implemented (S85)".
- Quality: spend-lib.ps1 is pure and pinned by a purity case (test-kit.ps1:30179), and its comments cite C14 sections. There is now one JSON escaper (spend-lib.ps1:16-28, used by spend-log.ps1:137-138), and the dollar formatter is now Format-SpendDollarJson (spend-lib.ps1:215, used at spend-lib.ps1:204). Remaining weak spots:
  - Get-UtcSeconds falls back to "now" on a timestamp it cannot parse (spend-log.ps1:71). That is a guess C14 forbids in spirit, and it attributes the line to the current unit.
  - Cosmetic: a missing space at spend-log.ps1:139 (`+$e.V[0]`).
- Hygiene: spend-log.cmd and the dad.cmd usage were added (95f9a2a). templates/spend-prices.json and grades/spend-prices.json are byte-identical (T85.8 case, test-kit.ps1:30208). new-project and upgrade-project are wired. Fine.
- Verification mode (machine state):
  - AC2 - live-sandboxed by the test design: the T85.5 helper runs in a sandbox, and test-kit.ps1:14576 asserts the kit's own `_tmp\spend\spend-raw.jsonl` is unchanged.
  - AC3/AC5 close-unit cases - live-sandboxed on fixture repos with a kit copy.
  - Caveat: the T85.5 cases sit in the exe-backed MCP block (test-kit.ps1:14494-14602), which the `-SkipBuild` Story test does not run. The close evidence's "54 ran" is the Story test, so the evidence does not show AC2's server cases running at any close. From my side this is code-review-only.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [human] Run the S85 story-level close with `close-unit -Full`. S85 edits local-tools/Rag.cs (T85.5), and CLAUDE.md requires `-Full` for such a story. The evidence line shows 54 cases, the filtered Story test, which skips the T85.5 AC2/AC5 server cases at test-kit.ps1:14517-14602.
2. [dev] Silent loss in the roll-up. spend-log.ps1 stamps each line with the MESSAGE time (spend-log.ps1:137, Get-SpendRollup's input), and Get-SpendRollup keeps only lines strictly later than the previous summary line (spend-lib.ps1:68). If spend-log fails at one close (only a WARN, close-unit.ps1:1174), those messages are logged at the next close with timestamps earlier than the last summary line and are dropped for good, with no `partial` flag. A raw line in the same whole second as the previous summary is dropped the same way. Fix: dedupe by `msg` against what was already rolled up, or mark `partial` when a raw line older than `prev` was never counted. Add a seeded-failure Test-Case.
3. [dev] Add a Test-Case for the new re-run guard (close-unit.ps1:1135, :1158, :1311): re-closing an already-[x] task whose summary holds no line for it must append nothing and must print the note. Show it failing against a seeded defect first (CLAUDE.md, retro of 2026-11-28).
4. [dev] Counting each `msg` only once freezes the first counts seen (spend-log.ps1:135). If the in-flight assistant message is still streaming when close-unit runs, its lower output_tokens are logged and the later MAX is never recorded, which undercounts against run-summary. At minimum, document this in C14 through /change, or let a later run append a correction line.
5. [human] Open default in docs/TASKS.md:2570:
   - Ollama token counts are always null (local-tools/Rag.cs:906-915, verdict NOT-RUN).
   - `server` is "ollama" whenever DRDAD_LOCAL_SERVER is not `basalt`, even when LOCALTOOLS_DRAFT_URL points at Basalt (local-tools/Rag.cs:947-948).
   - spend-log.ps1:109 writes `*-cc` and local-manifest models as `kind:"cloud"`, so a Local-mode session's Ollama tokens land in the cloud map and in missing_prices. That breaks the backend split C14 (g) promises.
   Decide whether this needs a /change.
6. [human] docs/DESIGN.md:3765 still reads "Status: PROPOSED ... Not yet implemented (S85)". DESIGN is LOCKED, so the update goes through /change.
7. [mechanical] DONE (hygiene pass, re-checked 2026-12-16): the duplicate escaper is gone. spend-log.ps1:58 dot-sources spend-lib.ps1, and spend-log.ps1:137-138 call ConvertTo-SpendJsonString. Format-SpendDollar2 is now Format-SpendDollarJson (spend-lib.ps1:204, spend-lib.ps1:215). Left open: add the missing space at spend-log.ps1:139 (`+ $e.V[0]`).
8. [dev] spend-log.ps1:71 uses Get-Date when a transcript timestamp does not parse. Skip that entry (and count it in the output line at spend-log.ps1:148) rather than invent a time.
