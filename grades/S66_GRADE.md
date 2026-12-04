# Story S66 - `dad dashboard`: every close regenerates a self-contained, computed `_site/dash.html` : report card

**Current grade: A**  (as of 2026-12-03, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-03        | A     | initial implementation (T66.1-T66.4); no cap (evidence: grade cap none) |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-03): tests exit 0, 41 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S66: 0; grade cap: none

Story: docs/STORIES.md:2018-2043 (R59). Files read: dashboard.ps1:1-291, dashboard.cmd:1-5, close-unit.ps1:981-1039, close-unit.ps1:1278-1287, close-unit.ps1:1388-1410, doc-stats.ps1:292-320, dad.cmd:100, CHANGELOG.md:29-31, test-kit.ps1:21917-22246.

- Correctness: dashboard.ps1 does what the Goal says. Facts come from `doc-stats -Json` and `-Findings` (dashboard.ps1:58-77), not a second parser; grades from `**Current grade:**` (dashboard.ps1:80-92); recent closes from `git log --format=%h%x09%cs%x09%s` (dashboard.ps1:113); the STATUS.md narrative minus the Snapshot is shown verbatim and HTML-escaped under "Narrative (composed, not computed)" (dashboard.ps1:135-149, 271-278). Exit codes 0/1/2 as documented (dashboard.ps1:11-18, 287-290).
- Acceptance, per AC, with the code and the case that pins it:
  - AC1 self-contained: inline `<style>` only, no URL (dashboard.ps1:160-182). Case `S66 AC1 (self-contained)` (test-kit.ps1:21917-21931).
  - AC2 ASCII: `Esc` writes every char > 0x7E as `&#N;`, surrogate pairs included (dashboard.ps1:22-35); written as UTF-8 with no BOM (dashboard.ps1:285). Case `S66 AC2 (ASCII)` (test-kit.ps1:21933-21947) checks `caf&#233; au lait` and no byte > 0x7F.
  - AC3 reduced motion: dashboard.ps1:179-181 turns off animation and transition. Case `S66 AC3` (test-kit.ps1:21949-21963) also requires `@keyframes`, so the block cannot pass vacuously.
  - AC4 labels + palettes: `Get-Badge` pairs each class with its text (dashboard.ps1:39-45); dark palette at dashboard.ps1:162-164. Case `S66 AC4` (test-kit.ps1:21965-21985) checks real fixture rows S2/S3/S4/T2.1.
  - AC5 computed: element ids design-status/stories/tasks/next-unit (dashboard.ps1:193-203). Case `S66 AC5` (test-kit.ps1:21987-22016) compares them to `doc-stats -Json`, then checks the grade, the `[human]` task, a finding and the narrative literal.
  - AC6 deterministic: no clock, the newest close is shown without hash or date (dashboard.ps1:123-132), HEAD hash and close counts are normalized out of the findings (dashboard.ps1:72-74). Case `S66 AC6` (test-kit.ps1:22018-22039): byte-identical runs, `-ClosingId` makes no difference, no foreign time of day, no absolute path.
  - AC7 in the close commit: `Invoke-DashRender` runs before `git add -A` (close-unit.ps1:1283-1284). Case `S66 AC7 [e2e]` (test-kit.ps1:22050-).
  - AC8 never fatal: every failure path is a `$warns.Add` (close-unit.ps1:1031-1039). Cases `S66 AC8`, `AC8b` (refused-close rollback and hook-refused commit), `AC8c` (-NoCommit), `AC8d` (a pre-existing page restored byte-for-byte) at test-kit.ps1:22077-22159. Restore logic: close-unit.ps1:1011-1015.
  - AC9 tracked: case `S66 AC9` (test-kit.ps1:22170-22206) covers the new-project, upgrade-existing, upgrade-append and upgrade-fresh paths, plus `git check-ignore`.
  - AC10 inventory: dad.cmd:100 usage line; case `S66 AC10` (test-kit.ps1:22208-22224) also checks dispatch and that the kit repo tracks `_site/dash.html`; `S66 AC10b` (test-kit.ps1:22226-) checks the docs and the CHANGELOG.
- Design: matches R59 and the Behavior bullets, with two small departures. (a) doc-stats.ps1:292-320 adds `openStories` (and reads `humanGateTasks`) in `-Json`. The text output is unchanged, but the `-Json` output gains a field, so it is not byte-identical. That fits Data/interfaces ("expose its parsed facts without changing its output") but strains the Dev notes' "byte-identical". (b) uninstall.ps1 names no `dashboard` file, although Behavior asks that "the uninstall lists ... cover the new script". The comment at test-kit.ps1:22163-22165 explains that the uninstall lists hold only global commands and agents (root scripts go with the install folder), and uninstall.ps1 names no other root script either (no doc-stats or close-unit). I accept this as consistent with the kit, but the story text should say so.
- Quality: clear, commented, PS 5.1 idioms, no dead code. The one brittle spot is dashboard.ps1:72, which drops a finding by matching doc-stats' exact message text (`... is done but no commit mentions it - missed checkpoint`). If doc-stats rewords that message, the page goes non-deterministic across the close commit. AC7's re-run assertion would catch it, but only under a case name with no doc-stats in it. Each render also spawns doc-stats twice (dashboard.ps1:58 and :63), which adds time to every close.
- Hygiene: dashboard.cmd wrapper present; CHANGELOG paragraph under `## 0.64.1 - in progress` (CHANGELOG.md:29-31), matching the rescope at docs/STORIES.md:2020; `_site/dash.html` tracked. The evidence file says "T66.4: no commit found", yet commit c48b481 "T66.4: S66 docs and CHANGELOG paragraph" exists. The evidence was evidently written before the roll-up close's own commit, which is a close-unit timing gap, not an S66 defect.
- Verification mode: AC7/AC8/AC9 touch git repos and .gitignore, but only in sandbox fixtures (`New-Sandbox` / `New-DashboardFixture`, test-kit.ps1:21919ff). Code-review verified on 2026-12-03 (I have no shell); the close evidence reports the filtered run exited 0 with 41 cases. No AC touches real machine state outside the project.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] close-unit writes `grades/<story>_EVIDENCE.md` `## Task commits` before the roll-up task's own commit exists, so the last task always reads "no commit found" (grades/S66_EVIDENCE.md:34 against commit c48b481). Either list the closing task as "(this close)" or regenerate the section after the commit. Add a Test-Case that seeds the defect.
2. [dev] dashboard.ps1:72 hard-codes doc-stats' "missed checkpoint" message text. Have doc-stats expose that finding in a stable form (for example a code in `-Json`), or add a case named `doc-stats ... dashboard` that fails when the two strings drift apart.
3. [dev] Render from ONE doc-stats call instead of two (dashboard.ps1:58 and :63), for example by adding the findings lines to `-Json`. That halves the per-close spawn cost. It is optional; measure it before and after.
4. [human] docs/STORIES.md:2029 says the uninstall lists cover the new script, but uninstall.ps1 lists no root scripts by design (test-kit.ps1:22163-22165). Decide whether that clause should be reworded through `/stories`, or whether uninstall should list root scripts.
5. [human] doc-stats `-Json` gained `openStories` (doc-stats.ps1:292-299), while the Dev notes ask for "byte-identical" doc-stats output. Confirm that an additive JSON field is acceptable.
