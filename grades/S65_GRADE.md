# Story S65 - The documents, the owner's short check, the end report and the release of the 0.64.0 cut : report card

**Current grade: A-**  (as of 2026-12-02, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-02        | A-    | initial implementation (T65.1 cc51d81, T65.2 b107141, T65.3 af3dc55); no cap; minus for AC5 met only by the owner's waiver and AC7 met by a reading of its letter |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-02): tests exit 0, 574 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S65: 0; grade cap: none

(Source: grades/S65_EVIDENCE.md:5. I have no shell. I did not run the suite, and I did not read the commit diffs through git. I read the files as they are in the working tree.)

- Correctness: the documents name what the cut ships and nothing that ships later. The 0.64.0 entry is dated and carries its numbers. The story is docs/STORIES.md:1996 and its tasks are docs/TASKS.md:1631, docs/TASKS.md:1649 and docs/TASKS.md:1664.
- Acceptance, per criterion:
  - AC1 is covered.
    - CHEATSHEET.md:90-93 names `[feel]` and `FEEL GATE`. CHEATSHEET.md:97 names `-FeelReviewed`, `-FeelNote` and `grades/feel-exempt.txt`. CHEATSHEET.md:142 names `dad motion-check <url>` with its five exit codes in one row.
    - docs/GUIDE.md:346-407 is a new section, "Motion and feel". It covers `## Motion` (docs/GUIDE.md:352), architect-agent and "not feel" in one sentence (docs/GUIDE.md:360-363), and the `[feel]` finding of `doc-stats -Findings` (docs/GUIDE.md:364).
    - The same section covers motion-check, its contact sheet and summary.json (docs/GUIDE.md:370-383), the FEEL GATE line (docs/GUIDE.md:386), `Feel-reviewed:` (docs/GUIDE.md:394) and the exemption file with its required reason (docs/GUIDE.md:395-398).
    - README.md:61-64 and README.md:259-269 give the summary.
    - The case `S65 AC1` (test-kit.ps1:20414-20466, helper `Get-FeelDocMissing` at test-kit.ps1:20376-20412) holds all of this. Its seeds are strong: a name missing, a backslash path, `Feel-reviewed` without its colon, the case of FEEL GATE and of `[FEEL]`, line wrap, the three same-sentence pairs, and the `dad dashboard` check standing down after a VERSION bump.
  - AC2 is covered. The case `S65 AC2` (test-kit.ps1:20468-20487) checks the usage line, exit 1 and the banner. The count half is left to the existing count cases, named in the comment at test-kit.ps1:20469-20475. That is acceptable: they ran green in the roll-up run.
  - AC5 (owner) was NOT met as written, and the gap is recorded honestly.
    - docs/TASKS.md:1659 and CHANGELOG.md:38 both say the owner looked at `site/index.html` only. The owner did not run `dad motion-check` and did not open the contact sheet or summary.json.
    - The run on record is an agent's.
    - The owner decided the STOP the same day: release, and move the owner's own run to T67.3 (docs/TASKS.md:1791).
    - The FEEL GATE then worked as designed: T65.2 closed only on the owner's console sign-off.
  - AC7 is met by interpretation.
    - The full suite printed `573 passed, 1 failed, 2 skipped` (CHANGELOG.md:42). The one failure was `S65 AC8` failing on its own placeholder, as T65.3 step 4 expected. The close gate then ran green with 574.
    - One SKIP is `S60 AC8 (chrome)`, a browser case of S60. AC7's letter forbids that. The CHANGELOG argues it is outside what the line guards, because it skips where Chrome IS installed. The reasoning is sound but it is the orchestrator's reading, and it went to the owner.
    - The findings number before the release is reported as "not recorded" rather than estimated (CHANGELOG.md:40), which is correct under R24.
  - AC8 is covered on file. CHANGELOG.md:5 reads `## 0.64.0 - 2026-12-02` and the "In progress." line is gone. The entry has the incident record (CHANGELOG.md:7-18), a `###` paragraph for each of S59-S62, one for S63 (CHANGELOG.md:32) and one for S65 (CHANGELOG.md:35). README.md:3 shows the banner at 0.64.0.
    - The case `S65 AC8` (test-kit.ps1:20489-20588) checks this file, after its seeds have been checked first. The re-pointed `S59 AC10` (test-kit.ps1:18334-18347) now holds only what stays true.
    - The merge into main, the tag and the push wait for the owner's go. That is correct, and not yet done.
- Design: no file in `global/` and no script was touched, as docs/STORIES.md:2005 asks. "Not in this release" is written as "a later 0.64.x patch", with no version number (docs/GUIDE.md:404-407; CHEATSHEET.md:92-93). No contract is touched.
- Quality: the case helpers are small and return one string per fault. Sentence pairing reuses `Get-ChangeCommandSentences` and does not copy it. `S65 AC8` finds the entry wherever it stands, so it survives a 0.64.1 heading above it.
- Hygiene: the working tree holds one uncommitted change to CHANGELOG.md, the line at CHANGELOG.md:42 that gives the roll-up close's `574 test(s) ran`, plus grades/gates-log.jsonl. Both must land in a commit before the merge into main.
- Verification mode, by criterion:
  - AC5: done by the owner at the console. Seen through the record only (docs/TASKS.md:1659 and the `Feel-reviewed:` text quoted at CHANGELOG.md:38), not by me.
  - AC7: code-review and record only. I did not run the suite; the evidence line is close-unit's.
  - AC1, AC2, AC8: I read the checks and the files directly. No criterion touches machine state outside the repository. motion-check writes only under the gitignored `_tmp\motion-check\`.
  - Failing first (CLAUDE.md, retro of 2026-11-28): I could not confirm from the files that `S65 AC1` and `S65 AC8` were shown FAILING before they passed. CHANGELOG.md:42 shows `S65 AC8` failing in the roll-up run. For `S65 AC1` the only evidence would be the T65.1 report, which I do not have.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [mechanical] Commit the working-tree change to CHANGELOG.md (the roll-up result sentence at CHANGELOG.md:42) and grades/gates-log.jsonl before the merge into main. Otherwise the tagged 0.64.0 is missing the measured close count its own entry promises.
2. [human] Confirm two readings the release rests on.
   - AC7: the `S60 AC8 (chrome)` SKIP (CHANGELOG.md:42) counts as outside "no browser case of S59-S61 among the SKIPs".
   - AC5: it is acceptably moved to T67.3 (docs/TASKS.md:1791) rather than met.
   - If either answer is "no", reword docs/STORIES.md:2012 and docs/STORIES.md:2014 through `/stories`, so that the DONE story does not carry criteria its record says were waived.
3. [human] Give the go for the second half of AC8 (merge into main, tag, push). The tag name follows the earlier release tags; this story chose none.
4. [dev] The "findings after" figure in CHANGELOG.md:40 was measured before the closes of T65.2 and T65.3. The open `[integrity]` finding on T35.2 is carried into the release. Re-run `dad doc-stats -Findings` after this close and record it in S67's first patch entry, so that the before -> after pair exists for the next release.
