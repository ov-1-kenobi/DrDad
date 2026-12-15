# Archived tasks - story S77
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T77.1 - release 0.66.0 opens: the precondition check, `VERSION` 0.66.0, the README banner, and `## 0.66.0 - in progress` at the top of `CHANGELOG.md` with the S77 paragraph opened   (Story S77)
- **Goal:** 0.66.0 is open on top of a dated 0.65.0 (S77 Behavior "The release opens"; AC1).
- **Touches:** `VERSION`, `README.md` (the version banner only), `CHANGELOG.md` (new top entry).
- **Do:**
  1. PRECONDITION FIRST: read the top of `CHANGELOG.md`. If `## 0.65.0` still reads `in progress`, STOP and report a question - do not open 0.66.0 (S77 Context, Dev notes). (At sharding time, 2026-12-13, it read `## 0.65.0 - 2026-12-13`.)
  2. `VERSION` -> `0.66.0` (LF, no BOM, same shape as today).
  3. The README banner follows (the line the `version banner matches` case reads).
  4. Insert `## 0.66.0 - in progress` ABOVE `## 0.65.0 - 2026-12-13` with one opening paragraph for S77: 0.66.0 is the reach release of R65, Phase 0 is closed (sources S014-S067 captured and tiered by the owner on 2026-12-13). T77.6 completes the paragraph with measured numbers.
  5. No new case: AC1 is held by the existing VERSION / banner cases.
  6. Verification: `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1 -SkipBuild -Only "VERSION is semver|version banner matches|ASCII-only|line endings are consistent"` prints `0 failed`.
- **Acceptance:** `VERSION` reads `0.66.0`, the README banner matches, the top `CHANGELOG.md` heading is `## 0.66.0 - in progress` with the dated `## 0.65.0` entry directly below it, and the filtered run prints `0 failed`.
- **Depends on:** none (0.65.0 released - the precondition).
- **Context:** CLAUDE.md "The CHANGELOG is written as the release is built": the FIRST story of a release bumps `VERSION` and the README banner and opens `## <version> - in progress`. S77 AC1. ASCII only, LF.

### [x] T77.2 - `dad source-tier -List` prints the typeable hint `dad source-tier S012,S015,S020-S031 secondary` instead of the bracket notation   (Story S77)
- **Goal:** the hint the owner copies is a command that works (S77 Behavior "The `source-tier` hint is typeable"; AC5).
- **Touches:** `source-tier.ps1` (the hint line, about line 82), `test-kit.ps1` (new cases after the last `T76.9` case).
- **Do:**
  1. Replace the hint `dad source-tier <id[,id,S10-S20]> primary|secondary` with `dad source-tier S012,S015,S020-S031 secondary` - the example already in the script's header (line 4). Keep the `$n source(s). Tier them:` lead-in.
  2. Cases:
     a. `T77.2 S77 AC5 (hint): dad source-tier -List on a fixture ledger with an untiered row prints 'dad source-tier S012,S015,S020-S031 secondary' and no square bracket on the hint line`.
     b. `T77.2 S77 AC5 (example form): the id list form of the printed example (comma list plus a range) tiers those rows on a fixture ledger` - call the stamping writer function the script exposes for tests (T46.16 / S44, header comment near line 41) with the list form `S012,S015,S020-S031` on a sandbox ledger; every named row present gets the tier and `human <date>`.
  3. SEEDS, each shown FAILING and then restored: put the bracket hint back (a. fails); make the range parser drop the range part (b. fails).
  4. Verification: `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1 -SkipBuild -Only "T77\.2|source-tier|S44|T46\.16|all \.ps1 parse|ASCII-only|line endings are consistent"` prints `0 failed`.
- **Acceptance:** both `T77.2` cases PASS in that run, each failed against its seed, and the existing source-tier cases pass unchanged.
- **Depends on:** T77.1 (edits `test-kit.ps1` after it; one test-kit editor at a time).
- **Context:** S77: the owner typed the bracket notation literally on 2026-12-13 and got "no ledger row for '[S014-S029]'". `-List` refuses nothing at a non-console (only the tiering prompt does) - if it does refuse, drive the fixture through the function, not the console. Fixtures go in a sandbox at run time, never in `docs/`.

### [x] T77.3 - `docs/SOURCES.md` gains a `## Measured on` section naming the one measuring machine, and a case holds it   (Story S77)
- **Goal:** every later measured figure cites one named machine (S77 Behavior "The measuring machine is named once"; R65 (h); AC4).
- **Touches:** `docs/SOURCES.md` (new short section, placed before `## Open questions`, not inside the ledger table), `test-kit.ps1` (new case after the last `T77.2` case).
- **Do:**
  1. Add `## Measured on` with: one NVIDIA RTX 5080 16 GB, 62 GB system memory, Windows 11; one sentence saying every measured figure in 0.66.0 names this machine and later stories cite this section. Nothing else - no measured figures here.
  2. Case: `T77.3 S77 AC4 (measured on): docs/SOURCES.md has a '## Measured on' section naming RTX 5080, 16 GB, 62 GB system memory and Windows 11`.
  3. SEED, shown FAILING and then restored: remove `62 GB` from the section.
  4. Verification: `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1 -SkipBuild -Only "T77\.3|source-stats|ASCII-only|line endings are consistent"` prints `0 failed` (the source-stats cases confirm the new heading does not disturb the ledger parse).
- **Acceptance:** the `T77.3` case PASSES and failed against its seed; `dad source-stats` still exits 0 on the kit.
- **Depends on:** T77.2 (one test-kit editor at a time).
- **Context:** R65 (h); S77 AC4 text: "`docs/SOURCES.md` has a `## Measured on` section naming the RTX 5080 16 GB, 62 GB system memory and Windows 11." S78/S79 depend on this section. ASCII only, LF; docs/ is indexed - no secrets, no host names.

### [x] T77.4 - Phase 0 is pinned: a case holds that every ledger row S014-S067 carries a tier and a `human <date>` stamp and that `source-stats` exits 0 on the kit; the same check fails on a fixture ledger   (Story S77)
- **Goal:** Phase 0's end is recorded by the suite, not trusted (S77 Behavior "Phase 0 is pinned"; R65 (a); AC2).
- **Touches:** `test-kit.ps1` (a small check helper plus new cases after the last `T77.3` case). No kit script changes.
- **Do:**
  1. A helper that takes ledger lines and returns the ids in S014-S067 whose tier is not `primary` / `secondary` or whose `tiered` cell is not `human YYYY-MM-DD`. Ledger row cells: id, tier, fetched, title, url, published, tiered (`source-tier.ps1` header comment, about line 39). The range has GAPS: 50 rows exist today, not 54 - check every row present in the range, and also assert the count of rows found is not zero.
  2. Cases:
     a. `T77.4 S77 AC2 (kit ledger): every ledger row S014-S067 in docs/SOURCES.md has a tier and a 'human <date>' stamp, and dad source-stats exits 0 on the kit`.
     b. `T77.4 S77 AC2 (fixture): the same check reports a fixture ledger with one row untiered, and one with a row missing the stamp`.
  3. SEEDS, each shown FAILING and then restored: break the helper's stamp regex so it accepts an empty cell (b. fails); on the kit, blank one row's `tiered` cell temporarily (a. fails) - restore `docs/SOURCES.md` from git afterwards, never by hand.
  4. Verification: `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1 -SkipBuild -Only "T77\.4|source-stats|ASCII-only"` prints `0 failed`.
- **Acceptance:** both `T77.4` cases PASS and each failed against its seed.
- **Depends on:** T77.3 (one test-kit editor at a time; the `## Measured on` section is in place when the kit ledger is read).
- **Context:** S77 Context: sources S014-S067 (50) captured under `docs/sources/`, the owner tiered every one on 2026-12-13 with `dad source-tier`, `dad source-stats` exits 0. This story records Phase 0; it never re-tiers or re-captures (Out of scope). An agent never writes a tier or a `human` stamp into the real ledger.

### [x] T77.5 - [e2e] `doc-stats -Findings` prints one `[reach]` WARN per story naming R66-R69 that cites no `[Snnn]` and no contract id, only when the design has R65; fixture cases and a run on the kit   (Story S77)
- **Goal:** a reach story cannot state a vendor claim without a source (S77 Behavior "A reach story must cite"; R65 (f); AC3).
- **Touches:** `doc-stats.ps1` (a new `[reach]` block in the findings, beside the `[site]` / `[ux-evidence]` blocks near lines 840-890), `test-kit.ps1` (new cases after the last `T77.4` case).
- **Do:**
  1. Only when the project's design (the DESIGN.md / TEDD.md doc-stats already reads) contains `R65`: split `docs/STORIES.md` into story blocks (heading `### Story S<n>:` to the next one); for a block whose text names `R66`, `R67`, `R68` or `R69` (word-bounded) and contains no source id `\[S\d{3}\]` and no contract id `\bC\d+\b` (DESIGN's contracts are headed `### C<n>:`, e.g. `### C11:`), add one line: `[reach] S<n> names <Rxx> but cites no source ([Snnn]) and no contract (C<n>) - cite the source or contract behind each claim (R65 (f)) (WARN).` Exactly one line per story.
  2. Cases (fixtures = small STORIES / DESIGN files in a sandbox at run time):
     a. `T77.5 S77 AC3 (warns): one [reach] WARN for a fixture story naming R67 with no [Snnn] and no contract id`.
     b. `T77.5 S77 AC3 (cites): nothing for a story naming R67 that cites [S020], nothing for one that cites C3`.
     c. `T77.5 S77 AC3 (not reach): nothing for a story naming no R66-R69`.
     d. `T77.5 S77 AC3 (no R65): nothing when the fixture design has no R65`.
  3. SEEDS, each shown FAILING and then restored: drop the R65 guard (d. fails); drop the `[Snnn]` test (b. fails).
  4. E2E: run `dad doc-stats -Findings` on the kit itself and paste the `[reach]` lines (or "none") into the report. A `[reach]` line on S78-S82 is REPORTED, not fixed here - those stories are out of this task's scope.
  5. Verification: `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1 -SkipBuild -Only "T77\.5|doc-stats|all \.ps1 parse|if-EXPRESSION|variable is READ|ASCII-only"` prints `0 failed`.
- **Acceptance:** the four `T77.5` cases PASS, each seeded one failed against its seed, existing doc-stats cases pass unchanged, and the report shows the real `dad doc-stats -Findings` output on the kit.
- **Depends on:** T77.4 (one test-kit editor at a time).
- **Context:** S77 AC3 verbatim: "`doc-stats -Findings` prints exactly one `[reach]` WARN for a fixture story naming R67 with no `[Snnn]` and no contract id; nothing for a story naming R67 that cites `[S020]` or a contract id; nothing for a story naming no R66-R69; nothing when the fixture design has no R65." Dev notes: the contract id is the design's form `C<n>` - read DESIGN `## Contracts` (C1-C11 today) before writing the regex. WARN only; never a FAIL. PowerShell 5.1; ASCII only.

### [x] T77.6 - README, GUIDE and CHEATSHEET say in one paragraph what 0.66.0 is for (R65 (g)), and the S77 CHANGELOG paragraph is completed with its measured numbers   (Story S77)
- **Goal:** the owner reads what 0.66.0 is for, and promises nothing (S77 Behavior "The documents"; AC6), and the release entry records S77.
- **Touches:** `README.md`, `docs/GUIDE.md`, `CHEATSHEET.md`, `CHANGELOG.md` (the S77 paragraph in `## 0.66.0 - in progress`), `test-kit.ps1` (new case after the last `T77.5` case). `VERSION` is NOT touched (T77.1 opened 0.66.0).
- **Do:**
  1. In each of the three documents one short paragraph, in R65's own words: 0.66.0 is measured first and wired second, Basalt only by name, no default moves, a phase may end in a recorded "no". Do NOT say OpenCode works, or more about Basalt than the record of 2026-12-14 measured (or will work).
  2. Mention `dad source-tier`'s typeable hint, the `## Measured on` section and the `[reach]` WARN only where the documents already list those commands / findings.
  3. Complete the S77 CHANGELOG paragraph with measured numbers: cases added, the `[reach]` lines on the kit (from T77.5), the Story test's count and time - before the story-level close.
  4. Case: `T77.6 S77 AC6 (documents): README.md, docs/GUIDE.md and CHEATSHEET.md each hold the 0.66.0 paragraph - measured first and wired second, Basalt only by name, no default moves, a phase may end in no - and none states that OpenCode works, or more about Basalt than the record of 2026-12-14 measured`.
  5. SEED, shown FAILING and then restored: remove "opt-in" from the CHEATSHEET paragraph.
  6. Verification: `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1 -SkipBuild -Only "T77\.|prose never|ASCII-only|line endings are consistent|VERSION is semver|version banner matches"` prints `0 failed`; the story-level close then runs the Story test (`S77\b|T77\.` plus the Fast test pattern).
- **Acceptance:** the `T77.6` case PASSES and failed against its seed, and every `T77.` case passes.
- **Depends on:** T77.5 (documents what T77.1-T77.5 shipped; edits `test-kit.ps1`).
- **Context:** S77 AC6: "README, GUIDE and CHEATSHEET each hold the 0.66.0 paragraph - measured first and wired second, Basalt only by name, no default moves, a phase may end in 'no' - and none of them states that OpenCode works, or more about Basalt than the record of 2026-12-14 measured." R65 (g): a phase may end in a recorded "no". CLAUDE.md: the CHANGELOG entry is written as the release is built, never assembled in a scratch file. ASCII only (straight quotes).

