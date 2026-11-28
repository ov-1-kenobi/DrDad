# Story S56 - `/change` writes a proposal and leaves the design LOCKED - the command file, the documents and the inventory : report card

**Current grade: A**  (as of 2026-11-28, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-11-28        | A     | initial implementation (T56.1-T56.4); no cap (grade cap: none) |

## Assessment (this iteration)
Evidence (close-unit, 2026-11-28): tests exit 0, 489 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S56: 0; grade cap: none

- Correctness: `global/commands/change.md` does what the story's Behavior asks. The name rule is at
  `global/commands/change.md:19-23` (kebab-case regex, two to four words, stated before writing). The
  existing-folder stop is at `global/commands/change.md:25-27`, the proposal-only write at
  `global/commands/change.md:13-15,31`, the C7 skeleton at `global/commands/change.md:38-54`, and the
  rules at `global/commands/change.md:58-80` (three ops, no RENAMED, complete text, next free id,
  Reason/Migration, four-backtick contract fence with its heading line, Goal/security/epics/architecture to
  `/design`). Impact relay is at `global/commands/change.md:84-86` and the owner-at-console apply with the
  R51 reason at `global/commands/change.md:90-93`.
- Acceptance: all seven ACs are covered by cases I read in `test-kit.ps1`:
  - AC1: "S56 AC1: change.md has its frontmatter..." (`test-kit.ps1:17082-17099`); `uninstall.ps1:51` lists `"change"`.
  - AC2: "S56 AC2: the anchors of change.md..." (`test-kit.ps1:17101-17115`), with anchors at `test-kit.ps1:17027-17047`, sentence-scoped, each seeded out alone.
  - AC3: "S56 AC3 [e2e]: the skeleton in change.md..." (`test-kit.ps1:17117-17144`) fills the skeleton, runs the real `dad change-impact` (exit 0, Base written) and compares the marker bytes with `change-lib.ps1`.
  - AC4: usage (`test-kit.ps1:17146-17158`) against `dad.cmd:116-117`; documents (`test-kit.ps1:17162-17194`) against `README.md:247-251`, `docs/GUIDE.md:303-309` and `CHEATSHEET.md:33,76-77,113`.
  - AC5: "S56 AC5: every template with its own mode list..." (`test-kit.ps1:17313-17342`) walks `templates\*` without a hard-coded list and refuses an empty walk (line 17321).
  - AC6: `test-kit.ps1:17198-17265` against `global/commands/design.md:23`, `global/commands/spec.md:22,35`, `global/commands/build.md:121-123` and `CLAUDE.md:32,38`.
  - AC7 a-d: `test-kit.ps1:17344-17402`.
  - Small gap: the AC4 documents case checks README+GUIDE CONCATENATED (`test-kit.ps1:17177`), but Behavior asks for README, GUIDE and CHEATSHEET EACH. Today each one does name all four (I verified README and GUIDE by reading them), but nothing pins it.
- Design: the skeleton matches C7 "Format" (`docs/DESIGN.md:1953-1984`). `## Follow-up` is correctly left to S57, and the command does not write `Base:` by hand (`global/commands/change.md:72`), as C7 requires. One scope leak: the frontmatter `argument-hint: <summary of the change | follow-up <name>>` (`global/commands/change.md:3`) advertises S57's `/change follow-up <name>` mode, and no section of the file implements it yet. Until S57 lands, `/change follow-up x` would be taken as a summary and could produce a proposal named `follow-up-x`.
- Quality: the prose is ASCII, short and imperative, and the command says it hands nothing to a subagent (`global/commands/change.md:95`). The test helpers are readable, and each seed asserts exactly one reported problem, so a seed cannot pass by accident.
- Hygiene: the inventory is in sync (`uninstall.ps1:51`). The CHANGELOG paragraph is under the in-progress release and carries measured numbers (`CHANGELOG.md:217-236`), as the 2026-11-25 retro rule requires. `upgrade-project.ps1` is unchanged, as the Dev notes intend (the kit-owned `## Modes` refresh, TASKS Open questions point 30). Stale text, not caused by S56: C7 still says "Not yet implemented" (`docs/DESIGN.md:1949`).
- Verification mode (machine-state ACs). I reviewed code only; I did not run the suite. close-unit's evidence line above shows the full suite at exit 0 with 489 run.
  - AC1 (install/uninstall into the profile): the case is sandboxed. `Invoke-SandboxInstall` targets a temp home, and `uninstall.ps1 -ClaudeDir <sandbox>\.claude` is used (`test-kit.ps1:17089-17098`), so the real `%USERPROFILE%\.claude` is not touched.
  - AC5 (new-project) and AC7 (upgrade-project): these run on fixtures inside `New-Sandbox` (`test-kit.ps1:17333-17341`, `17345-17401`), never on the kit repo (S26).
  - The owner's real profile only gets `change.md` after a manual `install.cmd` (noted in `CHANGELOG.md:220`). That is outside the suite.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] `global/commands/change.md:3`: drop `| follow-up <name>` from `argument-hint` until S57 adds the follow-up section, or add a one-line guard now ("`follow-up <name>` is not available yet; stop"). Either way, a user following the hint should not get a proposal named `follow-up-<x>`.
2. [dev] `test-kit.ps1:17177`: make the AC4 documents case assert README and GUIDE separately, as Behavior says "each" (`docs/STORIES.md:1748`). Both files pass today, so this only hardens the case. Keep the seeds.
3. [human] `docs/DESIGN.md:1949`: C7 still reads "Not yet implemented" although S53-S56 have implemented it. DESIGN is LOCKED, so this is the owner's call: fix it through a `/change` proposal (a good first real use of this story's command) or leave it until the release.
4. [mechanical] none found. ASCII, the inventory and the CHANGELOG all look in order.
