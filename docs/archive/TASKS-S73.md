# Archived tasks - story S73
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T73.1 - `/scaffold` writes a `VERSION` stub holding `0.1.0` and a `CHANGELOG.md` with `## Unreleased`, and creates no epic   (Story S73)
- **Goal:** a project the kit scaffolds has a version file and a changelog from its first commit (S73 Behavior "Scaffold", AC1); the scheme is NOT known yet, so `0.1.0` is the starting value (the owner's choice, 2026-12-07) `/design` replaces later.
- **Touches:** `new-project.ps1` (beside the design-doc copy and the `.dad-kit-version` write, near lines 52-61), `test-kit.ps1` (new cases directly after the `T46.11` scaffold case, near line 9597). If no release is in progress when this task closes: `VERSION`, the README banner and `CHANGELOG.md` of the kit (step 4).
- **Do:**
  1. In `new-project.ps1`, write `<project>\VERSION` holding `0.1.0` (one line) and `<project>\CHANGELOG.md` holding an `## Unreleased` heading (a `# Changelog` title line above it is fine). UTF-8 without BOM, ASCII. Do NOT confuse it with `.dad-kit-version` (the KIT's version that scaffolded the project) - that file is unchanged.
  2. A folder that already has a `VERSION` or `CHANGELOG.md`: follow the README / ci.yml precedent a few lines below (T46.11: never overwrite one the folder already has) - this is the default taken for Open questions "S73 existing VERSION / CHANGELOG"; the owner may reverse it.
  3. No epic: do not touch `## Epics` of the copied design (it keeps only the template's placeholder `### E1: <epic title>`).
  4. CLAUDE.md, the CHANGELOG rule: the FIRST story of a release bumps `VERSION`, the README banner and opens `## <version> - in progress` at the top of `CHANGELOG.md`. If, when this task closes, the top entry of `CHANGELOG.md` is a dated release (0.64.3 - 2026-12-06 when this map was written), open the next one here; its number is the owner's (Open questions "S73 release number"; S73 Dev notes say 0.65.0, owner to confirm). If an `in progress` entry is already open, add nothing.
  5. Cases, fixtures built the way the `T46.11` case builds its scaffolded sandbox:
     a. `T73.1 S73 AC1 (scaffold): new-project writes VERSION 0.1.0 and a CHANGELOG.md with ## Unreleased, and no epic` - VERSION trimmed equals `0.1.0`; CHANGELOG.md matches `(?m)^## Unreleased\s*$`; the design's `## Epics` section holds exactly one `### E` heading, the placeholder (title starts with `<`), and no `### E0`.
     b. `T73.1 S73 (scaffold keeps an existing VERSION and CHANGELOG.md)` - a target folder pre-seeded with `VERSION` = `2.3.4` and a CHANGELOG.md with a marker line: both byte-identical after the scaffold.
  6. SEEDS, each shown FAILING and then restored, in the dev or qa report (CLAUDE.md, retro of 2026-11-28): write `0.1.0` (a. fails); omit the `## Unreleased` heading (a. fails); drop the never-overwrite guard (b. fails).
  7. Verification: `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1 -SkipBuild -Only "T73\.1|T46\.11|new-project|all \.ps1 parse|if-EXPRESSION|variable is READ|ASCII|line endings|VERSION is semver|version banner matches"` prints `0 failed`.
- **Acceptance:** in that filtered run both `T73.1` cases PASS and each failed against its seed: a fresh sandbox scaffold has `VERSION` = `0.1.0`, a `CHANGELOG.md` with `## Unreleased`, and `## Epics` holding only the placeholder.
- **Depends on:** none. Edits `test-kit.ps1`, so it never runs in parallel with another open task that edits it.
- **Context:** R63 rule (1) and decision (c): "`/scaffold` creates just the version file and changelog stubs (rule 1) and no epic, since E0 depends on the stack, the security review and the release review, none of which exist at scaffold time"; decision (a): there is NO default scheme. The `0.1.0` value is S73's assumption (Open questions "S73 VERSION placeholder"). PowerShell 5.1; ASCII only; sandboxes under `%TEMP%` only.

### [x] T73.2 - the DESIGN and TEDD templates carry a `## Versioning` section with its four lines, and `## Epics` says E0 is Foundation and E1 is the MVP   (Story S73)
- **Goal:** every design the kit scaffolds has the place the versioning strategy is recorded (S73 Behavior "Design template", AC2 first half).
- **Touches:** `templates/_common/docs/DESIGN.md`, `templates/_common/docs/TEDD.md`, `test-kit.ps1` (new cases directly after the last `T73.1` case).
- **Do:**
  1. Add a `## Versioning` section to both templates, after `## Deferred` and before `## Contracts` (it is drafted at the end of `/design` step 4, before contracts step 5 - R63 (g)). Exactly four lines, each value a placeholder in angle brackets: `- Scheme: <...>` (semantic versioning or calendar versioning - the owner chooses), `- Version file: <...>` (the single file that holds the current version), `- A bump means: <...>` (what a major, a minor and a patch are), `- Bumped when: <...>` (when the version is bumped and the changelog entry opened). A short HTML comment may say the architect-agent drafts it in `/design` step 4c and it is required before lock.
  2. In `## Epics` of both templates add an HTML comment: E0 is Foundation (boilerplate and system concerns, built first), E1 is the MVP (the smallest set of features that does the project's one job end to end), E2 onward come after E1. Keep the existing placeholder `### E1: <epic title>` as it is, and put no `### E0:` heading inside the comment at the start of a line (doc-stats parses `^###\s*E\d+`).
  3. Cases:
     a. `T73.2 S73 AC2 (template): DESIGN.md and TEDD.md hold ## Versioning with Scheme, Version file, A bump means, Bumped when, and the Epics comment names E0 Foundation and E1 MVP` - read both template files.
     b. `T73.2 S73 (scaffolded design has ## Versioning)` - a sandbox scaffolded with the generic kind (DESIGN.md) and one with the experience kind (TEDD.md; build it the way the `T46.14` case near line 14392 does) both carry the section with the four labelled lines.
  4. SEEDS, each shown FAILING and then restored: delete the `- Bumped when:` line from TEDD.md only (a. and b. fail); drop the Epics comment from DESIGN.md (a. fails).
  5. Verification: `... -SkipBuild -Only "T73\.[12]|T46\.14|0\.61\.0 #8|new-project|placeholder preserved in ALL|ASCII|line endings"` prints `0 failed` (the existing Serves cases must still pass with the new comment).
- **Acceptance:** in that filtered run both `T73.2` cases PASS and each failed against its seed; a scaffolded DESIGN.md and TEDD.md each show `## Versioning` with the four labelled, unfilled lines.
- **Depends on:** T73.1 (both edit `test-kit.ps1`).
- **Context:** R63 decision (e): "every project, with or without stories, records its versioning strategy in one `## Versioning` section of DESIGN, required before lock: four lines - scheme, version file, what a bump means, when it bumps." T73.3's doc-stats check reads these exact four labels and treats a value still in angle brackets as unfilled, so do not rename them. ASCII only.

### [x] T73.3 - `doc-stats -Findings` WARNs on a LOCKED design with no `## Versioning` section or an unfilled Versioning line, naming the line   (Story S73)
- **Goal:** a design cannot sit LOCKED without its versioning strategy unnoticed (S73 Behavior "doc-stats WARNs", last item; AC2 second half).
- **Touches:** `doc-stats.ps1` (a new block next to the `[design]` checks that read `$designStatus`, e.g. after the empty-Contracts finding near line 367-375), `test-kit.ps1` (new cases after the last `T73.2` case).
- **Do:**
  1. When `$designStatus -eq 'LOCKED'`: no `(?m)^##\s*Versioning\b` section -> one `[design]` finding naming the missing section and `/design` step 4c; else for each of the four labels `Scheme`, `Version file`, `A bump means`, `Bumped when` - missing, empty, or a value still in angle brackets (`<...>`) -> one `[design]` finding naming that line. DRAFT prints nothing (Open questions "S73 being locked").
  2. A WARN only: it never blocks `/build`; `close-unit` is not changed. It applies to a DESIGN.md and a TEDD.md alike (`$designRaw` / `$designName` already resolve either).
  3. Cases (sandbox with `docs/DESIGN.md` text, invoked the way the `0.61.0 #8` case near line 14356 invokes doc-stats):
     a. `T73.3 S73 AC2 (doc-stats): a LOCKED design with no ## Versioning WARNs; one with an unfilled Bumped when WARNs naming it` - two fixtures.
     b. `T73.3 S73 (doc-stats quiet): a LOCKED design with all four lines filled, and a DRAFT design with none, print no Versioning finding`.
  4. SEEDS, each shown FAILING and then restored: skip the angle-bracket test (the unfilled fixture of a. fails); run the check on DRAFT too (b. fails); drop one label from the list (a. fails for that label).
  5. Verification: `... -SkipBuild -Only "T73\.[1-3]|doc-stats|0\.61\.0 #8|all \.ps1 parse|if-EXPRESSION|variable is READ|ASCII|line endings"` prints `0 failed`. If a case that runs doc-stats on THIS repo now sees a new `[design]` line (the kit's own LOCKED DESIGN has no `## Versioning`), do not exempt the kit silently - report it (Open questions "S73 the kit's own DESIGN").
- **Acceptance:** in that filtered run both `T73.3` cases PASS and each failed against its seed: a LOCKED fixture with `- Bumped when: <when>` prints a `[design]` line naming `Bumped when`, and a filled one prints none.
- **Depends on:** T73.2 (the four labels; both edit `test-kit.ps1`).
- **Context:** S73: "a design with no `## Versioning` section or with an unfilled line (a value still in angle brackets), when its Status is LOCKED or it is being locked". Findings go to `$f.Add(...)` like the neighbouring checks. Tag split `[design]` here, `[epics]` in T73.4/T73.5 (S73 says "a `[epics]` or `[design]` line each"; the split is the default taken - Open questions "S73 finding tags"). PowerShell 5.1; ASCII only.

### [x] T73.4 - `doc-stats -Findings` WARNs when `## Epics` lacks `E0` or `E1` on a project with stories, accepts `- E1-equivalent: E<n>`, and stays quiet without `## Epics`   (Story S73)
- **Goal:** a project with stories is told when its foundation or MVP epic is missing (S73 Behavior "doc-stats WARNs" first item and "Existing projects, forward only"; AC3, AC5).
- **Touches:** `doc-stats.ps1` (beside the Serves block near lines 501-539), `test-kit.ps1` (new cases after the last `T73.3` case).
- **Do:**
  1. Reuse the existing `$epicSec` match and the epic-block regex `(?ms)^###\s*(E\d+[A-Za-z0-9-]*)\s*:\s*([^\r\n]*)\r?\n(.*?)(?=^###\s|\z)` (S73 Dev notes: no second parser). Skip a block whose title starts with `<` (the scaffold placeholder, as line 524 does). This check does NOT depend on the Serves `$adopted` flag.
  2. Run only when `## Epics` exists AND `docs/STORIES.md` holds at least one story whose title does not start with `<` (the scaffold's placeholder story; default taken - Open questions "S73 placeholder epic and story").
  3. `E0` present = a non-placeholder `### E0:` block. `E1` present = a non-placeholder `### E1:` block OR a line `(?m)^\s*-\s*E1-equivalent:\s*E\d+` in the Epics section. Each missing one -> one `[epics]` finding naming it (`E0` or `E1`) and `/design` step 4.
  4. Cases (sandbox `docs/DESIGN.md` + `docs/STORIES.md` text):
     a. `T73.4 S73 AC3 (doc-stats): Epics with E1 but no E0 WARNs naming E0; with E0 but no E1 WARNs naming E1; with both, none`.
     b. `T73.4 S73 AC3 (E1-equivalent): E0 and E3 with '- E1-equivalent: E3' and no E1 prints no E1 finding`.
     c. `T73.4 S73 AC5 (no Epics section): a design with no ## Epics and stories tagged (Epic E1) prints no [epics] line` - this kit's own shape.
     d. `T73.4 S73 (placeholder only): a fresh-scaffold shape (placeholder E1, placeholder story) prints no [epics] line`.
  5. SEEDS, each shown FAILING and then restored: drop the E0 test (a. fails); ignore the E1-equivalent line (b. fails); drop the `## Epics` guard so a missing section counts as missing E0/E1 (c. fails).
  6. Verification: `... -SkipBuild -Only "T73\.[1-4]|doc-stats|0\.61\.0 #8|T46\.14|all \.ps1 parse|if-EXPRESSION|variable is READ|ASCII|line endings"` prints `0 failed`.
- **Acceptance:** in that filtered run the four `T73.4` cases PASS and each seeded one failed: `### E1:` without `### E0:` beside a real story prints one `[epics]` line naming `E0`; adding `### E0:` silences it; `- E1-equivalent: E3` satisfies E1; no `## Epics` prints nothing.
- **Depends on:** T73.3 (both edit `doc-stats.ps1` and `test-kit.ps1`).
- **Context:** R63 (f): an existing project is never renumbered; "a one-line note in DESIGN names which existing epic is the E1-equivalent; `doc-stats` accepts that note as satisfying the rule". S73: "the checks run only when `## Epics` exists". Whether the named epic must exist is not stated - add no check for it (Open questions "S73 E1-equivalent target"). WARN only. PowerShell 5.1; ASCII only.

### [x] T73.5 - [e2e] `dad doc-stats -Findings` on a scaffolded project WARNs on a DONE E1-or-later story while an E0 story is open and on a story tagged to an epic not in `## Epics`, and is quiet on a project that follows the rule   (Story S73)
- **Goal:** the last two doc-stats rules, and the story made reachable: the real entry points `/scaffold` (`new-project.ps1`) and `dad doc-stats -Findings` run end to end over a project laid out E0 / E1 with a `## Versioning` section (S73 AC4, with AC1-AC3 through the real path).
- **Touches:** `doc-stats.ps1` (after the T73.4 block), `test-kit.ps1` (new cases after the last `T73.4` case).
- **Do:**
  1. Read the story headings of `docs/STORIES.md` (`### Story S<n>: ...`), the tag `\(Epic\s+(E\d+[A-Za-z0-9-]*)\)` and the marker `<!--\s*Status:\s*(\w[\w-]*)`; skip placeholder stories (title starts with `<`). Only when `## Epics` exists.
  2. A story tagged to an epic id that is not a `### E<id>:` block of `## Epics` -> one `[epics]` finding naming the story and the epic.
  3. Any story tagged E1 or later (number >= 1) that is DONE while a story tagged `E0` is not DONE -> one `[epics]` finding saying E0 is built first and naming the open E0 story id(s). No E0 stories at all -> nothing from this rule.
  4. Cases:
     a. `T73.5 S73 AC4 (order): a DONE (Epic E1) story beside a TODO (Epic E0) story WARNs that E0 is not finished; every E0 story DONE, or no E0 stories, prints none`.
     b. `T73.5 S73 AC4 (unknown epic): a story tagged (Epic E7) with no E7 in ## Epics WARNs naming S-id and E7`.
     c. `T73.5 S73 [e2e]: a sandbox scaffolded by new-project.ps1, its design set LOCKED with ## Versioning filled, E0: Foundation and E1: MVP (Serves quoting the Goal) and stories under both, run through the dad dispatcher (dad.cmd doc-stats -ProjectDir <p> -Findings, as the S66 AC10 case near line 24786 runs a verb) prints no [epics] and no Versioning line; then E0 story set TODO -> the order WARN; then the E0 block removed -> the E0 WARN; then a Versioning line emptied -> its WARN`.
  5. SEEDS, each shown FAILING and then restored: drop the order rule (a. and c. fail); compare the tag against the placeholder too / skip the unknown-epic rule (b. fails); treat `E10` as `E1` by a string prefix match where a number compare is meant (add a fixture line in a. so it fails).
  6. Verification: `... -SkipBuild -Only "T73\.[1-5]|doc-stats|new-project|0\.61\.0 #8|all \.ps1 parse|if-EXPRESSION|variable is READ|ASCII|line endings"` prints `0 failed`.
- **Acceptance:** in that filtered run the three `T73.5` cases PASS and each failed against its seed; the `[e2e]` case shows a scaffolded, rule-following project quiet under `dad doc-stats -Findings` and each broken rule producing its own line.
- **Depends on:** T73.4 (both edit `doc-stats.ps1` and `test-kit.ps1`).
- **Context:** S73: "a story tagged to an epic that is not in `## Epics`; a story tagged `E1` or later that is DONE while a story tagged `E0` is not (E0 is built first)". Not in scope (S73): a mechanical check that a story under E0 is foundation work and one under E1 onward is feature work - do not build one (Open questions "S73 against R63 (d)"). None of these blocks `/build`; `close-unit` unchanged. PowerShell 5.1; ASCII only.

### [x] T73.6 - `architect-agent.md` gains a second job: the epic layout with E0 from a checklist (an omitted item named with its reason), E1 as the MVP, the forward-only rule, and the `## Versioning` draft   (Story S73)
- **Goal:** the agent `/design` step 4 spawns knows how to lay out E0 / E1 and draft the versioning lines (S73 Behavior "/design step 4", "Versioning is drafted by the architect", "Existing projects"; AC6 architect part).
- **Touches:** `global/agents/architect-agent.md`, `test-kit.ps1` (new cases after the last `T73.5` case).
- **Do:**
  1. Add a section for the second job; leave the Contracts job text unchanged. It says: propose the epics and their order; the owner confirms each epic (the Goal check 4a and the pricing ask 4b of `/design` still apply); write only the confirmed epics. `### E0: Foundation` with a `Serves:` clause like any epic, always built first; `### E1: MVP` - the smallest set of features that does the project's one job end to end; E2 onward after E1. No feature story under E0, no foundation story under E1 onward.
  2. E0 is proposed per project from the design, not from a fixed list, using the checklist: repository and ignore rules; build and test commands; secrets by name and `.env.example`; configuration; logging and error baseline; the version file and changelog; and where the project has them CI, deployment, a UI shell, a data store. Every checklist item left out is named with its reason; the owner approves each E0 story-to-be.
  3. Versioning draft (end of step 4, once E1 and later epics exist): the four `## Versioning` lines from the epics (E1 is the first release the scheme must name; later epics are the release train); propose semantic versioning or calendar versioning from the project kind; the owner chooses - the agent never fixes a scheme on its own; the version file's value is then set to the scheme's starting value.
  4. Existing projects, forward only: never renumber; if there is no `E0`, add one for the foundation work still missing and a line `- E1-equivalent: E<n>` in `## Epics` naming the first feature epic; nothing DONE is touched.
  5. Cases: `T73.6 S73 AC6 (architect): architect-agent.md carries the epic-layout job - E0: Foundation, E1: MVP, each checklist item, an omitted item named with its reason, the owner's per-epic confirmation, E1-equivalent, semantic or calendar versioning chosen by the owner` - regex checks on the file; the Contracts heading still present.
  6. SEED, shown FAILING and then restored: delete the sentence that an omitted checklist item is named with its reason.
  7. Verification: `... -SkipBuild -Only "T73\.[1-6]|frontmatter|referenced by a command exists|name the Task tool|ASCII|line endings"` prints `0 failed`. After the close: re-run `install.cmd` (the owner's step after deploy) so the installed copy carries the new text.
- **Acceptance:** in that filtered run the `T73.6` case PASSES and failed against its seed; the agent frontmatter inventory cases still pass.
- **Depends on:** T73.5 (both edit `test-kit.ps1`).
- **Context:** R63 (b): "there is NO fixed E0 list ... a checklist item left out is stated with its reason, so an omission is a recorded decision". R63 (a): no default scheme. S74 (`deploy-agent`) may later feed a boilerplate list into E0; S73 works without it and treats CI and deployment as checklist items the owner may decline - name no `deploy-agent` here. No model id in `global/agents/` (R58). ASCII only.

### [x] T73.7 - `/design` step 4 spawns `architect-agent` through the Task tool for the epic layout and E0, and a step 4c has it draft `## Versioning` for the owner to choose   (Story S73)
- **Goal:** the main session no longer writes the epics itself (S73 Behavior "/design step 4" and "Versioning is drafted by the architect"; AC6 design part).
- **Touches:** `global/commands/design.md` (step 4 near line 117, after 4a / 4b near lines 119-144 add `4c.`), `test-kit.ps1` (new cases after the last `T73.6` case).
- **Do:**
  1. Rewrite step 4: spawn `architect-agent` with the Task tool (subagent_type `architect-agent`) to propose the epic layout and E0 - E0 Foundation from the checklist (items left out named with their reason), E1 MVP, E2 onward after; the owner confirms each epic; steps 4a (Goal check) and 4b (pricing ask) apply unchanged; the agent writes the confirmed epics. An existing design with numbered epics adopts the rule forward only (never renumbered; an E0 added; `- E1-equivalent: E<n>`).
  2. Add step 4c: at the end of step 4, `architect-agent` drafts the four `## Versioning` lines from the epics and proposes semantic or calendar versioning by project kind; WAIT for the owner's choice; the version file is set to the scheme's starting value. A project with no stories drafts the same section directly in `/design` with the owner.
  3. Leave step 6 (the lock) unchanged (Open questions "S73 being locked").
  4. Cases: `T73.7 S73 AC6 (design step 4): step 4 names architect-agent and the Task tool, the E0 checklist, the owner's per-epic confirmation; a step 4c names ## Versioning and the owner's choice of scheme` - extract the text from `^4\.` to `^5\.`.
  5. SEED, shown FAILING and then restored: remove the Task tool wording from step 4 (the case fails; the inventory case "commands name the Task tool" must still be checked).
  6. Verification: `... -SkipBuild -Only "T73\.[1-7]|frontmatter|referenced by a command exists|name the Task tool|shadows a|ASCII|line endings"` prints `0 failed`. After the close: re-run `install.cmd` (the owner's step after deploy).
- **Acceptance:** in that filtered run the `T73.7` case PASSES and failed against its seed; "agent referenced by a command exists" and "commands name the Task tool" still pass.
- **Depends on:** T73.6 (the job it spawns; both edit `test-kit.ps1`).
- **Context:** R63 (g): order is stack (2), security (2b), visual (2c), R64's release review 2d (S74 - not this task; do not add 2d), requirements (3), step 4 architect epics with 4a on every epic, `## Versioning` at the end of step 4, contracts (5). CLAUDE.md: anything named `*-agent` is launched with the Task tool, never the Skill tool. ASCII only.

### [x] T73.8 - `/stories` refuses to expand a feature epic while `## Epics` lacks `E0` or `E1`, writes nothing, and names which one and `/design`   (Story S73)
- **Goal:** no feature story is written on a project without its foundation and MVP epics (S73 Behavior "/stories refuses"; AC6 stories part).
- **Touches:** `global/commands/stories.md`, `test-kit.ps1` (new cases after the last `T73.7` case).
- **Do:**
  1. Add the refusal near the top of the expand path: before expanding a feature epic (any epic other than E0), check `## Epics` of the design for `E0` and `E1`; if either is missing, write nothing and say which is missing and to run `/design`. The same applies to a handed-over ADDED id only if its epic is a feature epic.
  2. Defaults taken until the owner answers (Open questions "S73 /stories and E1-equivalent / no Epics"): a `- E1-equivalent: E<n>` line satisfies E1 (as in doc-stats); a design with no `## Epics` section (this kit's own shape) is not refused.
  3. Case: `T73.8 S73 AC6 (stories refusal): stories.md states it expands a feature epic only when ## Epics has E0 and E1, otherwise writes nothing, names the missing one and /design`.
  4. SEED, shown FAILING and then restored: remove the "writes nothing" clause.
  5. Verification: `... -SkipBuild -Only "T73\.[1-8]|frontmatter|referenced by a command exists|name the Task tool|ASCII|line endings"` prints `0 failed`. After the close: re-run `install.cmd` (the owner's step after deploy).
- **Acceptance:** in that filtered run the `T73.8` case PASSES and failed against its seed; the command inventory cases still pass.
- **Depends on:** T73.7 (both edit `test-kit.ps1`).
- **Context:** R63 (d): "`/stories` refuses to expand a feature epic while E0 or E1 is missing from DESIGN, and says which one". CLAUDE.md: stories are written one at a time, atomically - the refusal leaves STORIES.md untouched. ASCII only.

### [x] T73.9 - README, GUIDE and CHEATSHEET state the E0 / E1 rule, the `## Versioning` section and the forward-only rule; the CHANGELOG paragraph for S73   (Story S73)
- **Goal:** the owner can read the rule where the kit's other rules are (S73 AC7) and the release entry records S73 (CLAUDE.md, the CHANGELOG rule).
- **Touches:** `README.md`, `docs/GUIDE.md`, `CHEATSHEET.md`, `CHANGELOG.md` (the S73 paragraph in the `## <version> - in progress` entry), `test-kit.ps1` (new case after the last `T73.8` case).
- **Do:**
  1. In each of the three documents, state: a project has E0 (Foundation) and E1 (MVP) before its other epics, laid out by `architect-agent` in `/design` step 4; it records a `## Versioning` section (scheme, version file, what a bump means, when it bumps) drafted in step 4c, chosen by the owner; `/scaffold` writes `VERSION` `0.0.0` and `CHANGELOG.md`; `/stories` refuses a feature epic while E0 or E1 is missing; `doc-stats` WARNs and never blocks; a project with numbered epics adopts the rule forward only (never renumbered; `- E1-equivalent: E<n>`).
  2. CHANGELOG paragraph for S73 with its measured numbers (cases added, the Story test's count and time), before the story-level close.
  3. Any count the documents state (commands, agents, `dad` verbs) must still hold - S73 adds none.
  4. Case: `T73.9 S73 AC7 (documents): README.md, docs/GUIDE.md and CHEATSHEET.md each name E0, E1, ## Versioning and forward only; the in-progress CHANGELOG entry holds (S73)`.
  5. SEED, shown FAILING and then restored: remove the forward-only sentence from CHEATSHEET.md.
  6. Verification: `... -SkipBuild -Only "T73\.|ASCII|line endings|VERSION is semver|version banner matches"` prints `0 failed`; the story-level close then runs the Story test (`S73\b|T73\.` plus the Fast test pattern).
- **Acceptance:** in that filtered run the `T73.9` case PASSES and failed against its seed, and every `T73.` case passes.
- **Depends on:** T73.8 (documents what T73.1-T73.8 shipped; edits `test-kit.ps1`).
- **Context:** CLAUDE.md: kit text ASCII only (`-`, `->`, straight quotes); the CHANGELOG entry is written as the release is built, never assembled in a scratch file. S73 AC7: "README, GUIDE and CHEATSHEET each state that a project has E0 (foundation) and E1 (MVP) before its other epics and records a `## Versioning` section; a project with numbered epics adopts the rule forward only."

