# Story S73 - Versioning strategy and E0 / E1 (R63) : report card

**Current grade: A-**  (as of 2026-12-07, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-07        | A-    | initial implementation (T73.1 - T73.9); no cap; minus for a forward-only WARN gap and a stale agent description |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-07): tests exit 0, 46 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S73: 0; grade cap: none

- Correctness: does what R63 (`docs/DESIGN.md:928`) and the story (`docs/STORIES.md:2086`) ask, across scaffold, templates, doc-stats, architect-agent, /design and /stories.
- Acceptance: all seven ACs implemented and pinned by tests. Gaps are small and listed under Suggestions.
- Design: reuses the existing epic-block regex as the dev notes asked (`doc-stats.ps1:543` and the same pattern at `doc-stats.ps1:580`). No scope creep: close-unit and /build gates are untouched. The WARNs never block.
- Quality: the comments explain the edge rules (placeholder skip, comment blanking, number compare for "E1 or later", `doc-stats.ps1:561-565`, `doc-stats.ps1:589-592`). Tests cover CRLF, placeholders, HTML comments, E0a/E10 and E1-equivalent edges, and run in sandboxes.
- Hygiene: commits are scoped per task (the evidence file lists them under `## Task commits`, 822e162 .. 0539a7f, plus ba2634b for T73.9). Docs and CHANGELOG are updated in the T73.9 commit. No new files to add to inventories.
- Verification mode: AC1 touches the filesystem but only through `new-project.ps1` into a `New-Sandbox` temp dir (`test-kit.ps1:9628-9631`), so it is live-sandboxed. No other AC touches machine state.

Per AC:
- AC1: `new-project.ps1:67-74` writes `VERSION` = `0.1.0` and `CHANGELOG.md` with `## Unreleased`, without a BOM, and never overwrites an existing one. No epic is created. Test `T73.1 S73 AC1 (scaffold)` at `test-kit.ps1:9627-9649` checks the values, the missing BOM, and that the only epic is the placeholder with no E0. Keep and partial-presence cases are at `test-kit.ps1:9651` and `test-kit.ps1:9665`. Note that the stubs are CRLF, which matches the neighbouring `.dad-kit-version` write at `new-project.ps1:60`.
- AC2: the template has `## Versioning` with its four labelled lines (`templates/_common/docs/DESIGN.md:55-61`, and the same in `templates/_common/docs/TEDD.md:41-47`). The Epics comment naming E0/E1 is at `templates/_common/docs/DESIGN.md:43-44`. doc-stats (`doc-stats.ps1:377-394`) WARNs on a missing section, and on a line that is missing, empty or `<...>`, naming the label. DRAFT stays silent. Tests: `test-kit.ps1:9684`, `test-kit.ps1:9720`, `test-kit.ps1:9766`, `test-kit.ps1:9785`.
- AC3: `doc-stats.ps1:583-588` handles E0, E1 and the E1-equivalent case. Comments are blanked first (`doc-stats.ps1:578`) and placeholder blocks are skipped (`doc-stats.ps1:581`). Tests: `test-kit.ps1:9834`, `test-kit.ps1:9864` (E1-equivalent: E3) and `test-kit.ps1:9923` (E0a/E10 edges).
- AC4: `doc-stats.ps1:593-608` covers the unknown tag and the E0-first rule. Test `T73.5 S73 AC4 (order)` at `test-kit.ps1:9939-9985` covers DONE E1 beside TODO E0, all E0 DONE, no E0, IN-PROGRESS, E10, E0a and CRLF. The unknown-epic case is at `test-kit.ps1:9987-10015`, and the e2e case at `test-kit.ps1:10017`.
- AC5: the whole block is gated on `$epicSec.Success` (`doc-stats.ps1:566`). Tests: `test-kit.ps1:9884` and `test-kit.ps1:10008-10010`.
- AC6: `global/commands/design.md:117-128` spawns architect-agent through the Task tool and gives the checklist, the reason for each omitted item and the per-epic confirmation. Step 4c (`global/commands/design.md:156-161`) drafts Versioning and leaves the choice to the owner. `global/commands/stories.md:80-88` refuses. `global/agents/architect-agent.md:88-120` adds the second job, and the "named with its reason" rule is at `global/agents/architect-agent.md:109`. Tests: `test-kit.ps1:10068`, `test-kit.ps1:10108`, `test-kit.ps1:10160`. The inventory cases pass per the evidence run.
- AC7: covered in `README.md:261-262`, `CHEATSHEET.md:62` and `docs/GUIDE.md:322`, and in the S73 paragraph at `CHANGELOG.md:11`. Test: `test-kit.ps1:10192`.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [human] Forward-only adoption will WARN at once. A project with DONE stories under its old E1..En gets a new TODO E0 under the forward-only rule (`docs/STORIES.md:2096`). The E0-first rule (`doc-stats.ps1:600-607`) then fires "E0 is not finished" until every new E0 story is DONE, and the test at `test-kit.ps1:9965-9966` pins this even with an E1-equivalent line. The rule is WARN-only, but it contradicts the spirit of "Nothing DONE is touched". Options: (a) accept it as an honest nag; (b) count only DONE later stories closed after the E0 epic was added (needs a date, which does not exist today); (c) exempt epics numbered below the E1-equivalent target. This needs your decision; a change would go through `/change` if R63 text is affected.
2. [dev] The `architect-agent` frontmatter description (`global/agents/architect-agent.md:3`) still describes only the Contracts job. The orchestrator routes agents partly by description, so add the epic layout and Versioning draft (R63) to it. It is one line, but it is a behaviour-facing text change, not a tidy. Re-run `install.cmd` afterwards.
3. [dev] The Versioning placeholder test only catches a value that is wholly `<...>` (`doc-stats.ps1:389`). A partly filled line such as `- Scheme: SemVer <major rule>` passes silently. Consider `-match '<[^>]+>'`, and add a case seeded to fail first. Also, "or it is being locked" (`docs/STORIES.md:2095`) is only covered once Status reads LOCKED. If /design's lock step does not run `doc-stats -Findings` before flipping, add that call or record that LOCKED-only is the accepted reading.
4. [mechanical] None found. Commits are scoped, files are ASCII per the passing static cases, and there are no new scripts needing `.cmd` wrappers or uninstall entries.
