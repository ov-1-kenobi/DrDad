# Story S68 - upgrade-project says what it discards : report card

**Current grade: A**  (as of 2026-12-04, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-04        | A     | initial implementation (T68.1 e5d8efb, T68.2 5c53250); no cap (evidence: grade cap none) |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-04): tests exit 0, 35 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S68: 0; grade cap: none

Sources read: grades/S68_EVIDENCE.md:5-19, docs/STORIES.md:2066-2084 (S68), docs/TASKS.md:1276-1307 (T68.1, T68.2),
upgrade-project.ps1:372-562, test-kit.ps1:14457-14630 (eight T68.1 cases + helpers), test-kit.ps1:4403-4424 (T68.2 case),
docs/GUIDE.md:79 and docs/GUIDE.md:435-442, CHANGELOG.md:5-9. I did not run the suite (no shell); the pass is close-unit's.

- Correctness: the step-3 loop (upgrade-project.ps1:388-421) builds an Ordinal HashSet of the template body with the
  same `__DESIGN_DOC__` substitution the write applies (upgrade-project.ps1:394-398 vs :509), collects every non-blank
  trimmed project line not in it (:399-403), WARNs per section naming the project's header as written, max 5 lines cut at
  100 chars plus "and N more" (:404-415), and only THEN calls the unchanged `Add-Section $out $t[0] $t[1]` (:416). R15's
  replacement is untouched. The copy is written at :488-507, before the CLAUDE.md write at :509-510, UTF-8 no BOM, in the
  file's own EOL, inside try/catch whose catch is a WARN (never fatal). End-of-run NOTE at :552-562 says kit sections are
  rewritten on every upgrade, names `## Project rules`, the copy path and the 1-hour `_tmp` sweep.
- Acceptance: all six ACs have a case.
  AC1 -> "T68.1 S68 AC1 (WARN names the section and the line)" test-kit.ps1:14487-14498, plus "AC1 (compare edges)"
  :14593-14612 (trim-equal not reported; case-only difference reported - the "re-wording counts" rule).
  AC2 -> "T68.1 S68 AC2 (the copy)" :14500-14514 (exactly one file, header then line verbatim, path in output).
  AC3 -> "T68.1 S68 AC3 (nothing to discard)" :14516-14536 (second run quiet + no second file; CRLF template section
  with trailing blanks quiet). AC4 -> :14538-14549 (Stack bytes kept, never quoted, no copy). AC5 -> :14551-14569 and
  "AC5 (copy line endings)" :14614-14630. Never-fatal / copy-first -> :14571-14591 (`_tmp` as a file; read-only
  CLAUDE.md). AC6 -> "T68.2 S68 AC6 (documents)" test-kit.ps1:4403 (docs + CHANGELOG first entry, with seeds), satisfied
  by docs/GUIDE.md:79, docs/GUIDE.md:439-442 and CHANGELOG.md:5-9.
- Design: matches R15 as amended (change upgrade-discard-notice) as quoted in docs/TASKS.md:1296; no merge/preserve
  flag (out of scope, correctly absent). Small drift from Story Behavior bullet 2: the "kit sections are rewritten /
  project rules belong under your own heading" sentence is in the end-of-run NOTE (:554-555), not in each per-section
  WARN (:406). The task spec (docs/TASKS.md:1283) chose that placement, so it is accepted, not a defect.
- Quality: idiomatic PS 5.1, no ternary/`??`; comments cite S68/R15. One wart: `$dl` is the foreach variable at
  upgrade-project.ps1:408 and then reassigned as a List at :494 - works, but reads as a reuse bug.
- Hygiene: ASCII text; VERSION/banner bump to 0.64.1 opened with the CHANGELOG entry (CHANGELOG.md:5); measured numbers
  present (9 of 679 cases, 13 s). Note: the evidence file says "T68.2: no commit found" (grades/S68_EVIDENCE.md:19) though
  `5c53250 T68.2: S68 docs and CHANGELOG paragraph` is in git log - the evidence appears to have been generated before
  that commit landed; a close-unit ordering quirk, not an S68 defect.
- Verification mode: AC1-AC5 touch files on disk (CLAUDE.md, `_tmp`). Every case runs against a `New-Sandbox` fixture
  under %TEMP% (test-kit.ps1:14488, :14501, ...), `$kit` only locates the script; the real repo is never `-ProjectDir`.
  AC1-AC6: verified by close-unit's run (tests exit 0, 35 ran) - sandboxed by construction; this grade is code-review-only
  on top of that. The seeded-failure evidence required by docs/TASKS.md:1291 and :1304 lives in dev/qa reports I cannot
  see; CHANGELOG.md:9 asserts it for T68.2 only.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [mechanical] Rename the List at upgrade-project.ps1:494-501 (e.g. `$copyLines`) so it no longer reuses the
   `foreach ($dl in $dropped)` variable from :408.
2. [human] AC5 says the copy is ASCII, but :498 copies project lines verbatim, so a project line holding non-ASCII
   (a smart quote, an em-dash - common in gdn-style notes) yields a non-ASCII copy; the test fixture is ASCII-only
   (test-kit.ps1:14459). Decide: verbatim wins (amend AC5 wording) or transliterate/flag. Verbatim seems the right call.
3. [dev] Membership compare is a set, not a multiset (upgrade-project.ps1:394-403): a project that duplicates a kit line
   inside the same section loses the duplicate silently. Low risk; worth one case or a one-line comment documenting it.
4. [dev] (kit, out of S68 scope) close-unit wrote "T68.2: no commit found" into grades/S68_EVIDENCE.md:19 while the T68.2
   commit exists; check whether the evidence `## Task commits` section is generated before the final task commit.
5. [human] Confirm the T68.1 seeded failures (docs/TASKS.md:1291 - six seeds) were shown in a dev/qa report; the card
   cannot see them and the CHANGELOG only attests T68.2's.
