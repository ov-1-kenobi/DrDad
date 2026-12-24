# Stories - DrDad
<!-- The story backlog. Managed by /stories (create from the DESIGN epics, normalize, dedupe). This
     IMPLEMENTS DESIGN.md (the contract) - it does NOT redefine requirements; anything that needs a new
     requirement goes back to /design. Stories stay editable even while DESIGN is LOCKED. Each story traces
     to an epic by tag. /taskmap shards these into TASKS.md. Keep each story self-contained. -->

<!-- Migrated from DESIGN.md's embedded "## Stories" section (pre-dated the STORIES.md/TASKS.md split
     that R7 now mandates for every project). S1-S3 below were already DONE at time of migration; full
     content preserved verbatim. DESIGN.md has no separate "Epics" list, so each story is tagged with the
     closest DESIGN.md Requirement (R#) it implements, in place of an Epic tag. -->

### Story S1: Safe uninstall (uninstall.ps1 + uninstall.cmd)   (R8)   <!-- Status: DONE closed:close-unit -->
<!-- Implemented: uninstall.ps1 + uninstall.cmd. Behaviorally verified 2026-09-19: AC1 run against a
     sandboxed fake ~/.claude via -ClaudeDir (kit commands/agents removed by exact name, non-kit files
     survive, settings.json restored byte-for-byte from settings.json.bak); real machine PATH/DAD_HOME/
     ~/.bashrc confirmed untouched by the run. AC2 verified by code review only (per human decision, to
     avoid actually `ollama rm`-ing real installed models / unsetting real env vars): models.json-driven
     variant list, checked live against `ollama list` before removal, matches the 3 named OLLAMA_* env
     vars. AC3 verified (parses + ASCII). AC4 verified both statically (no Remove-Item targets the kit
     root/$PSScriptRoot/npm/VS Code) and behaviorally (the sandbox run never touched this kit folder).
     Bug found + fixed during this verification: uninstall.ps1's PATH/DAD_HOME/~/.bashrc cleanup was NOT
     scoped by -ClaudeDir, so it had real unscoped side effects on whatever machine ran it (including the
     existing test-kit.ps1 sandbox test at the time) - now skipped when -ClaudeDir is set. -->
- **Goal:** A teardown that reverses what install.ps1 did, with an optional `-Full` for models/env.
- **Context (what install.ps1 does - reverse exactly this):**
  - Copies `global\commands\*.md` -> `%USERPROFILE%\.claude\commands\` (scaffold, design, taskmap, proto, spec, build, assets, tidy, stories, diagram, audit, grade).
  - Copies `global\agents\*.md`  -> `%USERPROFILE%\.claude\agents\` (requirements-agent, architect-agent, taskmap-agent, dev-agent, grade-agent, qa-agent, doc-researcher, hygiene-agent, scribe-agent, librarian-agent).
  - Writes `%USERPROFILE%\.claude\settings.json`, backing up any prior to `settings.json.bak`.
  - Tuning sets User env vars: `OLLAMA_FLASH_ATTENTION`, `OLLAMA_KV_CACHE_TYPE`, `OLLAMA_KEEP_ALIVE`.
  - Builds Ollama variants: `devstral-cc`, `gemma4-cc`, `qwen3-14b-cc`, `qwen3-coder-next-cc`.
- **Behavior:**
  - Default: remove ONLY the kit's 6 command files + 4 agent files by name (do NOT delete the folders or
    other files). Restore `settings.json` from `settings.json.bak` if present; else warn and leave it.
  - `-Full`: also `ollama rm` the 4 `-cc` variants and remove the 3 `OLLAMA_*` User env vars.
  - NEVER touch the kit folder, npm `@anthropic-ai/claude-code`, or the VS Code extension - print that those are manual.
  - `uninstall.cmd` = launcher mirroring `install.cmd` (`powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0uninstall.ps1" %*`, then `pause`).
- **Data / interfaces:** `param([switch]$Full)`. Reuse install.ps1's `Have` helper pattern; keep the command/agent name lists in sync with install.ps1.
- **Dependencies:** mirrors install.ps1's file lists + tuning vars.
- **Acceptance (testable):**
  - [x] AC1: after `uninstall.ps1`, the 6 command + 4 agent files are gone from `~/.claude` and `settings.json` matches the restored `.bak`. (Verified 2026-09-19 against a sandbox via `-ClaudeDir`; command/agent lists have since grown past the original "6+4" but the mechanism is confirmed correct.)
  - [x] AC2: `-Full` also removes the 4 model variants (`ollama list` no longer shows them) and the 3 `OLLAMA_*` env vars. (Code-review verified 2026-09-19, not live-run - see implementation note above.)
  - [x] AC3: `uninstall.ps1` parses (PS AST) and `uninstall.ps1`/`.cmd` are ASCII-only.
  - [x] AC4: it does NOT delete the kit folder, npm package, or extension. (Verified statically + behaviorally 2026-09-19.)
- **Dev notes:** ASCII-only (PS 5.1). Add `uninstall.ps1`/`.cmd` to the README files table + this DESIGN.md;
  add "uninstall.ps1 parses + ASCII" to the validation gate. Do a dry run first (print what would be removed).

### Story S2: Steer web tools to local-tools (CLAUDE.md convention)   (R7)   <!-- Status: DONE closed:close-unit -->
<!-- SUPERSEDED-BY-R7 (2026-09-19): implemented at close as "## Web / grounding" duplicated into all 5 type
     templates (dotnet/python/embedded/generic/unity) + avalonia. R7's later 0.13.0 stack-agnostic scaffold
     + profile-fragment refactor (docs/DESIGN.md R7) replaced that 5-way duplication: the section now lives
     ONCE, kit-owned, in templates\generic\CLAUDE.md, inherited by every scaffolded project regardless of
     stack (non-generic dirs are PROFILE.md fragments that may not carry it - enforced by
     test-kit.ps1:543-566). The story's GOAL is still met, more robustly than the original mechanism; AC1 /
     Data-interfaces below are updated to describe the current architecture rather than the superseded one. -->
- **Goal:** Make every project prefer the working local web tools over the inert built-ins.
- **Context:** Claude Code's built-in WebSearch is Anthropic-server-side - pointed at Ollama it has no backend
  and won't run; WebFetch is likewise Anthropic-oriented. The working tools are local-tools' `web_search`
  (keyless DuckDuckGo) and `ingest_url` (fetch + fold into the RAG). The model chooses the tool, so without
  guidance it may fumble toward a dead built-in.
- **Behavior:** Add this one-line convention to each project-type CLAUDE.md (identical wording):
  > Web search / URL lookup: use the `local-tools` `web_search` / `ingest_url` tools, NOT the built-in
  > WebSearch/WebFetch (those need Anthropic and don't work against local Ollama). For grounding, `web_search`
  > to find, then `ingest_url` to fetch + persist into the RAG.
- **Data / interfaces (superseded 2026-09-19, see note above):** ~~Edit the 5 template CLAUDE.md files:
  `templates\dotnet`, `python`, `embedded`, `generic`, `unity`. Put the line under each file's "Working
  agreement" section.~~ Current: the line lives ONCE in `templates\generic\CLAUDE.md`'s kit-owned "## Web /
  grounding" section; non-generic `templates\<stack>\PROFILE.md` fragments must NOT carry it
  (`test-kit.ps1:543-566` gates this).
- **Dependencies:** none.
- **Acceptance (testable):**
  - [x] AC1 (superseded wording, verified against CURRENT architecture 2026-09-19): ~~all 5 template
    CLAUDE.md files contain the web-tools convention line~~ -> `templates\generic\CLAUDE.md` contains it
    and every scaffolded project inherits it regardless of stack (confirmed: `templates\generic\CLAUDE.md`
    read directly; `test-kit.ps1` asserts no `PROFILE.md` duplicates it).
  - [x] AC2: the line names `web_search` + `ingest_url` and says NOT to use built-in WebSearch/WebFetch. (Verified verbatim in `templates\generic\CLAUDE.md`.)
  - [x] AC3: the validation gate still passes (markdown only; no broken sections).
- **Dev notes:** Markdown only (no scripts). Optionally add the same note to the README's web section.

### Story S3: Avalonia project template (templates\avalonia)   (R7)   <!-- Status: DONE closed:close-unit -->
<!-- SUPERSEDED-BY-R7 (2026-09-19): implemented at close as templates\avalonia\CLAUDE.md (a full file) +
     Types row in templates\README.md + a stack-named /scaffold avalonia. R7's later 0.13.0 stack-agnostic
     scaffold + profile-fragment refactor (docs/DESIGN.md R7) replaced this: templates\avalonia\CLAUDE.md
     no longer exists, replaced by templates\avalonia\PROFILE.md (a fragment with no kit-owned sections -
     enforced by test-kit.ps1:543-566), and the stack is now chosen inside /design step 2 (which lists
     avalonia), not via a per-stack /scaffold argument. The story's GOAL is still met via this two-step
     flow; AC1/AC4 below are updated to describe the current architecture rather than the superseded one. -->
- **Goal:** Add an `avalonia` project type so `/scaffold avalonia` sets up a cross-platform .NET XAML desktop app.
- **Context:**
  - Templates live in `templates\<type>\`, each with a `CLAUDE.md`; non-Unity types also use
    `templates\_common\.mcp.json` + `templates\_common\docs\DESIGN.md`. `/scaffold` **auto-lists** the
    subfolders of `templates\` (skipping `_common`), so simply ADDING `templates\avalonia\CLAUDE.md`
    makes `/scaffold avalonia` appear - no change to `scaffold.md` needed.
  - Avalonia = cross-platform .NET XAML UI framework (WPF-like), MVVM. Confirmed tooling (re-verify current
    via `web_search` / docs.avaloniaui.net):
    - scaffold an app: `dotnet new install Avalonia.Templates` then `dotnet new avalonia.mvvm -o <name>` (uses CommunityToolkit.Mvvm).
    - build/test/run: `dotnet build` / `dotnet test` / `dotnet run`. Plain VM/service tests need no Avalonia
      setup (xUnit/NUnit); control-level UI tests use `Avalonia.Headless.XUnit` (or `.NUnit`) with the
      `[AvaloniaTestApplication]` attribute.
  - It's C#/.NET (Devstral's lane) but has a VISUAL component - like Unity-lite, look/feel needs human eyes.
- **Behavior:** Create `templates\avalonia\CLAUDE.md` modeled on `templates\dotnet\CLAUDE.md` (same sections +
  the standard Modes block), Avalonia-flavored:
  - **Stack:** C# / .NET, Avalonia 11 (XAML), MVVM via CommunityToolkit.Mvvm.
  - **Design doc:** `docs/DESIGN.md` (uses `_common`).
  - **Placeholder convention:** MVVM - ViewModels with in-memory/mock data behind interfaces; design-time
    data for XAML previews; stub services; `// TODO` markers.
  - **Build / test / run:** `dotnet build` / `dotnet test` (control tests via `Avalonia.Headless.XUnit` +
    `[AvaloniaTestApplication]`) / `dotnet run` to view the UI.
  - **Human-in-loop (visual):** implement + write headless/logic tests, then hand me a "run `dotnet run` and
    check" + Visual Inspection checklist - I'm the eyes for look/feel.
  - Same Modes block + Working agreement as the other templates.
- **Data / interfaces (superseded 2026-09-19, see note above):** ~~new file `templates\avalonia\CLAUDE.md`~~
  -> `templates\avalonia\PROFILE.md` (a fragment: Stack/Placeholder/Build-test-run/Human-in-loop only, no
  kit-owned sections); add an `avalonia` row to the Stack profiles table in `templates\README.md` (still
  current, table renamed from "Types" in the 0.13.0 refactor).
- **Dependencies:** none (uses existing `_common`).
- **Acceptance (testable):**
  - [x] AC1 (superseded wording, verified against CURRENT architecture 2026-09-19): ~~`templates\avalonia\
    CLAUDE.md` exists with the Modes block + dotnet build/test/run + MVVM placeholder + visual
    human-in-loop~~ -> `templates\avalonia\PROFILE.md` exists with dotnet build/test/run + MVVM placeholder
    + visual human-in-loop (Modes is kit-owned, inherited from `templates\generic\CLAUDE.md`, correctly
    NOT duplicated here per `test-kit.ps1:543-566`).
  - [x] AC2: `templates\README.md` Types table lists `avalonia`. (Table is now "Stack profiles"; row confirmed present.)
  - [x] AC3: files are ASCII; the validation gate still passes.
  - [ ] AC4 (superseded wording, STILL UNVERIFIED end-to-end): ~~(manual) `/scaffold avalonia` appears in
    the menu and scaffolds a project~~ -> (manual) `/design` step 2 offers `avalonia` as a stack choice and
    correctly copies CLAUDE.md's Stack/Build-test-run/Placeholder/Human-in-loop from
    `templates\avalonia\PROFILE.md` with no leftover kit-owned duplication. This requires a live human run
    of `/design`; left unticked per grade card S3 suggestion 3 (not something to fabricate a tick for).
- **Dev notes:** ASCII only. Mirror the structure/wording of `templates\dotnet\CLAUDE.md`. Re-confirm current
  Avalonia template/test package names via `web_search` / docs.avaloniaui.net before finalizing.

### Story S4: Sandbox-real-state / explicit-consent as a checkable convention   (R35)   <!-- Status: DONE closed:close-unit -->
- **Goal:** Turn the pattern behind R35 into a general, CHECKABLE convention - not the one-off fix already
  in `uninstall.ps1` - so any future command/agent that scripts install/uninstall/teardown/state-mutating
  behavior is required to (a) verify real-state-touching acceptance criteria against an isolated,
  parameterized target, never the live machine, with that isolation checked to cover every mutating code
  path, and (b) get explicit human consent before running an irreversible or outside-the-project action
  live, recording which happened (live-sandboxed vs code-review-only) and why.
- **Context:** The motivating incident is already fixed: `uninstall.ps1`'s PATH/`DAD_HOME`/`~/.bashrc`
  cleanup section was not scoped by `-ClaudeDir`, so every "sandboxed" run - including the existing
  `test-kit.ps1` suite - silently mutated the real machine's environment; it is now skipped with an
  explicit guard (`uninstall.ps1` lines ~96-133: `if ($ClaudeDir) { ... skip ... } else { ... real
  mutation ... }`) and documented in Story S1's dev note. What is MISSING is a mechanism that would catch
  the *next* script that makes this mistake, and an explicit instruction surface telling `dev-agent`/
  `qa-agent` to ask before running an irreversible action live. R28 is the model for how a convention
  becomes an enforced gate here: `ratchet.ps1` is wired directly into `close-unit.ps1` (see
  `close-unit.ps1` lines ~354-363 and ~566-569) rather than living only as prose in DESIGN.md.
- **Behavior:**
  - Add a short, explicit instruction block to `global\agents\dev-agent.md` and `global\agents\qa-agent.md`
    (same shape as their existing "App Control / STOP" blocks) stating R35's two rules: never verify a
    real-state-touching AC against the live machine (use a `-ClaudeDir`/temp-dir-style override instead),
    and never run an irreversible/outside-the-project action live without asking the human first
    (code-review-only is an acceptable substitute when they decline).
  - Add a `Test-Case` to `test-kit.ps1` that greps known state-mutating scripts (starting with
    `uninstall.ps1`, extendable to any future install/uninstall/teardown script) for a state-mutation
    pattern (`SetEnvironmentVariable(...,"User")`, `ollama rm`, `Remove-Item` outside the project root,
    registry edits) that is NOT enclosed in a param-guarded conditional (an `if ($ClaudeDir)`/override-style
    guard). This should PASS today against the fixed `uninstall.ps1` and FAIL if that guard is ever removed
    - i.e., it mechanically catches the exact class of bug the dogfood audit found by luck, per R24's rule
      that a state fact should be computed, not rediscovered by chance.
  - Record in grade-card convention (wherever `grade-agent`'s template/instructions describe what a card
    must contain) that any unit whose acceptance criteria could touch real machine state must state which
    verification mode happened (live-sandboxed vs code-review-only) and why - mirroring the format already
    used in Story S1's dev note above.
- **Data / interfaces:** New instruction text in `global\agents\dev-agent.md` and
  `global\agents\qa-agent.md`; one new `Test-Case` block in `test-kit.ps1`; grade-agent's card-content
  instructions (wherever they currently live, e.g. `global\agents\grade-agent.md`).
- **Dependencies:** R28 (`ratchet.ps1` wired into `close-unit.ps1`) as the precedent pattern for turning a
  prose convention into a script gate; the already-fixed `uninstall.ps1` as the canonical passing case.
- **Acceptance (testable):**
  - [ ] AC1: `global\agents\dev-agent.md` and `global\agents\qa-agent.md` each contain an explicit block
    naming both R35 rules (isolated target for real-state ACs; explicit consent before irreversible/live
    action), in the same instructional style as their existing STOP blocks.
  - [ ] AC2: `test-kit.ps1` has a new `Test-Case` that statically checks `uninstall.ps1` (and any other
    listed state-mutating script) for state-mutation calls unguarded by a param-conditional; it passes
    against the current fixed file and is demonstrated to fail if the guard is removed.
  - [ ] AC3: grade-agent's instructions/template require recording verification mode (live-sandboxed vs
    code-review-only) + reason for any unit touching real machine state, matching the S1 dev-note format.
  - [ ] AC4: the full validation gate (`test-kit.ps1`) still passes after the additions; new files/edits are
    ASCII-only.
- **Dev notes:** This is a generalization story, not a re-fix - `uninstall.ps1` itself needs no further
  code change. Keep the new `Test-Case` pattern-based/language-agnostic-ish (grep on known dangerous calls)
  rather than hard-coding `uninstall.ps1`'s exact line numbers, per R28/R29's own lesson about pinning
  implementation details in a gate. ASCII only (PS 5.1).

### Story S5: Rename the distribution package DAD-kit -> DrDad (cosmetic only)   (R8)   <!-- Status: DONE closed:close-unit -->
- **Goal:** `package-kit.ps1` produces `DrDad-v<version>.zip`/folder instead of `DAD-kit-v<version>`, so a
  fresh distribution matches the product's actual name, without touching anything the installer relies on.
- **Context:** "DAD-kit" is not just a display name - `install.ps1`'s dev-path placeholder
  (`C:\Projects\Claude\MCP\DAD-kit`), the `.bashrc` managed-block markers (`# >>> DAD-kit >>>` /
  `# <<< DAD-kit <<<`), and ~15 `test-kit.ps1` assertions all depend on that literal string. README.md
  already documents the mismatch as deliberate: "asset is named `DAD-kit-v<x>.zip` for historical reasons;
  it is DrDad inside." This story is scoped to ONLY the packaged output's name - explicitly NOT the
  placeholder, NOT the bashrc markers, NOT any existing install's paths. A full rename (placeholder +
  bashrc markers + every template `.mcp.json` + migration for existing installs) was considered and
  deliberately deferred - out of scope here.
- **Behavior:**
  - `package-kit.ps1`: change `$name = "DAD-kit-v$version"` to `$name = "DrDad-v$version"` (and the two
    header-comment examples at the top of the file that show the old name).
  - `README.md`: update the naming note (currently says the zip "is named `DAD-kit-v<x>.zip` for historical
    reasons") to reflect the new packaged name; keep the explanation that `DAD-kit` lives on internally as
    the dev-path placeholder.
  - Do NOT touch `install.ps1`'s `$old` placeholder, the `.bashrc` markers, or any `templates/*/.mcp.json`
    placeholder string - all still say `DAD-kit` by design (see Context).
- **Data / interfaces:** `package-kit.ps1` (the `$name` line + header comments), `README.md` (one note).
- **Dependencies:** none.
- **Acceptance (testable):**
  - [ ] AC1: `package-kit.ps1 -Folder` produces `DrDad-v<version>` (not `DAD-kit-v<version>`) in the output
    dir; `package-kit.ps1` (zip mode) produces `DrDad-v<version>.zip`.
  - [ ] AC2: the packaged output still passes the existing placeholder self-check (the dev-path placeholder
    string inside `.mcp.json` etc. is untouched and still says `DAD-kit`, per Context).
  - [ ] AC3: `test-kit.ps1`'s packaging assertion (currently `$out = Join-Path $sb "DAD-kit-v$v"`, around
    line 614) is updated to expect `DrDad-v$v`, and the full validation gate still passes.
  - [ ] AC4: README.md's naming note reflects the new packaged name and still explains why `DAD-kit`
    persists internally.
- **Dev notes:** Small, low-risk, single-file-plus-doc change. Do not let this drift into the full-rename
  scope (placeholder/bashrc/`.mcp.json`) - that was explicitly deferred; file a separate story/requirement
  if that is ever wanted.

### Story S6: Walking-skeleton ratchet - doc-stats `[ratchet]` finding   (R36)   <!-- Status: DONE closed:close-unit -->
- **Goal:** `doc-stats.ps1 -Findings` computes and WARNs when a project's planning mass (stories + tasks)
  has grown far ahead of its proven/DONE footprint - the mechanism that would have caught the ModelTest
  bake-off's Opus failure (28 stories / 35 tasks sharded, 0 done) automatically, without a human having to
  notice it by hand.
- **Context:** `docs/ASSESSMENT.md` Failure B is the motivating incident. `docs/DESIGN.md` R36 + contract
  `## Contracts` `### C1` (sub-decisions C1a and C1b) already PIN the exact formula, tag, message wording,
  and worked examples - this story implements what is pinned, it does not re-derive it. C1a chose **Option
  B**: `mass = storiesTotal + tasksTotal`, `doneRatio = (storiesDone + tasksDone) / mass`, fire when
  `mass >= 15 AND doneRatio < 0.15`. C1b pins the tag (`[ratchet]`) and the exact message template
  (read it directly from `docs/DESIGN.md` - do not retype it from memory here, this note is a pointer, not
  the source of truth).
- **Behavior:** add the `[ratchet]` computation to `doc-stats.ps1`'s `-Findings` block, alongside the other
  generated findings (`[design]`/`[scribe]`/`[taskmap]`/`[integrity]`/etc. - same code region, same
  generated-not-authored pattern). Use `storyIds.Count`/`storiesDone.Count`/`tasks.Count`/`tasksDone.Count`
  (already computed earlier in the script - do not add a new data source). WARN only - append to `$f`,
  never block `/build`/`close-unit`/a LOCK gate (per C1d's invariant). Keep the threshold constants (`15`,
  `0.15`) named and near the top of the `[ratchet]` block, easy to retune from a single false-positive/
  false-negative report - the same convention other WARN thresholds in this file already follow (e.g. the
  `>= 5` uncommitted-done threshold near the `[integrity]` block).
- **Data / interfaces:** `doc-stats.ps1` only (the `-Findings` function).
- **Dependencies:** none (R36/C1 are already LOCKED in `docs/DESIGN.md`).
- **Acceptance (testable):**
  - [ ] AC1: a project with `mass >= 15` and `doneRatio < 15%` gets a `[ratchet]` finding in
    `doc-stats -Findings`, matching the message shape pinned in `docs/DESIGN.md` C1b.
  - [ ] AC2: a fresh/small project (`mass < 15`) stays silent - no false positive. Worked example from C1a:
    3 stories / 0 tasks, `mass = 3` -> silent.
  - [ ] AC3: a healthy large project (proportionate progress, `doneRatio >= 15%`) stays silent even with
    high mass. Worked example from C1a: 50 stories/10 done + 80 tasks/40 done, `mass = 130`,
    `doneRatio = 38.5%` -> silent.
  - [ ] AC4: the real ModelTest/Opus numbers reproduce the fire as a regression test: 28 stories/0 done +
    35 tasks/0 done -> `mass = 63`, `doneRatio = 0%` -> `[ratchet]` fires with the exact pinned wording.
  - [ ] AC5: a "stalled large project" (50 stories/3 done + 80 tasks/5 done, `doneRatio = 6.2%`) also fires
    - the scenario Option A (rejected in C1a) would have missed after its first close.
  - [ ] AC6: the full validation gate (`test-kit.ps1`) passes; a new `Test-Case` covers AC1-AC5 (sandbox
    fixtures at each mass/doneRatio combination, same pattern as the existing `[integrity]`/`[scribe]`
    finding tests).
- **Dev notes:** Formula/tag/message/thresholds are FULLY PINNED in `docs/DESIGN.md`'s `## Contracts` C1a/
  C1b - read them directly before writing code; do not re-derive or improvise the wording. WARN severity
  only, matching `[research]`/`[style]`/`[ux]`, never `[design]`'s LOCK-blocking class.

### Story S7: Ask-time scope pricing - state the cost before scope grows   (R36)   <!-- Status: DONE closed:close-unit -->
<!-- Implemented: T7.1 (global\commands\stories.md step 2b) + T7.2 (global\commands\design.md step 4b) +
     T7.3 (test-kit.ps1 static Test-Case), commits 49509a1/6c364a5/e8b8320. AC1/AC2/AC4 verified (dev+qa
     traced the pricing sentences character-for-character against docs\DESIGN.md's C1c, confirmed the
     no-fabrication rule, the explicit WAIT, and the epic/requirement vocabulary adaptation; AC4's
     test-kit.ps1 case was proven to be a real negative test, not a tautology, by qa-agent temporarily
     removing the sentences and watching it fail). AC3 (installed copies in %USERPROFILE%\.claude\commands\
     refreshed) is DEFERRED per R35(b): install.cmd mutates state OUTSIDE this project and needs the
     human's explicit consent before running live. Grade card grades\S7_GRADE.md flagged this gap; it is
     recorded here per T7.3's own Context instruction rather than left silent. Run install.cmd before the
     next live /stories or /design session picks up T7.1/T7.2's changes. -->
- **Goal:** when `/stories` expands a requirement into stories, or `/design` adds a new requirement, the
  orchestrator states the story/task-count cost BEFORE asking the human to approve continuing to scope vs.
  building now - so the cost of saying yes is visible at the moment of the ask. This is the other half of
  R36's loop (SCOPE -> **PRICE -> ASK** -> WALK/WARN -> BUILD -> ANALYZE -> repeat); S6 is the WALK/WARN
  backstop, this story is the PRICE/ASK front door.
- **Context:** `docs/ASSESSMENT.md` Failure B - Opus's own `DESIGN.md` recorded "the v1 scope then grew by
  four features" with no visible cost attached to that yes. `docs/DESIGN.md` R36 + contract `## Contracts`
  `### C1` sub-decision **C1c** pins the exact sentence shapes for two trigger points (read C1c directly -
  it has the full templates and a worked trace against the real Opus moment). This kit has **no Epics
  section** (DESIGN.md's own convention tags stories by Requirement id, e.g. `(R8)`, `(R35)`, `(R36)` - see
  S1-S6 above) - C1c's worked example uses Opus's `E6` epic id because THAT project has epics; when
  implementing the `/design`-side trigger here, adapt the sentence to this kit's own vocabulary (a new
  Requirement, not an epic) rather than copying "epic" language verbatim into a kit that has none.
  - **Trigger 1 - `/stories`' expand loop** (`global\commands\stories.md`, its "ONE EPIC AT A TIME" loop
    step 2, which already runs `dad doc-stats -Findings` between spawns): before spawning the next
    scribe-agent, snapshot `storiesTotal/tasksTotal/storiesDone/tasksDone`; after it returns and
    `doc-stats -Findings` prints the new numbers, state the delta and ask explicitly: build what's already
    scoped, or keep expanding? Real counts, not an estimate (C1c's "at `/stories`" branch).
  - **Trigger 2 - `/design`'s requirement/epic-adding step** (`global\commands\design.md`, its requirements/
    epics capture step, "3. Capture requirements" / "4. Group into epics"): when a NEW requirement is added
    that will need stories not yet written, count only what currently exists (requirements/epics so far) and
    say plainly that the story/task cost isn't priced yet - `/stories` will show the real number when it
    expands this requirement. Do NOT fabricate a story-count estimate for unexpanded scope (C1c's explicit
    "honest gap" - `ASSESSMENT.md` flagged invented estimates as option (d)'s biggest risk).
- **Behavior:** edit `global\commands\stories.md`'s expand-loop step to add the pricing sentence + explicit
  "build now, or keep scoping?" question, using C1c's real-counts template (adapted to this kit's R#
  vocabulary where it names "epic"). Edit `global\commands\design.md`'s requirements-capture step
  similarly, using C1c's epic-count-only template, adapted the same way. Both edits are PROMPT TEXT
  (instructions the orchestrator/human read), not PowerShell - small, targeted insertions into the existing
  step text, not a rewrite of either file.
- **Data / interfaces:** `global\commands\stories.md`, `global\commands\design.md`. After editing, re-run
  `install.cmd` per `CLAUDE.md`'s "Global commands/agents" convention (installed copies must match).
- **Dependencies:** none (R36/C1 are already LOCKED in `docs/DESIGN.md`); independent of S6 (no shared code
  - C1d pins the ratchet and the pricing ask as independently computed, only narratively linked in wording).
- **Acceptance (testable):**
  - [ ] AC1: `global\commands\stories.md`'s expand-loop step contains the pricing sentence shape from C1c
    (real story/task-count delta + an explicit build-vs-keep-scoping question) at the point where the next
    epic/requirement would be spawned.
  - [ ] AC2: `global\commands\design.md`'s requirement/epic-capture step contains the epic-count-only
    pricing sentence shape from C1c, explicitly stating the story/task cost is "not priced yet" rather than
    inventing a number.
  - [ ] AC3: `install.cmd` has been re-run (or the story notes that it must be, if this is verified by
    static file content only) so the installed copies in `%USERPROFILE%\.claude\commands\` match.
  - [ ] AC4: the full validation gate (`test-kit.ps1`) passes; a new `Test-Case` statically greps both
    command files for the pricing-sentence language (prose content, so a presence/shape check - matching
    how other prompt-content `Test-Case`s in this file already work, not a behavioral test).
- **Dev notes:** This is PROMPT TEXT, not code - there is no build to verify beyond ASCII/parse checks and
  the static content test. Keep the wording close to C1c's pinned sentences (read `docs/DESIGN.md` directly)
  so the shipped mechanism does not drift from what the human approved in `/design`.

<!-- The /design pass happened: S8/S9/S10 are now tagged to R38 (gate activity leaves EVIDENCE -
     R38a active proof, R38b a durable queryable record, R38c computed run cost). S11 moved to R32:
     it interrogates R32's same-session-subagent mitigation, not R38's evidence thesis. -->

### Story S8: dad gates-smoke - prove the gates actually fire   (R38)   <!-- Status: DONE closed:close-unit -->
- **Goal:** A standalone command that deliberately provokes a known violation against each of DrDad's real
  gates on a target project and confirms each one actually intercepts it - not that the hook file merely
  exists.
- **Context:** Today a gate's presence (the script/hook file existing) is not the same as it firing on the
  exact violation it claims to catch. This story closes that gap with an active smoke test rather than a
  passive file-existence check.
- **Behavior:**
  - Force 4+ identical consecutive tool calls and confirm the loop guard blocks the 4th.
  - Engineer a shrunk test/story count and confirm the ratchet (`[ratchet]` finding / R36 mechanism)
    refuses the close.
  - Leave uncommitted code with no `.dad-verified` stamp and confirm dad-guard blocks the Stop.
  - Exits 0 only if every gate it can safely provoke actually intercepted.
  - Exits non-zero and NAMES the gate if one silently let something through.
  - Degrades to a reported SKIP (never a false pass) for a gate whose violation needs state it can't
    safely construct on its own.
- **Data / interfaces:** New standalone command (e.g. `dad gates-smoke`), scoped to a target project path;
  reads/exercises the existing loop guard, ratchet (R36/C1), and dad-guard mechanisms without modifying them.
- **Dependencies:** none (exercises existing R36/ratchet + dad-guard/loop-guard mechanisms as black boxes).
- **Acceptance (testable):**
  - [ ] AC1: 4+ identical consecutive tool calls against a target project are blocked on the 4th by the loop
    guard, and `gates-smoke` reports this as intercepted.
  - [ ] AC2: a shrunk test/story count scenario causes the ratchet to refuse the close; `gates-smoke` reports
    this as intercepted.
  - [ ] AC3: uncommitted code with no `.dad-verified` stamp is blocked at Stop by dad-guard; `gates-smoke`
    reports this as intercepted.
  - [ ] AC4: `gates-smoke` exits 0 only when every gate it safely provoked was actually intercepted; if any
    gate silently lets a violation through, it exits non-zero and names that gate.
  - [ ] AC5: any gate whose violation cannot be safely constructed is reported as SKIP, never fabricated as a
    pass.
- **Dev notes:** Inspired by claude-gates (DevRik99)'s `smoke` command, which does exactly this across its 50
  gates.

### Story S9: Structured gate decision log   (R38)   <!-- Status: DONE closed:close-unit -->
- **Goal:** Every `block` a DrDad gate produces (loop guard, ratchet, dad-guard, a close-unit refusal),
  plus C3b's `allow` heartbeats, gets appended as one structured, machine-readable line - not just printed
  to console and lost. WARN findings are not gate decisions and are never logged (C3 header).
- **Context:** Gate decisions today are ephemeral console output. Making them a durable, queryable record is
  what would let `grade-trends.ps1` / `/retro` (R27) mine real data instead of parsing prose after the fact.
- **Behavior:**
  - Defines this as the real data `grade-trends.ps1` / `/retro` (R27) should be mining (e.g. "a theme in
    40%+ of cards is a convention problem") instead of parsing prose after the fact.
  - Would let a head-to-head model comparison count gate interventions automatically instead of a human
    watching and noting them by hand.
- **Data / interfaces:** Contract: C3 (C3a-C3f) in docs/DESIGN.md. One committed file per project,
  `grades/gates-log.jsonl` (C3a); one compact JSON object per line, UTF-8 no BOM, LF, SEVEN required fields
  `v, ts, gate, decision, tool, reason, session` (C3b); `decision` is `allow` or `block` only. Written by
  `dad-loopguard.ps1`, `dad-guard.ps1`'s Stop hook, `ratchet.ps1`, and `close-unit.ps1`'s refusal paths;
  queried via `dad-gates-log.ps1 -Query` (C3e).
- **Dependencies:** none; feeds S10 (per-run stats) as a data source for its gate-interventions figure.
- **Acceptance (testable):**
  - [ ] AC1: per C3b's per-gate table, `loop-guard` and `dad-guard-stop` each write ONE `allow` "armed" line
    on the session's first invocation (first Stop, for `dad-guard-stop`), then every `block`; `ratchet` and
    `close-unit-refusal` write EVERY invocation (`allow` or `block`). Each line lands in
    `grades/gates-log.jsonl` with all seven C3b fields present (`""` when not applicable) and no `warn`
    decision.
  - [ ] AC2: the log is queryable per C3e (`-Query [-Gate <id>] [-Decision <allow|block>] [-Since] [-Last]
    [-Count]`, e.g. `-Decision block` for deny-only) with stdout verbatim JSONL only - no hand-parsing of
    console output or prose.
  - [ ] AC3: `grade-trends.ps1` / `/retro` (R27) can read this log as a data source instead of parsing prose.
- **Dev notes:** Inspired by claude-gates (DevRik99)'s `.ai/gates-log.jsonl` (timestamp, gate, tool, reason,
  session - queryable via `claude-gates log --deny --gate <id>`).

### Story S10: Per-run stats summary   (R38)   <!-- Status: DONE closed:close-unit -->
- **Goal:** At the end of a `/build` scope or a full `/audit`, auto-generate a short, computed-not-narrated
  summary: tokens used, wall-clock time, files touched, findings count, gate interventions (pulled from S9's
  log).
- **Context:** This directly serves cost/reliability comparisons already underway elsewhere in this kit,
  turning a run's cost into a computed fact rather than a human's after-the-fact narration.
- **Behavior:**
  - Directly serves cost/reliability comparisons already underway elsewhere in this kit.
  - Depends on S9 (the gate decision log) as its data source for the gate-interventions figure - note this
    dependency explicitly.
- **Data / interfaces:** Contract: C4 (C4a-C4d) in docs/DESIGN.md. `dad-run-summary.ps1` prints
  `[run-summary]` lines (tokens, wall-clock, files touched, findings, gate interventions) at the end of a
  `/build` scope or a full `/audit`; every figure names its `source:` (C4c invariant). Window from
  `-StartTime` / `-SinceCommit` (caller-supplied) else `.claude\.dad-session.json`'s `first_seen_utc`
  (C4b). READ-ONLY and never blocks: writes no project state, no gate depends on it.
- **Dependencies:** S9 (the structured gate decision log) - required as the data source for the
  gate-interventions figure in the summary.
- **Acceptance (testable):**
  - [ ] AC1: at the end of a `/build` scope or a full `/audit`, `dad-run-summary.ps1` prints, computed (not
    narrated) and each printed figure with its `source:`: wall-clock over the window (`caller-supplied`, or the labelled
    `session start` fallback when `-StartTime`/`-SinceCommit` is absent - C4c); files touched as the
    deduplicated union of committed + uncommitted + untracked, printed SPLIT, e.g. `files touched: 14 (11
    committed, 3 uncommitted)`, no extension/directory filter (C4d); findings count (`doc-stats
    -Findings`); and tokens as EITHER a measured figure with its transcript source and version OR C4a's
    fallback line naming its reason, e.g. `tokens: not available (harness=copilot-cli: ...)` - never a
    fabricated number and never a bare "not available" (C4a).
  - [ ] AC2: the summary's gate-interventions figure is pulled from S9's structured gate decision log, not
    from a human's manual count.
  - [ ] AC3: the summary generation does not require a human to watch and tally interventions by hand.
- **Dev notes:** Inspired by claude-code-audit-gate (fotografvecerek-ai)'s STATISTIKA.html (lines of code,
  screens, findings, time, exact token counts, generated at the end of every audit run).

### Story S11: [SPIKE] Should high-stakes verification run as a separate process?   (R32)   <!-- Status: DONE closed:close-unit -->
- **Type:** Research spike (no code) - **[human]** decision pending; do NOT implement anything for this
  story.
- **Goal:** Produce a short, cited written recommendation on whether DrDad's grade-agent/librarian-agent (or
  a future high-stakes gate) should run as a fully separate Claude Code process - its own workspace,
  read-only repo access, a file/message bus back to the main session - rather than a same-session Task-tool
  subagent. Do NOT implement anything for this story.
- **Context:**
  - R32 already establishes that a same-session subagent is "an unguarded, unobservable region" and
    mitigates this through discipline (one agent per unit, orchestrator regains control between spawns).
  - claude-code-audit-gate (fotografvecerek-ai) answers the identical underlying problem structurally
    instead: its auditor runs as a genuinely separate OS process (a second Claude Code window, "Kapitan"
    building / "Auditor" reviewing) connected by a HANDOFF -> EVIDENCE -> VERDICT bus, so it literally
    cannot share contaminated context with the agent it's reviewing.
  - The deliverable must weigh that real gain (closes R32's gap structurally) against the real cost
    (coordinating two live sessions instead of one).
  - Explicitly mark this as a **[human]**-flagged decision - do not build toward either answer until a human
    picks one - the same pattern as architect-agent hunting an underspecified contract and forcing a
    human-approved pin rather than guessing.
- **Behavior:** Write the recommendation into this story's own Dev notes (below) or a pointed-to doc (e.g.
  `docs/SOURCES.md`); it must cite R32 and claude-code-audit-gate's Kapitan/Auditor architecture, weigh the
  structural gain against the two-live-session coordination cost, and explicitly defer the choice to a
  human. No build/task work follows from this story until that human decision is made.
- **Data / interfaces:** None (no code). Deliverable is a written recommendation (in this story's Dev notes
  or a linked doc).
- **Dependencies:** R32 (same-session subagent isolation discipline) as the baseline being evaluated against.
- **Acceptance (testable, "deliverable produced" not code-tested):**
  - [x] AC1: a written recommendation exists (in this story's Dev notes / a Context subsection, or points to
    where it should be written) citing R32 and claude-code-audit-gate's Kapitan/Auditor architecture.
  - [x] AC2: the recommendation explicitly states it is a **[human]** decision pending approval, and does not
    commit to building either option. (Satisfied; the human then DECIDED on 2026-09-30 - see "Decision" below.)
- **Dev notes:** Inspired by claude-code-audit-gate (fotografvecerek-ai)'s Kapitan/Auditor two-process
  (HANDOFF -> EVIDENCE -> VERDICT) architecture. This is a RESEARCH SPIKE, not a build story - flagged
  **[human]** for decision, still unresolved: nobody has picked option A, B or C yet.
- **Recommendation (draft - pending human decision, satisfies AC1):**
  - **Option A - status quo (same-session Task-tool subagent, R32's discipline).** Pros: no new
    infrastructure; matches how the kit's other subagents already run (unverified - would need measurement;
    neither R32 nor S11's Context says so). Evidence (R32): eleven graded runs in the MAIN loop produced zero
    loops, and bounded one-agent-per-unit spawns succeeded (`taskmap-agent` in 5 and 9 calls); note the
    eleven runs are main-loop runs, not evidence about subagents. R32's remedy for subagents is discipline
    (one agent per unit, orchestrator regains control and runs `doc-stats -Findings` between spawns, retry
    limit of one) plus DETECTION via `dad watch` (R33). Cons: does NOT structurally close R32's gap - inside
    a subagent (R32) the `PreToolUse` hook does not fire (R32(a)), `tools:` frontmatter does not restrain it
    (R32(b)), and its transcript cannot reliably be exported (R32(c)); "nothing can interrupt a spawn"
    (R32), so the "unguarded, unobservable region" remains real. Three consecutive runs died inside a
    subagent (R32: `taskmap-agent` 920 calls, `scribe-agent` 947 and 1023) - those were whole-job spawns, now
    bounded by the discipline. That the orchestrator also cannot poll or read a progress file while a Task
    call is in flight is not stated by R32 (unverified - would need measurement).
  - **Option B - fully separate OS process (Kapitan/Auditor pattern, claude-code-audit-gate).**
    grade-agent/librarian-agent (or a future high-stakes gate) runs as a second, independent Claude Code
    process with its own workspace, read-only repo access, and a file/message bus back to the main session
    (HANDOFF -> EVIDENCE -> VERDICT). In claude-code-audit-gate (fotografvecerek-ai) the two processes are two
    separate Claude Code windows, "Kapitan" building and "Auditor" reviewing (S11 Context); nothing further
    about that project is asserted here. Pros: cannot share contaminated context with the agent under review
    (S11 Context) - addresses R32's gap structurally instead of by discipline. Whether the second process's
    OWN hooks (`PreToolUse` loop guard) and `tools:` list would govern its tool calls is unverified - would
    need measurement (R32(a)/(b) only establish the gap for a same-session SUBAGENT; R37(c) is the precedent
    that vendor behavior is a hypothesis until measured). Also unverified - would need measurement: that a
    runaway auditor can be observed/killed from outside the main session, and that read-only repo access
    would be an OS/filesystem-level guarantee rather than a tool-allowlist promise. Cons: the cost of
    coordinating two live sessions instead of one (S11 Context) - process lifecycle, and the bus itself
    becomes new surface to design, gate and maintain; loses the kit's single-session continuation model and
    adds friction to the common, non-highest-stakes case (both kit-side judgment, unverified - would need
    measurement).
  - **Where the tradeoff actually bites:** R32 records three deaths inside subagents, then success once
    spawns were bounded to one unit (R32: 5 and 9 calls); it holds no measurements for dev/qa/hygiene or
    grade/librarian subagents (unverified - would need measurement). If that holds, Option B's structural
    fix is insurance against a rare class of failure rather than a fix for an active one; the gain
    (structural closure of R32's gap) is weighed against the two-live-session coordination cost. That
    argues against an all-or-nothing swap and toward a **hybrid** (Option C): separate-process ONLY for the
    single highest-stakes verification point (e.g. grade-agent's final LOCK-adjacent verdict, or a future
    audit-gate signoff), same-session for everything else.
  - **[human] decision required - pick one before any code is written toward this:** (A) keep same-session
    for all agents: (B) go fully separate-process for all high-stakes agents; or (C) hybrid - separate-
    process only for the named highest-stakes gate(s), same-session for the rest. This write-up does not
    pick for you; no build work follows from S11 until the human answers.
- **Decision ([human], 2026-09-30): Option A - keep same-session subagents - PLUS computed checks on
  verifier claims. Options B and C are NOT built.** Evidence recorded at decision time (this run, measured,
  replacing the "unverified" marks above for dev/qa/hygiene/grade units): about 35 subagent spawns across
  dev, qa, grade, hygiene, scribe, taskmap and measurement agents, the longest at 67 tool calls, none looped,
  none needed killing, every one returned. The failures actually observed were NOT runaway loops but
  unreliable SELF-REPORTS by a same-session verifier: (1) the S9 grade-agent claimed it could not confirm
  dad-guard's first-Stop armed line (it exists at dad-guard.ps1:168) and admitted it had not read the test
  bodies; (2) the S10 hygiene pass reported no stray root files while `doc-stats` flagged two; (3) graders
  were biased by the orchestrator's own known-issues lists. A separate process would not have fixed (1) or
  (2) - what caught them was the orchestrator re-checking with a computed source (grep, `doc-stats`, the
  suite). So the response is to make verifier claims COMPUTED or cross-checked (R24: never accept an
  assertion a script can settle) - tracked as Story S18. Revisit B/C only if a MEASURED same-session
  verifier failure recurs AFTER S18, and measure first whether a second `claude` process's own hooks fire.

<!-- S12 is NOT part of the Receipts (R38) grouping above - it is tagged to R37, like S1-S7. It appears
     after S11 only to keep story ids in numeric order. -->

### Story S12: GitHub Copilot CLI as a second harness (opt-in install target)   (R37)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the kit's two gates - the Stop guard (`dad-guard.ps1`) and the loop guard (`dad-loopguard.ps1`) -
  run under GitHub Copilot CLI as well as Claude Code, from one opt-in installer switch, WITHOUT forking
  either guard script.
- **Context:** `docs/DESIGN.md` R37 and contract `### C2` (sub-decisions C2a-C2f) already PIN the measured
  harness contract - hook location, event casing, per-event block semantics, subagent coverage, the BYOK
  offline path, and the version-drift policy. This story implements what is pinned; it does not re-derive
  it. C2 is stamped MEASURED 2026-09-29 against Copilot CLI 1.0.89 - read it directly rather than retyping
  the facts from memory, and re-measure before trusting it on any later version (C2f).
  **Delivered ahead of this card** by the `dogfood/copilot-pilot` research pilot (commit `64188cc`); the card
  exists so the work is gradeable and closeable through the normal gate, not to schedule new work.
  **No tasks, by design:** S12 has NO entries in `docs/TASKS.md` and needs none - there is nothing left to
  build, so `/taskmap` skipping it (and `doc-stats`' "stories with NO tasks" finding) is expected, not a gap.
- **Behavior:** `install.ps1 -CopilotCli` is ADDITIVE - it leaves the Claude Code wiring untouched and also
  writes `%USERPROFILE%\.copilot\hooks\dad.json`, so one machine runs both harnesses. The Stop hook goes
  through a thin adapter, `dad-guard-copilot.ps1`, because Copilot IGNORES exit code 2 and discards stdout
  with it (C2c): `dad-guard.ps1`'s existing JSON+exit-2 `Block()` therefore LOOKS correct and silently does
  nothing. The adapter re-runs the unmodified guard and re-emits its verdict with exit 0. `dad-loopguard.ps1`
  is wired UNCHANGED - Copilot honors exit 2 for tool calls, and its PascalCase payload is already the
  snake_case shape that guard parses. `uninstall.ps1 -CopilotDir` removes the hook file (sandbox-testable,
  and it leaves a same-named file that is not ours alone). `dad-doctor` reports the harness, the wiring, a
  stale kit path, and version drift.
- **Data / interfaces:** `dad-guard-copilot.ps1` + `.cmd`, `copilot-hooks.json` (the template carrying the
  dev-path placeholder), `install.ps1` (step 9 + `$CopilotMeasuredVersion`), `uninstall.ps1` (`-CopilotDir`),
  `dad-doctor.ps1` (the R37 section), `test-kit.ps1` (4 cases). `dad-guard.ps1` and `dad-loopguard.ps1` are
  NOT modified - that is the point of C2's no-fork invariant.
- **Dependencies:** none (R37 is `[x]` and contract C2 is MEASURED in `docs/DESIGN.md`).
- **Acceptance (testable):**
  - [x] AC1: the installed hooks file matches the only shape Copilot actually loads - user-level path,
    `version: 1`, `bash`/`powershell` keys, PascalCase events registered EXACTLY ONCE, Stop routed through
    the adapter. Covered by `test-kit.ps1` "copilot-hooks.json is the shape Copilot CLI actually loads".
  - [x] AC2: the adapter converts a dad-guard BLOCK into Copilot's JSON+exit-0 contract, allows silently,
    synthesizes a decision if the guard blocked without parsable JSON, and FAILS OPEN when `dad-guard.ps1`
    is absent. Covered by "dad-guard-copilot converts a BLOCK into Copilot's JSON+exit-0 contract".
  - [x] AC3: `uninstall.ps1` removes the hook file against a sandbox and leaves a foreign `dad.json` alone.
    Covered by "uninstall removes the Copilot CLI hook file (sandboxed)".
  - [x] AC4: the measured version cannot drift between C2's stamp and `install.ps1`; `dad-doctor` reads that
    constant rather than duplicating it; neither guard gains a runtime version self-check (C2f).
    Covered by "the measured Copilot version cannot drift between DESIGN's C2 and install.ps1 (C2f)".
  - [x] AC5: end-to-end against LIVE Copilot CLI, not a mock - the Stop guard blocked a real session (the
    model then attempted `dad-guard.ps1 -Ack`, a remediation step named only inside the block message), and
    the loop guard denied a 4th identical SUBAGENT tool call, verified by counting side effects on disk
    (3 lines written for 4 attempts) rather than trusting the agent's self-report.
  - [ ] AC6: `install.cmd -CopilotCli` has been run live on a real machine. DEFERRED per R35(b) - the
    installer mutates state OUTSIDE this project (npm global install, USER PATH, `%USERPROFILE%`) and needs
    explicit human consent before a live run. Step 9's logic was instead verified by its `test-kit.ps1` case
    plus a faithful replay of its exact JSON transformation during the end-to-end test. Same deferral shape
    as S7's AC3; run `install.cmd -CopilotCli` before relying on the Copilot gates on this machine.
- **Dev note (real machine state, per S4/R35):** verification wrote to `%USERPROFILE%\.copilot\` (a hooks
  file and three probe agents) and scaffolded a throwaway project outside the kit. Both were removed
  afterwards and `~/.copilot/` was confirmed returned to stock. Verification mode: **live-sandboxed** for
  AC1-AC5; **deferred, not code-review-only** for AC6 (see above).

### Story S13: gates-smoke proves the LOG is wired, not just the gate   (R38)   <!-- Status: DONE closed:close-unit -->
- **Goal:** `dad gates-smoke` gains a FOURTH assertion - after provoking each gate in its own throwaway
  fixture, it asserts that a matching `"decision":"block"` line actually landed in that fixture's
  `grades/gates-log.jsonl` - and `dad-doctor` gains a NEW report of a project's log (size, line count,
  newest-entry age - C3d/C3f).
- **Context:** S8 proves each gate FIRES; S9 gives each gate a log to write to. Neither proves the WRITER
  WIRING between them. That is the one thing that can still fail silently: if a writer never gets the data
  it needs to resolve the project (C3f's worked case - `dad-loopguard.ps1` has never read `cwd`, and a
  writer that skips the append on an empty `cwd` simply never logs), the gate still intercepts, every test
  still passes, and the log still looks clean. Under R38 a gate that cannot be SHOWN to have fired is not a
  gate, so the proof has to be an active assertion, not the absence of an error. This is its OWN unit
  because C3f pins it as new scope against a story that is already DONE/closed: S8 is not reopened and its
  acceptance criteria are not edited after the fact.
- **Behavior:**
  - For each gate `gates-smoke` provokes in its throwaway fixture, read that fixture's
    `grades/gates-log.jsonl` afterwards and require a matching `"decision":"block"` line for that gate.
  - A gate that INTERCEPTED but did NOT log reports `SILENT-FAIL "<gate>-log"` and exits non-zero -
    exactly the same shape as the three existing gate assertions.
  - A gate already reported as SKIP stays a SKIP (never a false pass), and the runtime writers stay silent
    and fail-open: nothing here makes a writer block, warn, or self-check mid-turn.
  - `dad-doctor` gets a NEW gate-log report (T13.2; it has no gate-log code today): the log's size, line
    count (C3d) and newest-entry AGE (C3f).
- **Data / interfaces:** `gates-smoke` (S8's command), each fixture's `grades/gates-log.jsonl` (S9's
  format), `dad-doctor.ps1` (the new C3d/C3f gate-log report, added here), `test-kit.ps1` (new `Test-Case`).
  No gate script's verdict or exit code changes - C3's invariant (i).
- **Dependencies:** **S9** (the log and its line format must exist before smoke can assert a line landed in
  it). S8 is a PREDECESSOR, not a dependency to reopen - its command is extended, its card stays closed.
- **Acceptance (testable):**
  - [ ] AC1: a fixture where a gate fires AND logs is reported as intercepted-and-logged; `gates-smoke`
    exits 0.
  - [ ] AC2: a fixture where a gate fires but its line is MISSING from `grades/gates-log.jsonl` prints
    `SILENT-FAIL "<gate>-log"` (naming the gate) and exits non-zero.
  - [ ] AC3: the assertion matches on the gate name AND `"decision":"block"` - an `allow` line, or a block
    line from a DIFFERENT gate, does not satisfy it.
  - [ ] AC4: `dad-doctor` prints a project's log size, line count and newest-entry age (the new report),
    and handles a project with no log at all without erroring.
  - [ ] AC5: the full validation gate (`test-kit.ps1`) passes, with new `Test-Case`s covering AC2 and AC3
    against sandbox fixtures (a fired-but-unlogged gate must be manufacturable in the test, not simulated
    by editing the assertion).
- **Dev notes:** ORDERING CONSTRAINT - S13 depends on S9 and must not be started before it; the log has to
  exist, with a settled line shape, before smoke can assert a line landed in it. Cite **C3f** in
  `docs/DESIGN.md` (read it directly) for the pinned split: runtime stays silent and fail-open, proof moves
  to smoke/setup time. C3f also records a PREREQUISITE MEASUREMENT that blocks S9's loop-guard writer
  (whether the real `PreToolUse` payload carries `cwd`) - if that measurement forces a fallback, that is a
  NEW `/design` decision, not something to settle inside this story.

### Story S14: [SPIKE] Measure Copilot CLI's MCP, agent/skill and hook-payload surfaces   (R39)   <!-- Status: DONE closed:close-unit -->
- **Type:** Measurement spike - no kit code changes. Its output is a MEASURED-FACTS RECORD that `/design`
  turns into contract C5. **C5 stays UNPINNED until a human runs that `/design` step**; no parity story is
  written before then (R39a).
- **Goal:** Settle, against the installed Copilot CLI binary and with its version stamped, the three
  unknowns R39(a) names, so parity stories can be written against facts instead of hypotheses.
- **Context:** R37 admitted Copilot CLI for the two guards only. Under Copilot today `copilot mcp list`
  shows only the built-in GitHub server even though `copilot mcp --help` documents a workspace `.mcp.json`
  (or `.github/mcp.json`) source, the kit's commands and agents install to `%USERPROFILE%\.claude\` only,
  and the R38b gate-log writers were measured against Claude Code's payload alone (T9.5). Vendor docs and
  `--help` text are a starting hypothesis, not a source of truth (R37c). C2 (R37's contract) was measured
  against Copilot CLI 1.0.89 - stamp the version actually measured here and say if it differs.
- **Behavior:** Produce a record (a table per question, same style as C2/T9.5's measured tables) answering:
  1. **MCP:** why this repo's `.mcp.json` does not surface `local-tools` in `copilot mcp list` (schema or
     key names, a trust/approval step, a `type` field, `env` handling), and what configuration DOES make
     the server load and answer a tool call - at user level (`~/.copilot/mcp-config.json`) and at
     workspace level. Record whether a per-project docs path can be supplied without putting a machine
     path in a committed file (R39c).
  2. **Agents and skills:** where Copilot loads custom agents from and in what file format; whether the
     kit's `global\agents\*.md` (frontmatter `name`/`description`/`tools`) load as-is, need a transform, or
     cannot load; whether `global\commands\*.md` can be served as skills (Copilot discovers skills from
     `.claude/skills/`, `.agents/skills/`, `.github/skills/` and `~/.copilot/skills/`) and whether a skill
     can orchestrate subagents the way `/build` does. Record what has NO equivalent.
  3. **Hook payloads:** the real `PreToolUse` and Stop payloads' `cwd` and `session_id` fields (present,
     value shape, and behaviour after an in-session `cd` / launch from a subdirectory), captured from the
     live binary with a temporary hook and then removed - never a hand-written fixture.
- **Data / interfaces:** None in the kit. The record lives in this story's Dev notes (or a pointed-to
  `_tmp/`-free location the human names); nothing is written into DESIGN by this story.
- **Dependencies:** R37 / contract C2 (the measured baseline); R39 (the requirement). No dependency on S9-S13.
- **Acceptance (testable, "record produced and stamped" - not code-tested):**
  - [ ] AC1: the record states the exact `copilot --version` and OS it was measured on.
  - [ ] AC2: question 1 ends in a reproducible command or config that makes `local-tools` appear in
    `copilot mcp list` and answer one tool call, OR states plainly that no such route exists.
  - [ ] AC3: question 2 ends in a per-artifact verdict (loads as-is / needs transform / cannot load) for the
    agents and for the commands, and names anything with no Copilot equivalent.
  - [ ] AC4: question 3 shows a verbatim captured payload (secrets redacted) and states whether `cwd` and
    `session_id` are present, with the loop-guard/dad-guard gate-log writers' dependence on them noted.
  - [ ] AC5: every real-machine change made to take the measurements under `%USERPROFILE%\.copilot\` is
    reverted and confirmed back to stock (R35), and the final line names which verdicts feed C5.
- **Dev notes:** ORDERING - this story blocks every other R39 story; the next `/stories` pass writes the
  parity stories (MCP wiring, agent/skill delivery, gate-log under Copilot, install/uninstall symmetry)
  only AFTER C5 is pinned via `/design`, and only for what was measured to be possible. Sharded into ONE
  task, T14.1 (2026-09-29, at the human's request, so `/build` can reach it): a single human-attended
  measurement like T9.5, not a decomposition. Consent: measuring
  writes to `%USERPROFILE%\.copilot\` (R35b) - use the least-invasive route (`--additional-mcp-config`,
  a scratch project dir) and back out every change.

### Story S15: doc-stats' root-junk check must not flag the kit's own scripts   (R24)   <!-- Status: DONE closed:close-unit -->
- **Goal:** `doc-stats -Findings`' `[hygiene]` ad-hoc-file check (and `dad tidy -Fix`, which acts on it) stops
  treating the kit's own `dad-*.ps1` / `dad-*.cmd` scripts as stray summary files.
- **Context:** S10 shipped `dad-run-summary.ps1` and `dad-run-summary.cmd`. `Get-ProjectJunk` (doc-stats.ps1,
  the `$rootJunk` block under "PROJECT-ROOT JUNK") matches names containing "summary", so on THIS repo
  `doc-stats -Findings` now prints `[hygiene] 2 ad-hoc status/summary file(s) at the project root ...
  dad-run-summary.cmd, dad-run-summary.ps1`, and the finding's own remedy, `dad tidy -Fix`, would act on
  legitimate kit scripts. The S10 hygiene pass reported "no stray files" and missed it - a computed check
  gave the wrong answer and an agent repeated it (S11 Decision, item 2). This is a false positive in a
  computed gate, so the fix is a code fix plus a `Test-Case`, per CLAUDE.md ("add a Test-Case for any bug").
- **Behavior:** files that ARE the kit (a `dad-*.ps1`/`dad-*.cmd` script, or any file listed as tracked kit
  content in the kit's own repo root) are never reported as stray; the real junk classes still are
  (IMPLEMENTATION_SUMMARY.md, STORY_S2_COMPLETE.md, completed_tasks.txt, msbuild.binlog, extra .sln/.slnx,
  path-mangled directories). Decide the narrowest rule that holds (for example: an allow-list of the kit's
  own script prefix, or "only flag when the file is untracked or not a script") and state it in the code.
- **Data / interfaces:** `doc-stats.ps1` (`Get-ProjectJunk`), `tidy` if it shares the helper,
  `test-kit.ps1` (new `Test-Case`).
- **Dependencies:** none.
- **Acceptance (testable):**
  - [ ] AC1: a fixture root holding `dad-run-summary.ps1` and `dad-run-summary.cmd` yields NO `[hygiene]`
    ad-hoc finding, and `dad tidy` (dry run) lists nothing to remove for them.
  - [ ] AC2: the existing junk-class fixture (IMPLEMENTATION_SUMMARY.md, STORY_S2_COMPLETE.md,
    completed_tasks.txt, ...) is STILL flagged - the fix narrows the pattern, it does not disable it.
  - [ ] AC3: `dad doc-stats -Findings` on this repo no longer prints the `[hygiene]` line; the full
    validation gate (`test-kit.ps1`) prints `0 failed`.
- **Dev notes:** the same mistake is possible for any future kit script with "status"/"summary"/"notes" in
  its name - prefer a rule that survives new kit scripts over adding names one at a time.

### Story S16: [SPIKE] Does current Claude Code still run the kit's local models?   (R1, R40)   <!-- Status: DONE closed:close-unit -->
- **Type:** Measurement spike - no kit code changes; its output is a measured record and, if the answer is
  "broken", a proposal for `/design` (a contract amendment or a new story), not a fix made here.
- **Goal:** Settle, against the installed Claude Code and its version stamped, whether the kit's local
  Ollama path (R1: `-cc` model aliases from `models.json`, `use-model`, `ANTHROPIC_MODEL`) still works, and
  why a headless run on 2.1.285 failed.
- **Context:** T10.6 tried a fresh local measurement and Claude Code 2.1.285 rejected
  `--model qwen3-14b-cc` ("isn't described by this version's model catalog") and overrode the
  `ANTHROPIC_MODEL` env var. Older transcripts (2.1.191) show local `-cc` models working. It is unknown
  whether INTERACTIVE use is affected, whether a config key (`modelOverrides` / `modelPicker`, per the
  error text) restores it, and which version introduced the change. This bears on the project's thesis
  (offline by default, R1) and on R40's rule that "latest" must not silently break it.
- **Behavior:** produce a record covering: (1) the exact `claude --version`; (2) what interactive and
  headless `claude` do with a `-cc` alias selected via `use-model`, the env var, `--model` and `/model`;
  (3) the smallest configuration that makes a local model load and answer one prompt, if one exists
  (where it lives - user or project settings, and whether the kit's installer could write it); (4) the
  newest version that still works without configuration, if known; (5) a recommendation for `/design`.
  Scratch runs stay under `_tmp/`; change no global model configuration without consent (R35).
- **Data / interfaces:** none in the kit; the record lives in this story's Dev notes.
- **Dependencies:** none. Feeds Story S17 (R40's smoke check needs to know what "local model resolves"
  means) and any later contract amendment.
- **Acceptance (testable, "record produced and stamped" - not code-tested):**
  - [ ] AC1: the record states `claude --version` and the OS.
  - [ ] AC2: it states plainly whether a local `-cc` model can answer a prompt, interactively and
    headless, and by what exact command or config - or that no route exists on this version.
  - [ ] AC3: any real-machine change made to take the measurement is reverted and confirmed (R35).
- **Dev notes:** ORDERING - do this before Story S17's smoke check is finalized; if the record says local
  is broken on current Claude Code, R40's post-update check must catch exactly that.
  RECORD: lives in grades/S16_GRADE.md (Measured-facts record).

### Story S17: Install reports harness versions and asks before updating   (R40)   <!-- Status: DONE closed:close-unit -->
- **Goal:** each `install.cmd` run prints, for Claude Code and (when present) Copilot CLI, installed vs
  latest vs measured-against versions, asks before updating, warns loudly when the version is newer than the
  contracts were measured against, and runs a smoke check after any update - replacing today's silent
  unconditional `npm install -g @anthropic-ai/claude-code`.
- **Context:** `docs/DESIGN.md` R40 pins the behaviour, including its worked example; read it directly. The
  human chose: check-report-ask (not auto-update), warn-and-continue on drift (not block), and Copilot
  updated only when `copilot` is on PATH and never installed by a default run (`-CopilotCli` stays the
  opt-in). The current code is install.ps1 step 3 (unconditional npm install) and the Copilot version block
  (`$CopilotMeasuredVersion`, C2f). `install.cmd` mutates real machine state (npm global, PATH), so live
  runs need explicit consent (R35b); tests use sandboxes and stubs.
- **Behavior:**
  - Latest version comes from the package registry (`npm view <pkg> version`); an unreachable registry
    prints `latest: unknown (registry unreachable)` and never fails the install.
  - Installed < latest -> ask `update now? [y/N]`; `N` (default) leaves the machine untouched and the
    install continues; `-Yes` is the explicit non-interactive consent flag.
  - No Claude Code installed -> offer the install (first-time). Existing install -> never overwritten
    without the question. Copilot CLI: only if on PATH (or `-CopilotCli`).
  - Installed newer than measured -> print `[harness] ... (newer than measured X) - re-check: hooks/payload
    (C2, T9.5), usage fields (C4a), local model catalog` (warn, never block); `dad-doctor` prints the same.
  - After an update: smoke check (`dad gates-smoke`; the configured local model alias still resolves - per
    Story S16's finding) and, on failure, print the previous version and the exact command to return to it.
    Never auto-roll-back; never lower a security setting to pass a check.
  - A version stamp for Claude Code lives in ONE constant in `install.ps1`, tied to the C4a stamp by a
    `test-kit.ps1` case (the C2f/C4a drift device).
- **Data / interfaces:** `install.ps1` (step 3 + a new harness-versions section), `dad-doctor.ps1`,
  `test-kit.ps1`, docs. No gate script's behaviour changes.
- **Dependencies:** Story S16 (what "local model resolves" means); R40.
- **Acceptance (testable):**
  - [ ] AC1: with stubbed `claude`/`npm`/`copilot` on a sandbox PATH, a run prints the three version columns
    for each present CLI.
  - [ ] AC2: with installed < latest and input `N` (or no answer), nothing is installed and the install
    continues; with `-Yes` or `y`, the update command runs exactly once.
  - [ ] AC3: an unreachable registry prints `latest: unknown` and the install still completes.
  - [ ] AC4: an installed version newer than measured prints the warning naming what to re-check, exits 0.
  - [ ] AC5: `copilot` absent and no `-CopilotCli` -> one skipped line, no install attempt.
  - [ ] AC6: a failing post-update smoke check prints the previous version and the return command, and the
    script does NOT roll back or change any security setting.
  - [ ] AC7: the full validation gate passes; the Claude Code stamp constant and the C4a stamp cannot drift.

### Story S18: Verifier claims are computed or cross-checked, not taken on report   (R32, R24)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the failure class S11's decision named - a same-session verifier's unreliable self-report - is
  closed by computed checks, so the kit no longer depends on an agent's word for what a script can settle.
- **Context:** S11 (Decision, 2026-09-30) kept same-session subagents (Option A) because the observed
  failures were not runaway loops but wrong or shallow reports: a grade card that admitted it never read the
  test bodies and doubted a line that exists, and a hygiene pass that reported a clean root while
  `doc-stats` flagged two files. R24's rule is "never accept an assertion a script can settle"; this story
  applies it to grade cards and hygiene reports.
- **Behavior:**
  - The grade-card gate in `/build` (and `close-unit -RequireGrade`) also checks, mechanically, that the
    card cites at least one TEST name or `test-kit.ps1` line range for the story, and that every
    `file:line` it cites resolves to an existing file with at least that many lines. A card that cites
    nothing checkable FAILS the gate (today: size and three headings only).
  - After hygiene-agent reports, `/build` re-runs `dad doc-stats -Findings` and the suite and compares:
    a clean claim with a `[hygiene]`/`[integrity]` finding present is relayed as CONTRADICTED and blocks the
    close until resolved.
  - Grading prompts stay neutral: the orchestrator passes the story and its evidence pointers, not its own
    list of suspected defects (recorded as a convention in `build.md`).
- **Data / interfaces:** `close-unit.ps1` (`-RequireGrade` check), `global\commands\build.md` (gate text and
  the neutral-prompt convention), `test-kit.ps1`. Re-run `install.cmd` after editing global commands.
- **Dependencies:** none (Story S15 fixes the false positive this check would otherwise inherit).
- **Acceptance (testable):**
  - [ ] AC1: a stub-with-headings card citing no test or file:line FAILS the `-RequireGrade` gate; a card
    citing a real test name and resolvable file:line passes.
  - [ ] AC2: a card citing `file.ps1:99999` (beyond EOF) or a missing file FAILS.
  - [ ] AC3: `build.md` instructs the re-check of `doc-stats -Findings` after hygiene and names a
    CONTRADICTED report as blocking; a prompt-content `Test-Case` proves the text landed.
  - [ ] AC4: the full validation gate passes and existing grade cards still pass (or are listed as needing a
    one-line backfill - decide and state which).
- **Dev notes:** keep the check cheap and deterministic; it must not judge quality, only that the card
  points at things a script can verify.

### Story S19: A stale or empty LOCALTOOLS_DOCS_DIR must not hide the project's real docs   (R24)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a `LOCALTOOLS_DOCS_DIR` override in `.mcp.json` is honoured only when that folder actually holds
  the project's docs; otherwise the kit scripts fall back to `<project>\docs` and say so, so a computed
  state check never reports an empty project because it read the wrong folder.
- **Context:** observed 2026-09-30. `doc-stats.ps1` (~lines 98-104) replaces `$docs` with `.mcp.json`'s
  `LOCALTOOLS_DOCS_DIR` whenever that path merely EXISTS. The kit's dev-path placeholder
  `C:\Projects\Claude\MCP\DAD-kit\docs` had an empty folder (with an empty `.index`) created by the
  local-tools MCP server on reconnect; `doc-stats` then reported "no design doc, 0/0 stories, 0/0 tasks" for a
  LOCKED 12/18-story project. That broke `/build` Gate 3, and the STATUS reindex pointed at the same empty
  folder. A computed check gave a confidently wrong answer (R24: state findings are computed, and must be
  computed from the right place). Only `Test-Path` was asked; "exists" is not "is the project's docs".
- **Behavior:**
  - ONE shared rule (a small helper, dot-sourced or otherwise reused, not per-script variants): an override
    dir counts only if it contains `DESIGN.md` or `TEDD.md` or `STORIES.md`.
  - Override fails the rule (missing, empty, or no project docs) -> use `<project>\docs` and print ONE
    visible line `WARN: ignoring LOCALTOOLS_DOCS_DIR <path> (no DESIGN/TEDD/STORIES there); using <project>\docs`.
  - Override passes the rule -> honoured exactly as today, no warning.
  - Apply the rule to every kit script that reads this key the same way: check `doc-stats.ps1`,
    `docs-find.ps1`, `close-unit.ps1`, `dad-doctor.ps1`, and `corpus.ps1` (which deliberately points at a
    research corpus - confirm whether the rule fits before touching it). Fix those with the same flaw.
- **Data / interfaces:** `doc-stats.ps1`, plus whichever of the scripts above share the flaw; the shared
  helper; `test-kit.ps1`. NOT changed: the placeholder in `.mcp.json` (CLAUDE.md convention), and the MCP
  server still creates its docs folder (no C# change).
- **Dependencies:** none.
- **Acceptance (testable):**
  - [ ] AC1: a fixture whose `.mcp.json` override points at an existing EMPTY dir makes `doc-stats` read the
    project's own docs (correct design/story/task counts) and print the WARN line naming the ignored path.
  - [ ] AC2: an override dir that holds real docs (for example a `STORIES.md`) is still honoured, with no
    WARN.
  - [ ] AC3: a `test-kit.ps1` `Test-Case` covers both on fixtures (and each other script fixed gets its
    case or shares the helper's).
  - [ ] AC4: the full validation gate (`test-kit.ps1`) prints `0 failed`.
- **Dev notes:** an existing test (docs-find fallback when the configured dir does not exist, test-kit ~line
  1917) covers only the "missing" case; extend the same rule rather than adding a second one. The
  `$env:LOCALTOOLS_DOCS_DIR` set by `corpus.ps1` for a research corpus is a legitimate non-project dir - do
  not break it.

### Story S20: The local-tools MCP server must not index an empty placeholder docs dir either   (R24)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the C# server applies S19's docs-dir rule to its PRIMARY root, so `index_datasheets` and
  `search_datasheets` never silently run against an empty placeholder folder.
- **Context:** observed 2026-09-30 during `/audit`. S19 added the shared `Resolve-DocsDir` rule
  (`docs-dir.ps1`) for the kit SCRIPTS only. `local-tools/Rag.cs` `BuildRoots()` (~line 49) still takes
  `LOCALTOOLS_DOCS_DIR` as-is, and `IndexDir`/`WebDir` derive from `BuildRoots()[0]`. The kit repo's own
  `.mcp.json` must keep the dev-path placeholder `C:\Projects\Claude\MCP\DAD-kit\docs` (test-kit.ps1 ~735
  asserts it), so in the kit repo `index_datasheets` reported "No documents" and `search_datasheets` searched
  nothing. Worked around with a local-scope `claude mcp add -s local` override (not in the repo).
- **Behavior:**
  - Predicate: a dir counts only if it contains `DESIGN.md` or `TEDD.md` or `STORIES.md` or `CORPUS.md`
    (`CORPUS.md` marks a `/corpus` folder, see `corpus.ps1 new`). This extends S19's predicate for the
    SERVER only; `docs-dir.ps1` is unchanged.
  - Scope: the rule applies ONLY when the primary root comes from the `LOCALTOOLS_DOCS_DIR` env var (MCP
    server start, or a CLI mode run with no path arg, e.g. `corpus.ps1`'s `--search`, which sets the env
    var to a corpus folder - safe via `CORPUS.md`). A path given EXPLICITLY as a CLI arg (`--reindex <dir>`,
    `--ingest <url> <dir>`, `--corpus <dir>`) is used as-is - no check, no warning.
  - Primary root fails the predicate AND `<cwd>\docs` passes -> `<cwd>\docs` becomes primary, and ONE line
    `WARN: ignoring LOCALTOOLS_DOCS_DIR <path> (no DESIGN/TEDD/STORIES/CORPUS there); using <cwd>\docs` goes to
    STDERR (never stdout - stdout is the MCP protocol channel).
  - Primary passes -> honoured as today, no warning. Primary fails and `<cwd>\docs` also fails -> keep the
    primary as today, no crash.
  - Additional `;` roots are unchanged. No env var set -> the existing datasheets fallback is unchanged.
  - No `.index` (or `web`) folder is created under a rejected override (that empty-folder creation caused
    S19's original incident).
- **Data / interfaces:** `local-tools/Rag.cs` (`BuildRoots`, `IndexDir`/`WebDir` init, `CreateDirectory`
  calls ~371-372), `local-tools/Program.cs` CLI entry points (`--corpus` ~line 50, `--reindex`, `--ingest`),
  `test-kit.ps1`. Not changed: the `.mcp.json` placeholder (CLAUDE.md convention). Re-run `install.cmd`.
- **Dependencies:** Story S19 (the rule being mirrored).
- **Acceptance (testable in `test-kit.ps1` Test-Cases via `local-tools.exe --corpus` with NO path arg +
  `LOCALTOOLS_DOCS_DIR` + a working directory, so the rule is exercised; needs no Ollama):**
  - [ ] AC1: placeholder primary + cwd with `docs\DESIGN.md` -> the cwd docs are the listed primary and
    stderr carries the WARN line; stdout carries no WARN.
  - [ ] AC2: a valid override holding `DESIGN.md` -> honoured, no warning.
  - [ ] AC3: override invalid and cwd has no `docs` -> behaves as today (keeps the primary), exit 0, no crash.
  - [ ] AC4: no `.index` folder is created under a rejected override.
  - [ ] AC5: with a multi-root `;` value, the secondary roots are still listed by `--corpus`.
  - [ ] AC6: `dotnet build` and the full `test-kit.ps1` pass with `0 failed`.
  - [ ] AC7: an env-var primary holding only `CORPUS.md` (cwd has `docs\DESIGN.md`) -> honoured, no warning.
  - [ ] AC8: `--corpus <dir>` with an explicit path arg and no marker -> used as-is, no warning, even when
    `<cwd>\docs` is valid.
- **Dev notes:** DECIDED 2026-09-30 (human): predicate adds `CORPUS.md` (server only; `docs-dir.ps1`
  unchanged); explicit CLI path args (`--reindex <dir>`, `--ingest <url> <dir>`, `--corpus <dir>`) bypass
  the rule; it applies only to an env-var-sourced primary. Note `Program.cs` currently passes explicit args
  by SETTING `LOCALTOOLS_DOCS_DIR` (lines ~11, 27, 55), so the server must carry an "explicit" flag rather
  than infer it from the env var.

### Story S21: A skipped test-kit case must be COUNTED as skipped, never as a pass   (R24)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a `test-kit.ps1` case that runs nothing reports SKIP with a reason and is counted separately, so
  the pass count means "ran and passed" and a missing build artifact on a full run is a failure.
- **Context:** observed 2026-09-30 in S20's QA and grade (`grades/S20_GRADE.md`). Several cases begin with
  `if ($SkipBuild) { return }` or `if (-not (Test-Path $exe)) { return }` (e.g. the S20 case ~test-kit.ps1
  2846-2848, the S19 case, the multi-root corpus case ~2813, ~4466). An early return inside `Test-Case`
  prints PASS, so `-SkipBuild` reports e.g. "231 passed" where some ran nothing, and a missing exe on a FULL
  run passes silently. close-unit's "zero tests = refuse" rule cannot see it: the count is inflated, not
  zero (R24: a computed gate must count what actually ran).
- **Behavior:**
  - `Test-Case` gains a way for a case to declare a skip with a reason (e.g. a `Skip-Case "<reason>"` helper
    or a returned sentinel). A skipped case prints `SKIP  <name> - <reason>` and is counted separately.
  - The summary line becomes `== N passed, M failed, K skipped ==`.
  - Under a FULL run (no `-SkipBuild`), a case skipping because the built exe is missing is a FAIL, not a
    skip (the build step just ran, so a missing exe is a real defect).
  - Every existing early-return-on-`$SkipBuild`/missing-exe case is converted.
  - close-unit's test-count parser (`close-unit.ps1` ~line 188, `(\d+)\s+passed`) keeps working with the
    new summary, and zero PASSED with some skipped still refuses.
- **Data / interfaces:** `test-kit.ps1` (`Test-Case`, summary line, converted cases), `close-unit.ps1`
  (count parsing, only if needed).
- **Dependencies:** none (S20 is where it was noticed).
- **Acceptance (testable):**
  - [ ] AC1: a `-SkipBuild` run prints SKIP lines for the build-dependent cases and a nonzero skipped count;
    their names no longer appear as PASS.
  - [ ] AC2: a full run reports `0 skipped` on a healthy machine.
  - [ ] AC3: a fixture/self-test where the exe path is absent on a full run FAILS the case.
  - [ ] AC4: a grep finds no remaining `{ return }` early-exit on `$SkipBuild` / exe-missing inside
    `Test-Case` bodies.
  - [ ] AC5: close-unit still parses the totals from the new summary, and refuses a run with 0 passed.
  - [ ] AC6: the full `test-kit.ps1` prints `0 failed`.
- **Dev notes:** keep the skip mechanism one helper, not per-case variants; the reason string is required.

### Story S22: doc-stats flags a contract that is REFERENCED but never PINNED   (R24)   <!-- Status: DONE closed:close-unit -->
- **Goal:** `doc-stats.ps1 -Findings` compares the contract ids the docs REFERENCE against the ids the design
  doc PINS, and WARNs on every reference that resolves to no contract heading.
- **Context:** observed 2026-10-01 in `/audit`. DESIGN.md R39(a) promised "a new contract (C5)" from the S14
  spike; S14 closed DONE with the measurements in its grade card, and C5 was never written into
  `## Contracts`. Nothing caught it for days - only the librarian's prose read did. Today doc-stats has
  `-Contract <id>` (on-demand lookup of one id) and the "LOCKED with an EMPTY Contracts section" finding
  (`doc-stats.ps1` ~237-242), but nothing compares referenced ids with pinned ids. "Does the heading exist"
  is a grep, so it belongs in the script, not in a model's read (R24).
- **Behavior:**
  - Pinned ids = headings matching the EXISTING regex `^#{2,4}\s*(C[0-9]+[A-Za-z0-9-]*)\s*:` in the design
    doc (DESIGN.md or TEDD.md). Reuse it (~line 238); do not write a second one.
  - Referenced ids = tokens matching `\bC[0-9]+[a-z]?(?:-[a-z0-9]+)?\b` (case-sensitive) in the design doc,
    STORIES.md and TASKS.md. It must NOT match `C2PA`, `C#` or `C++`. Grade cards are history and are NOT
    scanned.
  - A reference resolves if its exact id is pinned, OR its parent id (the leading `C<digits>`) is pinned:
    `C4a` -> `C4`, `C3-b` -> `C3`. Sub-contracts are often referenced before or without their own heading.
  - Gated on the design having a `## Contracts` section (the same gate as the empty-Contracts finding), so a
    design that deliberately has none stays silent. Fires in DRAFT and LOCKED alike (in DRAFT it is a to-do
    list; in LOCKED it is a contract gap).
  - Finding (WARN, tag `[design]`): `[design] N contract id(s) are REFERENCED but never PINNED in <design>:
    C5 (DESIGN.md:472, STORIES.md:613) ... - pin them via /design (unlock -> architect-agent -> relock), or
    fix the reference.` At most the first location per file per id; the id list is capped at 8.
  - Silent when every reference resolves.
- **Data / interfaces:** `doc-stats.ps1` (`-Findings` block), `test-kit.ps1` (new `Test-Case`, sandbox
  fixtures in the style of the doc-stats cases, e.g. the Build-order dangling-id case ~test-kit.ps1:4110).
  Not changed: `-Contract <id>`, the empty-Contracts finding, DESIGN.md.
- **Dependencies:** none to build. AC5 (the kit repo silent) needs C5 pinned in DESIGN.md via `/design`.
- **Acceptance (testable):**
  - [ ] AC1: a fixture with `C1` pinned and `C5` referenced in DESIGN and STORIES -> the finding names `C5`
    with both locations (file:line).
  - [ ] AC2: a fixture with `### C4:` pinned, no `#### C4a:` heading, and `C4a` referenced -> silent.
  - [ ] AC3: prose containing `C2PA` and `C#` (and `C++`) -> silent.
  - [ ] AC4: a design with no `## Contracts` section -> silent, even with dangling references.
  - [ ] AC5: the real kit repo, once C5 is pinned -> no dangling-id finding.
  - [ ] AC6: the full `test-kit.ps1` prints `0 failed`.
- **Dev notes:** STORIES.md itself is scanned, so this story's own examples were chosen to resolve in the
  kit (`C4a`, `C3-b` have pinned parents; `C5` is the gap AC5 waits on). The finding is computed state, so
  it goes into the `$f` list like the other `[design]` findings (dad-run-summary counts it).

### Story S23: An acknowledged FOUNDATIONAL security waiver stops the auth-keyword WARN until NEW mentions appear   (R24)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a human-dated confirmation line in the design header silences doc-stats' auth-keyword
  admissibility WARN while the keyword count has not grown, and re-fires it the moment it does.
- **Context:** observed 2026-10-01 in `/audit`. The admissibility check (`doc-stats.ps1` ~271-283) WARNs
  whenever `Security review: NOT-REQUIRED` coexists with `\b(auth|login|password|token|session)\b` in the
  design doc or STORIES.md. On this kit it fires every audit, although the human re-confirmed the waiver on
  2026-09-29 and on 2026-10-01 declared it FOUNDATIONAL (DESIGN header + `## Out of scope` "Handling
  security"). A finding that fires on settled input is noise; silencing it permanently would hide a future
  auth feature. DECIDED (human): acknowledge, and re-fire on growth.
- **Behavior:**
  - New optional design-doc header line, next to `Security review:`:
    `Security waiver confirmed: <YYYY-MM-DD> (human; auth-keyword hits: <N>)`.
  - Count M = the number of matches of the SAME pattern (`$authKw`, case-insensitive) over the design doc
    raw text PLUS STORIES.md raw text, EXCLUDING the design doc's `Security waiver confirmed:` line itself
    (the line this check parses) - a match count, not a presence test. The exclusion is required: that
    line contains `auth`, so counting it would make M = N+1 the moment the printed line is added and
    re-fire forever. The message and the check use this one definition.
  - Honoured only when `Security review:` is NOT-REQUIRED. Under REQUIRED or DONE the line is ignored and
    the existing findings are unchanged.
  - Valid line and M <= N -> no WARN; instead an UNTAGGED line in the `== STATE FACTS ==` block:
    `security waiver: confirmed <YYYY-MM-DD> at <N> auth-keyword hits (now <M>) - not re-raised` (no leading
    `[tag]`, per the Dev-notes decision 2026-10-01). It is NOT a finding: it does not go into `$f` and is
    not counted in dad-run-summary's findings figure.
  - Valid line and M > N -> the existing WARN fires, extended with `- <M-N> new auth-keyword mention(s)
    since the <date> confirmation; re-confirm by updating the line to: Security waiver confirmed: <today>
    (human; auth-keyword hits: <M>)`.
  - No confirmation line -> the existing WARN fires and also prints the exact line to add with the current
    M, so nobody counts by hand.
  - Malformed line (bad date, missing N) -> the WARN fires and says the confirmation line is malformed.
    Never silently honoured.
  - Writing or updating the line is a DESIGN edit: it goes through `/design` (unlock), by the human. Agents
    never write it on their own.
- **Data / interfaces:** `doc-stats.ps1` (`-Findings`, admissibility block), `test-kit.ps1` (new
  `Test-Case`, sandbox fixtures in the style of the doc-stats cases ~test-kit.ps1:4110); possibly
  `dad-run-summary.ps1` (see Dev notes). Not changed: DESIGN.md (the human adds the line via `/design`).
- **Dependencies:** none.
- **Acceptance (testable):**
  - [ ] AC1: fixture NOT-REQUIRED + 3 hits + no confirmation line -> WARN containing `auth-keyword hits: 3`.
  - [ ] AC2: confirmation N=3 and 3 hits (the confirmation line's own `auth` not counted) -> no WARN; the
    untagged `security waiver: confirmed ...` STATE FACTS line is present. Same fixture, the line added
    exactly as AC1's WARN printed it -> still silent.
  - [ ] AC3: confirmation N=3 and 5 hits -> WARN naming 2 new mentions and the re-confirm line with 5.
  - [ ] AC4: malformed confirmation line -> WARN says it is malformed.
  - [ ] AC5: `Security review: REQUIRED` with a confirmation line -> line ignored; the REQUIRED finding is
    unchanged.
  - [ ] AC6: on the AC2 fixture, dad-run-summary's findings figure does not count the untagged
    `security waiver: confirmed ...` STATE FACTS line.
  - [ ] AC7: the full `test-kit.ps1` prints `0 failed`.
- **Dev notes:** doc-stats has no info channel today - only `$f` findings and the STATE FACTS block. And
  `dad-run-summary.ps1:147` counts every line matching `^\s*\[[a-z]+\]`, so a printed `[info] ...` line
  WOULD be counted as a finding. DECIDED 2026-10-01 (orchestrator, conventional default): emit the info
  inside the STATE FACTS block WITHOUT a leading `[tag]` (e.g. `  security waiver: confirmed <date> at <N>
  auth-keyword hits (now <M>) - not re-raised`); dad-run-summary is NOT changed. AC6 holds by that. Note
  this story and the regex itself add keyword hits to STORIES.md, so the kit's N is counted after it lands.

### Story S24: The local-model probe SHOWS the unrecognized_model warning instead of discarding it   (R40)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the post-update local-model probe prints Claude Code's `unrecognized_model` warning as a WARN
  (still a PASS), and a smoke run whose local-model check was skipped never reports an unqualified pass.
- **Context:** `/audit` 2026-10-01 + `/design` C4a OPEN-4, chosen by the human. `harness-versions.ps1`
  `Test-LocalModelResolves` (~line 115) runs `claude -p ... --model <cc> --output-format json` with
  `2>$null`, so Claude Code 2.1.285's `[claude-code:unrecognized_model]` warning (S16 record,
  `grades/S16_GRADE.md`) is silently dropped. That warning carries the hazard: Claude Code assumes a
  200000-token window while Ollama serves 40960. Separately, `Invoke-PostUpdateSmoke` prints
  "local-model check skipped (...)" (~153) and then "smoke check passed" (~164) - an unqualified pass over a
  check that did not run (same principle as S21).
- **Behavior:**
  - The probe captures stderr instead of discarding it. When stderr contains `unrecognized_model`, print
    `[harness] local model <cc>: WARN unrecognized_model (Claude Code assumes a 200000 context window;
    Ollama serves <ctx if known, else 'unknown'>)` and still return PASS (WARN, never FAIL - C4a).
  - Any other stderr content: behaviour unchanged (it does not alter the PASS/FAIL outcome).
  - When the local-model check was SKIPPED, the final line names it, e.g.
    `[harness] <name> smoke check passed (local-model check SKIPPED: <reason>)` - never a bare
    "smoke check passed". A PASS or a non-claude-code harness keeps the existing line.
  - Unchanged: the probe already uses a local -cc model (the `fast` alias) per R40(d); the
    `DAD_SMOKE_LOCALMODEL` test hook; FAIL handling and the rollback hint.
- **Data / interfaces:** `harness-versions.ps1` (`Test-LocalModelResolves`, `Invoke-PostUpdateSmoke`),
  `test-kit.ps1` (new `Test-Case`s using the sandbox/stub style of the harness cases ~test-kit.ps1:1655).
  Not changed: DESIGN.md, settings, models.json.
- **Dependencies:** none (S16 measured the warning; S17 added the probe).
- **Acceptance (testable):**
  - [x] AC1: a stubbed `claude` writing the `unrecognized_model` warning to stderr and valid JSON (non-empty
    result, `modelUsage` keyed by the -cc name) to stdout -> the WARN line is printed and the probe is PASS.
  - [x] AC2: the same stub without the warning -> PASS and no WARN line.
  - [x] AC3: Ollama unreachable -> the probe is SKIP and the final smoke line names the skip and its reason.
  - [x] AC4: the full `test-kit.ps1` prints `0 failed`.
- **Dev notes:** the probe checks Ollama reachability with a live request to localhost:11434 before it calls
  `claude`, so AC1/AC2 need a test seam for reachability (keep it env-only like the existing hooks).
  QUESTION (human): the source of `<ctx>` is not pinned. models.json `numCtx` is 65536 but S16 measured
  40960 served, so the manifest is not a reliable proxy; until decided, print `unknown`. Refs: DESIGN C4a
  (S16 amendment / OPEN-4 decision), R40(d). ANSWERED 2026-10-03 (DESIGN C4a OPEN-4(b)): the shipped code
  and the AC1 test's literal `Ollama serves unknown` are the pre-decision behavior; follow-up tasks T24.5
  (code) and T24.6 (tests) implement the decision and update that test text. S24 stays DONE; AC1-AC4 are
  not reworded or unticked.

### Story S25: The Copilot version drift test checks EVERY measured stamp, not just the first   (R37, R40)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the C2f drift case asserts that EVERY `MEASURED <date> against GitHub Copilot CLI <v>` stamp in
  DESIGN.md equals `$CopilotMeasuredVersion`, so C5's stamp cannot drift silently.
- **Context:** `/design` 2026-10-01 OPEN-3, chosen by the human (DESIGN C5f): ONE constant,
  `$CopilotMeasuredVersion` (defined at `install.ps1:32`), covers both C2 and C5. The current case
  (`test-kit.ps1` ~1562-1578, "the measured Copilot version cannot drift ...") uses `[regex]::Match`, so it
  checks only the FIRST stamp (C2's); a second stamp (C5's) is never compared.
- **Behavior:**
  - The case collects ALL stamps in DESIGN.md with the existing stamp regex (`[regex]::Matches`, not
    `Match`) and asserts each equals `$CopilotMeasuredVersion`.
  - A mismatch FAILS and names the offending stamp's line and both versions (e.g. `DESIGN.md:<line>
    stamped 1.0.89 != 1.0.95`).
  - Zero stamps FAILS (never passes vacuously).
  - Unchanged: reading the constant from `install.ps1`, the dad-doctor read-not-copy assertions.
- **Data / interfaces:** `test-kit.ps1` (the C2f case, plus fixture cases). Not changed: DESIGN.md,
  `install.ps1`, `dad-doctor.ps1`.
- **Dependencies:** none.
- **Acceptance (testable):**
  - [x] AC1: fixture with two stamps both equal to the constant -> pass.
  - [x] AC2: fixture whose SECOND stamp mismatches -> fail, message names that stamp's line.
  - [x] AC3: fixture with zero stamps -> fail.
  - [x] AC4: the real kit repo DESIGN.md -> pass.
  - [x] AC5: the full `test-kit.ps1` prints `0 failed`.
- **Dev notes:** to fixture-test it, factor the stamp check into a small function taking the doc text and the
  constant, called by the real-repo case and the fixture cases. Keep the existing regex (it already ignores
  the `against Claude Code` stamp at C4) and compute the line from the match index. Today the real doc
  holds two Copilot stamps (C2 ~DESIGN.md:682, C5 ~1307). Refs: DESIGN
  C2f, C5f (worked example: C2 bumped to 1.0.95, C5 left at 1.0.89 -> FAIL naming C5's stamp).

### Story S26: upgrade-project refuses to run against a kit checkout   (R15)   <!-- Status: DONE closed:close-unit -->
- **Goal:** `upgrade-project` detects that its target is a DrDad kit checkout and exits without changing
  anything, so the kit repo is never "retrofitted" as if it were a project.
- **Context:** observed 2026-10-01. upgrade-project was run against the kit repo `D:\projects\DrDad`
  itself. Step 0b (`upgrade-project.ps1` ~59-79) repoints `.mcp.json` `command` at `$kit = $PSScriptRoot`'s
  `local-tools.exe` - here the repo build - silently undoing the deliberate CLAUDE.md exception (the kit
  repo's `.mcp.json` runs the INSTALLED copy so a kit chat never file-locks the repo build). The stale
  pointer launched two `local-tools.exe` processes from the repo `bin\`, and the suite's build case failed
  with MSB3026 until they were stopped. It also restamped `.dad-kit-version` and rewrote CLAUDE.md with
  CRLF line endings (step 3 section refresh ~166-227, `WriteAllText` of a CRLF string), which test-kit's
  line-ending check rejects. The kit repo is not a DAD project; it is the kit.
- **Behavior:**
  - Before ANY write, resolve `-ProjectDir`; if it contains `install.ps1` AND `VERSION` AND
    `global\commands\` (the kit's own markers), it is a kit checkout.
  - Detection works whether the script runs from that same folder or from an installed copy elsewhere
    (e.g. `D:\Tools\DrDad` against `D:\projects\DrDad`) - it keys on the TARGET, not `$PSScriptRoot`.
  - On a kit checkout: print ONE line - `<dir> is a DrDad kit checkout, not a project - upgrade-project
    does not retrofit the kit; use install.cmd to deploy it` - change NOTHING (no `.mcp.json`, CLAUDE.md,
    `docs/`, `.gitignore`, git, version stamp), and exit 2 so a script caller notices.
  - Normal projects (no kit markers) are unaffected.
- **Data / interfaces:** `upgrade-project.ps1` (an early guard before step 0b); `test-kit.ps1` (fixture
  cases). Exit code 2 = refused, kit checkout. Not changed: DESIGN.md, `install.ps1`.
- **Dependencies:** none.
- **Acceptance (testable):**
  - [x] AC1: sandbox with the three kit markers + a CLAUDE.md + `.mcp.json` -> exit 2, the message, and
    every file byte-identical afterwards (hash before/after).
  - [x] AC2: same result when upgrade-project is invoked from a different directory than the target
    (installed-copy case).
  - [x] AC3: a normal sandbox project (CLAUDE.md, no kit markers) still upgrades as before (existing
    upgrade-project test cases keep passing).
  - [x] AC4: the suite does NOT run it against the real kit repo (`D:\projects\DrDad`) - fixtures only.
  - [x] AC5: the full `test-kit.ps1` prints `0 failed`.
- **Dev notes:** put the guard first, before any step that touches the filesystem or git, so "changes
  NOTHING" holds by construction. All three markers are required (one alone is too weak a signal for a
  user project). The CRLF rewrite of CLAUDE.md in step 3 is a separate defect for normal projects too; it
  is out of scope here - ANSWERED 2026-10-03: filed as Story S27 (DONE). Refs: DESIGN R15.

### Story S27: upgrade-project writes the files it refreshes with the project's line endings, not CRLF   (R15)   <!-- Status: DONE closed:close-unit -->
- **Goal:** an upgrade changes only the content it means to change; each file it rewrites keeps the line
  endings the project already uses, so an upgrade never shows up as a whole-file line-ending diff.
- **Context:** observed 2026-10-01 (S26 Dev notes open question; human-approved as a story 2026-10-01).
  `upgrade-project.ps1` step 3 CLAUDE.md section refresh (~181-242) joins its lines with "`r`n" and writes
  them with `WriteAllText`; the version stamp write (~244) hardcodes "`r`n"; the step 0b `.mcp.json`
  repoint (~89) writes `ConvertTo-Json` output, which is CRLF on Windows PowerShell. In a project whose
  `.gitattributes` sets `eol=lf`, every upgrade turns CLAUDE.md into a whole-file CRLF diff (content
  unchanged) and can trip a line-ending check; on the kit repo the same rewrite failed test-kit's
  line-ending case. Note: `templates\_common` ships no `.gitattributes` today (the kit repo has its own),
  so most scaffolded projects declare no `eol` - the LF default below covers them.
- **Behavior:**
  - For each file upgrade-project rewrites (CLAUDE.md, `.mcp.json`, `.dad-kit-version`): if it already
    exists, detect LF vs CRLF from its current content and write the new text with that same ending,
    uniformly (no mixed endings).
  - A file created fresh follows the project's `.gitattributes` `eol` if one is declared for it, else LF.
  - The `.gitignore` writes in step 2 follow the same rule: an existing `.gitignore` keeps its ending and
    each appended block uses it uniformly (the user's existing lines are never rewritten); a fresh
    `.gitignore` follows `.gitattributes` `eol`, else LF.
  - Appended `.gitignore` entries start on their own line: when an existing non-empty `.gitignore` does
    not end with a newline, one line break in the file's own ending is written first (T27.5). A file that
    already ends with a newline, or an empty one, gets no separator.
  - A file that already mixes LF and CRLF is treated as CRLF when it contains any CRLF (human decision
    2026-10-03, rule kept). A rewritten file comes out uniformly CRLF; in `.gitignore` only the appended
    block is uniform.
  - An existing file with no newline at all is handled by the fresh-file rule (`.gitattributes` `eol`,
    else LF).
  - Content is otherwise unchanged (same sections refreshed, same JSON, same stamp value, same
    `.gitignore` entries in the same order).
  - Only these writes change: the step 0b `.mcp.json` repoint, the step 2 `.gitignore` writes, the step 3
    CLAUDE.md refresh and the version stamp. No other step changes; the S26 kit-checkout guard stays first.
- **Data / interfaces:** `upgrade-project.ps1` (line-ending helpers `Get-ProjectEol` and `ConvertTo-Eol`,
  used by the CLAUDE.md, `.mcp.json`, `.dad-kit-version` and `.gitignore` writes; `Get-GitignoreLead` for
  the `.gitignore` appends); `test-kit.ps1` (fixture cases). Not changed: DESIGN.md, `new-project.ps1`,
  templates.
- **Dependencies:** S26 (same script; its guard stays first).
- **Acceptance (testable):**
  - [x] AC1: sandbox project with an LF CLAUDE.md -> after upgrade, CLAUDE.md contains no CR bytes and
    its kit-owned sections are refreshed.
  - [x] AC2: sandbox project with a CRLF CLAUDE.md -> stays CRLF throughout (every line ends CRLF, no
    bare LF).
  - [x] AC3: the `.mcp.json` repoint and `.dad-kit-version` follow the same rule (existing ending kept;
    fresh file -> `.gitattributes` `eol` if declared, else LF).
  - [x] AC4: the existing upgrade-project cases (including S26's) still pass.
  - [x] AC5: the full `test-kit.ps1` prints `0 failed`.
  - [x] AC6: `.gitignore` follows the same rule (existing ending kept; fresh file -> `.gitattributes`
    `eol` if declared, else LF), and an appended entry is never glued onto an unterminated last line
    (test-kit cases "S27 follow-up: .gitignore keeps its line ending" and "S27 follow-up: an appended
    .gitignore entry is never glued onto an unterminated last line"; added 2026-10-03 with T27.4/T27.5).
- **Dev notes:** fixtures only under `%TEMP%`; never run upgrade-project against the kit repo
  (`D:\projects\DrDad`) or `D:\Tools`. Detect the ending from raw bytes (`ReadAllText` + `Contains("`r`n")`),
  not `Get-Content`, which strips endings. Same bug class as the LF fixes in close-unit.ps1 (~244) and
  doc-stats.ps1 (~813). `.gitignore` was left out of T27.1 on purpose (its Touches excluded the step-2
  writes); follow-up cleanup tasks T27.4 (line-ending rule) and T27.5 (no glued append), both
  human-approved, added it on 2026-10-03 without reopening S27 (it stays DONE). Refs: DESIGN R15.

### Story S28: DESIGN's Goal, R34, R37(b) and Out of scope are reconciled with the cloud-first mission   (Goal, R1, R34, R37)   <!-- Status: DONE closed:close-unit -->
- **Goal:** `docs/DESIGN.md` no longer says offline-first is "the DEFAULT and the thesis". It states the
  restated mission: a working implementation of the loop-engineering shape (spec before code, a verifier that
  checks real correctness, persistent context across sessions) enforced by deterministic gates, with Cloud the default,
  Local kept as a resilience mode, and Hybrid as the cloud loop plus the GPU.
- **Context:** README.md, the Field Manual and the video bible were restated in v0.58.0 (CHANGELOG 0.58.0).
  DESIGN.md is LOCKED and was deliberately NOT edited there, so these passages now contradict the mission. The
  thesis, "never accept an assertion a script can settle", is unchanged. This story needs a `/design` pass (the
  unlock flow); it must not be worked by `/spec` or `/build` while DESIGN is LOCKED.
- **Behavior:** the contradicting passages, by line number at the time of writing (re-check; lines drift):
  - `docs/DESIGN.md:4` - the Security review reason says "Local-only dev CLI". Cloud is the default.
  - `docs/DESIGN.md:9-14` (`## Goal`) - "fully offline", "No Anthropic account; offline after first setup",
    "Offline is the DEFAULT and the thesis; the same loop can opt into a cloud or hybrid backend (R34)".
  - `docs/DESIGN.md:26-27` (R34) - "Offline-first (R1) is the DEFAULT and the thesis; two opt-in alternate
    backends". Cloud is the default, not an "alternate"; Local is the resilience mode.
  - `docs/DESIGN.md:417-422` (R37b) - "The offline thesis survives, or the harness is out of scope"; rejects a
    harness with no offline path "on that ground". Copilot CLI is now a pilot and unverified, not a gate on the
    mission.
  - `docs/DESIGN.md:495-496` (R37e) - "Same offline thesis (R37b)".
  - `docs/DESIGN.md:506` (R40) - "how the offline path (R1) behaves - this project's thesis".
  - `docs/DESIGN.md:768-773` (C2e) - "the R37(b) thesis check"; Copilot is in scope only because of an offline path.
  - `docs/DESIGN.md:1594-1595` (`## Out of scope`) - "Cloud models as the DEFAULT. Offline-first is the default
    and the thesis; cloud and hybrid are opt-in alternate backends".
  - Review, probably fine as mechanics (offline-capable retrieval, not a framing of the thesis):
    `docs/DESIGN.md:108`, `:122` ("everything downstream stays offline"), `:362` ("build offline after").
  - DECIDED by the human 2026-10-06: Cloud is the default, and the mode order is Cloud, then Local, then
    Hybrid. R34(a) and `install.ps1` ("MODE" banners near lines 366-383) still encode Local as the no-flag
    default today; R34 must be reworded to match, and the code change is Story S29.
- **Data / interfaces:** `docs/DESIGN.md` prose only (Goal, R34, R37b/e, R40, C2e, Out of scope, line 4).
  Not changed: any code, `install.ps1`, `models.json`, tests, README.
- **Dependencies:** none. Needs the human's `/design` unlock; DESIGN returns to LOCKED on their confirmation.
- **Acceptance (testable):**
  - [x] AC1: `docs/DESIGN.md` `## Goal` states the restated mission and names Local as a resilience mode.
  - [x] AC2: `docs/DESIGN.md` makes no LIVE claim that offline is the default or the thesis (patterns such as
    `Offline is the DEFAULT`, `Offline-first .* is the default`, `fully offline`); text inside backticks, inside double quotes, or inside a
    `*(Reworded ...)*` note is a quoted "used to say" provenance note and is excluded. Enforced by the S34 consistency Test-Case in `test-kit.ps1`.
  - [x] AC3: R34 orders the modes Cloud (default), Local, Hybrid and describes Local as the resilience mode with its use case.
  - [x] AC4: R34 or its contract records the 2026-10-06 decision: Cloud is the default, the mode order is
    Cloud, Local, Hybrid.
  - [x] AC5: `dad doc-stats -Findings` reports no new finding beyond the expected no-tasks entry for S29, and the full `test-kit.ps1` prints `0 failed`.
- **Dev notes:** DESIGN edits go through `/design` (architect-agent) with the unlock/relock flow; never hand-edit
  while LOCKED. R1 itself (the Local wiring) stays valid as the description of Local mode. Keep ASCII. If the
  default flips, that is a code change (`install.ps1`, `dad-doctor.ps1`, tests) and needs its own tasks.

### Story S29: install.ps1 defaults to Cloud, and a Local install becomes an explicit option   (R34, R1)   <!-- Status: DONE closed:close-unit -->
- **Goal:** `install.ps1` with no flag installs Cloud mode, and a Local install is requested explicitly. Mode order
  everywhere is Cloud, Local, Hybrid.
- **Context:** the human DECIDED 2026-10-06 that Cloud is the default (see S28 and CHANGELOG 0.58.0). Today the
  no-flag install is Local and Cloud needs `-Cloud` (README "Quickstart" says so and tells readers to pass
  `-Cloud` until this lands). This is a FINDING recorded during the mission restatement: a Local install needs an
  option of its own once the no-flag path is Cloud. It changes behavior, so it needs its design wording first
  (S28 / a `/design` pass on R34) and then tasks via `/taskmap`; it is not worked from this card alone.
- **Behavior:**
  - No flag on a machine with nothing to keep -> Cloud (the ANTHROPIC_BASE_URL redirect dropped, aliases resolve to each model's `cloud` id).
  - `-Local` (the switch name, decided in C6) -> today's Local; `-Local` with `-Cloud` or `-Hybrid` is a conflict that exits non-zero before writing anything.
  - `-Hybrid` is unchanged. `-CopilotCli` still combines with any of them.
  - The consent text, the end-of-install "MODE" banners, `dad doctor` and `use-model` read the mode back
    from the same single tell as today (the absence or presence of the base-URL), and still agree.
  - A no-flag re-run keeps an installed Local or Hybrid mode (C6): it never silently flips an existing setup.
  - Local-only prerequisites (Ollama, a pulled model) are required only when Local or Hybrid is asked for.
- **Data / interfaces:** `install.ps1` (parameters, mode selection, banners), `dad-doctor.ps1`, `uninstall.ps1`
  if it names the modes, `README.md` and `overview/*.html` (remove the "no flag is still Local" notes), tests in
  `test-kit.ps1`. Not changed: `models.json` aliases, the gates.
- **Dependencies:** S28 (done: the DESIGN wording). The behavior is PINNED in DESIGN contract C6 (decided 2026-10-06): the switch is `-Local`, a no-flag re-run keeps an installed Local or Hybrid mode, and `-Local` with `-Cloud`/`-Hybrid` is a conflict that writes nothing. Write the tasks against C6's worked-example table.
- **Acceptance (testable):**
  - [x] AC1: a sandbox install with no flag produces Cloud settings (no `ANTHROPIC_BASE_URL`), and `dad doctor`
    reports Cloud.
  - [x] AC2: the explicit Local switch produces today's Local settings and `dad doctor` reports Local.
  - [ ] AC3: `-Hybrid` and `-CopilotCli` behave as before. (partly verified: -Hybrid yes, -CopilotCli combined with the other modes not exercised - see grades/S29_GRADE.md)
  - [x] AC4: a test pins the no-flag default so it cannot drift silently.
  - [x] AC5: README and `overview/` no longer say the no-flag install is Local; the full `test-kit.ps1` prints
    `0 failed`.
- **Dev notes:** installs only into a sandbox profile in tests (R35b: never touch the real `%USERPROFILE%\.claude`).
  Keep ASCII. No open design questions remain: switch name and re-install semantics are decided in C6.

### Story S30: The ratchet counts tests marked by an attribute derived from FactAttribute/TheoryAttribute, and -AcceptShrink records its reason   (R28, R29)   <!-- Status: DONE closed:close-unit -->
- **Goal:** converting `[Fact]` to a project-defined attribute that derives from `FactAttribute` (or `TheoryAttribute`) no longer lowers the ratchet's test count, and a deliberate `-AcceptShrink` records WHY in the commit.
- **Context:** field report from `D:\projects\GalacticDataNetwork\gdn1` (2026-10-09). Converting 10 real-ipfs tests to `[RealIpfsFact]` (`RealIpfsFactAttribute : FactAttribute`, which sets `Skip` when an env var is unset) moved the ratchet's tests count from 228 to 219 and made `close-unit` refuse with "VERIFICATION SURFACE SHRANK". `recover-lost` correctly reported nothing named had vanished. Cause: `ratchet.ps1` counts the literal markers `[Fact]`, `[Theory]`, `[Test]`, `[TestMethod]` (line 69, `$testMarkers`), so `[RealIpfsFact]` is invisible. `gdn1` also defines `RealIpfsEnvFactAttribute : FactAttribute` (internal, in a test file), so discovery must find attributes declared anywhere in the project, not only in a shared file. `recover-lost.ps1`'s `Get-Units` matches NAMES and already accepts any attribute prefix, so it needs a regression test, not new logic. Pre-existing, NOT in scope: `[Fact(Skip="...")]` and `[Fact, Trait(...)]` are not counted either (the markers are exact `[Fact]`); widening that would raise counts everywhere, so it is recorded as a follow-up question, not changed here.
- **Behavior:**
  - `ratchet.ps1` first scans the same source files it already counts (`*.cs`, `*.fs`, `*.vb`) for `class X : <bases>` where a base is `FactAttribute` or `TheoryAttribute` (optionally namespace-qualified, e.g. `Xunit.FactAttribute`), then repeats until no new class is found, so `class Y : X` (X already derived) is found too. For each such class it adds `[X]`, `[X(...)]`, and the same with the `Attribute` suffix, also inside an attribute list (`[Trait("a","b"), X]`), to the test-marker pattern. The literal base markers stay as they are.
  - The same pattern set is used in `Find-ShrunkFiles` (the per-file "which file lost markers" report) for BOTH the working-tree file and the same file at the baseline commit, so a `[Fact]` -> `[RealIpfsFact]` conversion shows no shrink in either.
  - Discovery fails OPEN: if the scan errors, the ratchet falls back to the base markers and prints a one-line note; it never blocks a close on its own bug (R28).
  - The count never double-counts one line carrying two markers (counting stays per line, as today).
  - `close-unit.ps1` gains `-Reason "<text>"`. With `-AcceptShrink`, the reason is stamped into the commit as a trailer `Shrink-accepted: <reason> (human)` and into the gate-log line; `-AcceptShrink` WITHOUT `-Reason` still works but adds a warning that no reason was recorded; `-Reason` without a shrink to accept is ignored with a note. Existing `-AcceptShrink` calls are unchanged. (superseded by 0.60.0 (commit 7eef38b): a bare `-AcceptShrink` without `-Reason` is refused (exit 1, nothing ticked); `-AcceptShrink -Reason "<who approved it, when, why>"` (ten characters or more) is required.)
  - `recover-lost.ps1`: no behavior change; a test pins that converting an attribute while keeping every method name reports nothing lost.
- **Data / interfaces:** `ratchet.ps1` (marker discovery, `Find-ShrunkFiles`), `close-unit.ps1` (`-Reason`, trailer, warning), `test-kit.ps1` (fixture cases). Not changed: `docs/DESIGN.md` (R28 and R29 do not pin the marker list), `recover-lost.ps1` logic, the baseline file format.
- **Dependencies:** none.
- **Acceptance (testable):**
  - [x] AC1: fixture project with `class RealIpfsFactAttribute : FactAttribute` and 10 tests -> converting them from `[Fact]` to `[RealIpfsFact]` leaves the ratchet's tests count unchanged and `close-unit` does not refuse.
  - [x] AC2: `[RealIpfsFact(Skip="x")]`, `[RealIpfsFactAttribute]`, `[Trait("a","b"), RealIpfsFact]`, an attribute derived from a derived attribute (`class Z : RealIpfsFactAttribute`), a `TheoryAttribute`-derived one, and a namespace-qualified base (`: Xunit.FactAttribute`) are all counted; a class that merely mentions `FactAttribute` in a comment or string is not.
  - [x] AC3: `Find-ShrunkFiles` reports no shrunk file for the conversion in AC1.
  - [x] AC4: a real removal of 3 tests with the derived attribute present still trips the ratchet (the fix does not blind it).
  - [x] AC5: a scan error falls back to the base markers with a note and exit code unchanged.
  - [x] AC6: `close-unit -AcceptShrink -Reason "..."` puts the `Shrink-accepted:` trailer in the commit; `-AcceptShrink` alone still passes with the warning. (superseded by 0.60.0 (commit 7eef38b): a bare `-AcceptShrink` without `-Reason` is refused; `-AcceptShrink -Reason "<who approved it, when, why>"` is required.)
  - [x] AC7: a `recover-lost` fixture where an attribute is converted but every method name stays reports nothing lost.
  - [x] AC8: run read-only on `D:\projects\GalacticDataNetwork\gdn1` (no `-Update`, its baseline file untouched) the ratchet counts the baseline plus every derived-attribute test line (observed 2026-10-09: baseline 227, current 239 = 227 + 11 `[RealIpfsFact]` + 1 `[RealIpfsEnvFact]`; the report's 228/219 came from an earlier snapshot of that repo).
  - [x] AC9: the full `test-kit.ps1` prints `0 failed`.
- **Dev notes:** one new test-kit case per behavior, with a mutation check each (e.g. drop the transitive loop -> AC2 derived-of-derived fails; drop the fallback -> AC5 fails). `Write-GateLog` appends a line to the target project's `grades/gates-log.jsonl`, so AC8 adds one line to gdn1's log; say so in the report and do not edit anything else in gdn1. gdn1's own baseline stays 219 until its owner re-runs `ratchet.ps1 -Update` or a clean `close-unit` there. Keep ASCII. Refs: DESIGN R28, R29.

### Story S31: Every git-dependent test-kit case really runs, and the failures that were hiding behind the broken guard are fixed   (R28, R29, R37)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the 17 `test-kit.ps1` cases that begin `if (-not $haveGit) { return }` before `$haveGit` exists stop passing without running, and each of the cases that then fail is triaged and fixed (fixture or product), so a green suite means those behaviors were exercised.
- **Context:** found 2026-10-09 while building S30 (T30.2). `$haveGit` is assigned at `test-kit.ps1` ~line 6013, after 17 guards at ~225, 2162, 2197, 2545, 2602, 2660, 2874, 3473, 3543, 3605, 3706, 3748, 3935, 3995, 5104, 5243, 5815 (line numbers drift: find them by the text `if (-not $haveGit) { return }` appearing before the assignment). Before the assignment the variable is `$null`, so `-not $haveGit` is true, the case returns at once and the runner counts it as PASS: those cases have never verified anything in their current position. Guards AFTER line 6013 work. QA ran `$haveGit = $true; & .\test-kit.ps1`: 266 passed, 7 failed, +33 s. The seven (names as in the suite): (1) "dad-guard BLOCKS unverified code and clears after close-unit" (close-unit failed in the fixture); (2) "recover-lost finds what vanished, and knows MOVED from LOST" (loss was not detected); (3) "close-unit REFUSES to close over a shrink, and only ratchets on success" (close-unit says "Could not find any evidence tests ran ... No test count in the output"); (4) "a visible surface passes through ux-agent -> ui-agent, and close-unit records it (-UxReviewed)" (no WARN on a surface change with no UX pass); (5) "an experience unit is playtested (playtest-agent -> human), and close-unit records it (-Playtested)" (no WARN on experience code with no playtest); (6) "doc-stats flags a hand-ticked task committed WITHOUT close-unit (doc-only commit, wrong shape)" (not flagged); (7) "close-unit REFUSES to bank new work under an already-closed id" (the correct id was refused too). Likely a common cause for 1, 3, 4, 5, 7: those fixtures predate close-unit's rule that the Test command must print a parseable test count; (2) and (6) may be real defects. S21 recorded the pattern ("other early returns inside Test-Case bodies") but assumed `$haveGit` is set near the top of the suite; it is not.
  - CONFIRMED PRODUCT DEFECT, found 2026-10-09 in T30.4 and reproduced by hand: `recover-lost.ps1` misses deleted methods whose bodies are empty. Its C# method pattern in `$unitPatterns` (`([^;]*)` then `{`) spans lines, so in a file of `[Fact] public void CaseN() { }` methods with no `;` between them the first match swallows everything up to the last `)`, and only `Case1` is recorded as a unit. Deleting `Case3` printed "nothing named has vanished." with exit 0. The R29 safety net therefore under-detects loss in exactly the small-method files it was built for. Fix the pattern (one method signature must not cross a line that already holds a complete `)` ... `{`), keep the existing cases passing, and add a regression case with empty-bodied methods (the T30.4 case uses bodies containing `;` on purpose so it passes today). This is verdict PRODUCT for the failing case "recover-lost finds what vanished, and knows MOVED from LOST".
- **Behavior:**
  - Fix the guards so they work wherever the case sits. Preferred: hoist `$haveGit = [bool](Get-Command git -ErrorAction SilentlyContinue)` to the top of `test-kit.ps1` (next to the other prerequisites) and keep the 40-odd guards as written, then convert each early `return` that means "git is missing" to `Skip-Case "git is not installed"` so a missing git is counted SKIP, not PASS (S21 Behavior 4). Do not change what a case asserts while changing its guard.
  - The suite gains a guard test: a static check that no `$haveGit` (or other variable) is read in a `Test-Case` body above the line where it is first assigned, so this cannot recur (the same class: any `if (-not $x) { return }` where `$x` is assigned later).
  - Triage each of the seven, one at a time: decide FIXTURE (the test is stale: update its fixture to the current close-unit/doc-stats contract, e.g. a Test command that prints a count; keep the original intent and assertions) or PRODUCT (the script is wrong: fix the script and keep the assertion). A product fix needs its own regression case; a case may only be weakened with a recorded human decision.
  - After the fix the suite count rises only if cases were added; no case is deleted (the ratchet applies to the kit's own tests too).
- **Data / interfaces:** `test-kit.ps1` (guards, the guard test, fixtures of the seven cases); possibly `close-unit.ps1`, `recover-lost.ps1`, `doc-stats.ps1`, `dad-guard.ps1` ONLY where triage proves a product defect. Not changed: `docs/DESIGN.md` unless triage finds a contract wrong (then stop and ask for a `/design` pass).
- **Dependencies:** S30 (T30.3 and T30.4 add cases in the same file and must not use the broken guard).
- **Acceptance (testable):**
  - [x] AC1: no `Test-Case` body reads `$haveGit` before it is assigned; a static test enforces it and FAILS on a seeded violation (mutation check).
  - [x] AC2: with git absent from PATH the 17 formerly vacuous cases report SKIP, not PASS (a fixture run with a PATH that has no git, output shows SKIP lines).
  - [x] AC3: all 17 cases run and pass on this machine; the 7 formerly failing ones each have a recorded verdict (FIXTURE or PRODUCT) in the story's Dev notes, with the fix.
  - [x] AC4: every PRODUCT fix has its own regression Test-Case and a mutation check, including: a deleted method with an EMPTY body (`public void Case3() { }`) is reported GONE by `recover-lost`.
  - [x] AC5: the full `test-kit.ps1` prints `0 failed`, `0 skipped` on a machine with git, and its passed count is at least the pre-fix count plus the added cases.
- **Dev notes:** run the 17 cases for real first (`$haveGit = $true; & .\test-kit.ps1` in a child shell, output to %TEMP%) to get the current failure list before touching anything; the suite takes ~8 min. Fixtures live under `New-Sandbox`; never touch a real project. Do the tasks strictly sequentially (all edit `test-kit.ps1`). Refs: S21 (skip-aware summary, T21.x), S30 (T30.2 finding), DESIGN R28/R29/R37 where the cases belong.
  VERDICTS recorded 2026-10-09 (T31.2-T31.8): case (1) dad-guard BLOCKS unverified code - FIXTURE, the Test command printed no test count; case (2) recover-lost finds what vanished - PRODUCT, the method pattern `\([^;]*\)` spanned lines (fixed to `[^;{}]*`; accepted loss: a default parameter containing braces such as `new T { }`); case (3) close-unit REFUSES a shrink - FIXTURE, no test count; case (4) ux-agent / -UxReviewed - FIXTURE, the sandbox had no CLAUDE.md so close-unit stopped before the UX check; case (5) playtest / -Playtested - FIXTURE, same missing CLAUDE.md; case (6) doc-stats hand-ticked task - PRODUCT, the detector required the checkbox AFTER the task id (headings put it before); case (7) already-closed id - FIXTURE, no test count. Known limits left open: recover-lost still misses generic methods (`Foo<T>(...)`), and the static guard check (Find-EarlyGuardViolations) only inspects guards that are top-level statements of a Test-Case body. Result: 0 failed, 0 skipped, 278 passed on a machine with git (v0.59.2).

### Story S32: The remaining git-dependent test-kit guards report SKIP, never a silent PASS, when git is missing   (R24, R28)   <!-- Status: DONE closed:close-unit -->
- **Goal:** every `Test-Case` that needs git says `Skip-Case "git is not installed"` when git is missing, so the suite never counts an unrun git case as PASS (S21 Behavior 4).
- **Context:** S31 (T31.1) converted the 17 guards that sat above the `$haveGit` assignment. Fifteen more bare `if (-not $haveGit) { return }` guards remain below it, at `test-kit.ps1` ~6373, 6562, 6594, 6629, 6651, 6748, 6793, 6833, 6871, 6899, 6970, 7011, 7873, 7908, 7957 (line numbers drift: find them by the text). They work on a machine with git, but on a machine without git they return at once and the runner counts PASS. The S31 grade card (`grades/S31_GRADE.md`, suggestion 1) recommends converting them and raising the S31 AC2 count check to match. The static detector `Find-EarlyGuardViolations` only catches a guard whose variable is assigned LATER; it does not catch a guard that returns when the prerequisite is simply absent.
- **Behavior:**
  - Replace each remaining `if (-not $haveGit) { return }` with `if (-not $haveGit) { Skip-Case "git is not installed" }`; change nothing else in those cases.
  - Extend the static check so a `Test-Case` whose first statement is a bare `if (-not $x) { return }` guard on a prerequisite flag (`$haveGit` and any similar `$have*` flag) FAILS with the case name: a missing prerequisite must be a SKIP, not a return. Keep the seeded-violation mutation checks.
  - Raise the S31 AC2 assertion that counts `Skip-Case "git is not installed"` to the new total, and keep its stand-in run (a git-free PATH reports SKIP).
  - No case is removed and no assertion is weakened.
- **Data / interfaces:** `test-kit.ps1` only. Not changed: any script, `docs/DESIGN.md`.
- **Dependencies:** S31.
- **Acceptance (testable):**
  - [x] AC1: no `if (-not $haveGit) { return }` remains in `test-kit.ps1`.
  - [x] AC2: the static check fails on a seeded bare-return prerequisite guard (mutation) and passes on the real file.
  - [x] AC3: with git absent from PATH a stand-in for a converted guard reports SKIP (the S31 AC2 case, count raised).
  - [x] AC4: the full `test-kit.ps1` prints `0 failed`, `0 skipped` on a machine with git, and the passed count is unchanged apart from added cases.
- **Dev notes:** one task is enough if the guards convert mechanically; then one for the detector extension. Both edit `test-kit.ps1`, so run sequentially. Refs: S21, S31 (T31.1, T31.9), `grades/S31_GRADE.md`.

### Story S33: install.ps1 -CopilotCli combined with each backend mode, and -Local with -Cloud through the real installer, are tested in a sandbox   (R34, R37)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the installer's C6 behavior is proven for `-CopilotCli` together with Cloud, Local and Hybrid, and for the `-Local -Cloud` conflict, by running the real `install.ps1` under the `DAD_INSTALL_SANDBOX` seam.
- **Context:** `grades/S29_GRADE.md` (suggestion 2) and the S29 AC3 note: C6 says `-CopilotCli` combines with any mode and leaves the Claude Code wiring untouched, but no test runs the real installer with `-CopilotCli`. Also, the `-Local -Cloud` conflict is pinned only through the resolver (`S29 AC1-AC4`); the real-installer conflict run covers `-Local -Hybrid` only. GitHub Copilot CLI is a PILOT and unverified (R37b), so these cases test the kit's own wiring (what the installer writes into the sandbox profile), never a real Copilot binary.
- **Behavior:**
  - A sandbox run (the same `Run-Install` helper pattern as `S29 AC1/AC2: a real install.ps1 run in a sandbox profile ...`: `USERPROFILE`, `HOME` and `DAD_INSTALL_SANDBOX` under `%TEMP%`, narrowed PATH) for each of `-Cloud -CopilotCli`, `-Local -CopilotCli`, `-Hybrid -CopilotCli` asserts: the Claude Code `settings.json` mode is the same as the same run without `-CopilotCli` (Cloud has no `ANTHROPIC_BASE_URL`, Local has it, Hybrid has `LOCALTOOLS_HYBRID=1`), and the Copilot hooks file `<profile>\.copilot\hooks\dad.json` exists and is the kit's `copilot-hooks.json` with the dev-path placeholder rewritten.
  - A run of `install.ps1 -Local -Cloud` exits non-zero before writing anything and names both switches (empty sandbox profile), like the existing `-Local -Hybrid` case.
  - Every case snapshots the REAL machine (USER Path, `DAD_HOME`, the Ollama user variables, real `settings.json` and `.bashrc` hashes, real `~/.copilot`) before and after and asserts they are unchanged.
- **Data / interfaces:** `test-kit.ps1` only (cases and, if useful, a shared `Run-Install` helper factored out of the S29 case). Not changed: `install.ps1`, `install-mode.ps1`, `docs/DESIGN.md`.
- **Dependencies:** S29 (seam and resolver), S32 optional (same file; run sequentially).
- **Acceptance (testable):**
  - [x] AC1: three sandbox cases (`-Cloud`, `-Local`, `-Hybrid`, each with `-CopilotCli`) pass and each has a mutation check (e.g. force the Copilot wiring to rewrite the Claude settings, or skip writing `dad.json`).
  - [x] AC2: the real-installer `-Local -Cloud` case exits non-zero, names both switches and leaves the sandbox profile empty (the conflict `exit 1` stays before `== Prerequisites ==`).
  - [x] AC3: before/after snapshots of the real machine are identical for every case.
  - [x] AC4: the full `test-kit.ps1` prints `0 failed`.
- **Dev notes:** NEVER run `install.ps1` outside the seam with any flag; the first run of a new flag combination is done once by hand with the wide snapshot protocol used in T29.9 (record `git status`, USER Path, `DAD_HOME`, `.bashrc`, `settings.json`, global git config, `npm ls -g`, `~/.copilot` before and after) before the case is written. Under a narrowed PATH `Have copilot` is false, so `-CopilotCli` is the only thing that triggers the Copilot section. Refs: `grades/S29_GRADE.md`, DESIGN C2, C5, C6.

### Story S34: S28's three findings are closed - AC2 wording, a live-claim consistency test, and the place of the provenance notes   (R34)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the three suggestions on `grades/S28_GRADE.md` (graded A-) are each resolved by one task, so the DESIGN reconciliation of S28 stays true and cannot silently regress.
- **Context:** grade-agent's S28 card found the work complete but left three items: (1) S28's own AC2 says a grep for `Offline is the DEFAULT` / `Offline-first .* is the default and the thesis` over `docs/DESIGN.md` must find nothing, yet `docs/DESIGN.md` line ~20 still contains the phrase inside a quoted "used to say" provenance note, so the literal grep still hits; (2) nothing in `test-kit.ps1` guards the reconciliation: a later edit could reintroduce a LIVE claim that offline is the default and no test would notice; (3) the provenance notes "Reworded 2026-10-06 ..." sit inside LOCKED design prose (`docs/DESIGN.md` Goal ~19-20 and `## Out of scope` ~1661-1662): is that the right place, or should the history live only in `CHANGELOG.md`? Item 3 is a human design decision.
- **Behavior:**
  - **(1) AC2 wording** (`docs/STORIES.md`, Story S28, AC2): reword so the check reads "no LIVE claim ... ; quoted 'used to say' provenance notes are excluded", with the grep replaced by the rule the new test (item 2) implements. Story text edit only; STORIES stays editable while DESIGN is LOCKED.
  - **(2) Consistency test** (`test-kit.ps1`): a Test-Case that reads `docs/DESIGN.md` and FAILS when a line outside a quotation (not inside backticks, double quotes, or a `*(Reworded ...)*` provenance note) says offline is "the DEFAULT" or "the thesis" in the old sense (patterns: `Offline is the DEFAULT`, `Offline-first .* is the default`, `fully offline`, `offline .* is the DEFAULT and the thesis`, `Cloud models as the DEFAULT` appearing as an out-of-scope item); PASSES on the real file; includes seeded-violation and seeded-provenance-note checks on inline strings (a live claim is flagged, the quoted note is not) and a mutation check.
  - **(3) Provenance notes**: the human decides one of: KEEP the notes in locked prose; MOVE them to `CHANGELOG.md` (entries 0.58.0 and 0.58.1 already record the rewording) and delete them from `docs/DESIGN.md`; or SHORTEN them to a pointer ("see CHANGELOG 0.58.1"). The task presents these three options, records the human's choice, and applies it only through `/design`'s unlock flow (DESIGN LOCKED -> DRAFT -> edit -> reindex -> relock, with the human's OK at the unlock). If the human has not chosen, the task stops with the options listed and changes nothing. **DECIDED by the human 2026-10-09: KEEP the notes in locked prose** (they follow DESIGN's existing in-prose convention for recording changes); no unlock and no DESIGN edit, and T34.3 records the choice in CHANGELOG.
- **Data / interfaces:** `docs/STORIES.md` (S28 AC2 text), `test-kit.ps1` (one new case), `docs/DESIGN.md` only if item 3 chooses MOVE or SHORTEN. Not changed: any script.
- **Dependencies:** S28 (done). Item 2's test should run after item 1 so the story and the test describe the same rule.
- **Acceptance (testable):**
  - [x] AC1: S28's AC2 no longer asks for a literal grep that the provenance note defeats; it states the live-claim rule.
  - [x] AC2: the new Test-Case passes on the real `docs/DESIGN.md`, flags an inline seeded live claim, ignores an inline seeded provenance note, and has a mutation check; the full `test-kit.ps1` prints `0 failed`.
  - [x] AC3: the human's choice for the provenance notes is recorded (in the task report and in CHANGELOG) and applied, or the task is explicitly left waiting for it.
- **Dev notes:** three tasks, one per item, strictly in order T34.1 -> T34.2 -> T34.3 (T34.2 edits `test-kit.ps1`; T34.3 may edit DESIGN). Never edit DESIGN while it is LOCKED without the unlock flow. Refs: `grades/S28_GRADE.md` (suggestions 1-3), S28, DESIGN Goal and `## Out of scope`.

### Story S35: Optional-tool and compound test-kit guards report SKIP, never a silent PASS, when the tool is missing   (R24, R28)   <!-- Status: DONE closed:close-unit -->
- **Goal:** every `Test-Case` that skips itself because a prerequisite is absent (Copilot hooks, python, dotnet, ollama) says `Skip-Case "<reason>"`, so a machine without that tool shows SKIP lines and not a green pass for work that never ran, and the static check catches the compound form.
- **Context:** S32 (grade A-, `grades/S32_GRADE.md` suggestions 1 and 4) closed the bare `if (-not $haveGit) { return }` guards but deliberately left these out. Today they still `return` and count as PASS (`test-kit.ps1`, find by text): the `$haveCopilot` compound guard `if (-not ((Test-Path $hookFile) -or $haveCopilot)) { return }` (~2127); the python guards `if (-not (Get-Command python ...)) { return }` and `if ($LASTEXITCODE -ne 0) { return }` for the Store stub (~708, ~713); the dotnet guards `if (-not (Get-Command dotnet ...)) { return }` and the no-ASP.NET-shared-framework `$LASTEXITCODE` return (~796, ~810); the ollama guard (~1631). The comment in `Find-EarlyGuardViolations` (~138) records them as not covered. S21 Behavior 4 says a missing prerequisite must be COUNTED as skipped. The S32 card flags the scope question as a [human] decision (should optional-tool guards also become SKIP?); this story proposes yes, because CI machines legitimately lack python, dotnet or ollama and a SKIP line tells the reader so, while a silent PASS does not.
- **Behavior:**
  - Replace each of the guards above with `Skip-Case "<tool> is not installed"` (or, for the `$LASTEXITCODE` returns, the existing explanatory comment text as the skip reason, e.g. `Skip-Case "python on PATH is the Store stub, not an interpreter"`). `Skip-Case` must be the first statement of the case body, outside any try. Change nothing else in those cases.
  - Extend `Find-EarlyGuardViolations` so a Test-Case whose top-level guard is a bare `return` and whose condition reads a `$have*` flag INSIDE a compound expression (`-not (... -or $haveX)`) is a finding, and so is a bare `return` guarded by `-not (Get-Command <tool> ...)`. Keep the inline seeded-violation mutation checks (flag, compound, Get-Command, and the Skip-Case form which must report none).
  - Raise or reshape the S31 AC2 count check if the new SKIP messages are standardised; no case is removed and no assertion is weakened.
  - If the human decides optional tools should stay silent after all, drop the python/dotnet/ollama part and keep only the `$haveCopilot` and detector items; record that decision in the story.
- **Data / interfaces:** `test-kit.ps1` only. Not changed: any script, `docs/DESIGN.md`.
- **Dependencies:** S32, S34 (same file; run sequentially).
- **Acceptance (testable):**
  - [x] AC1: no bare `return` guard on a missing prerequisite remains in `test-kit.ps1` (flag, `Get-Command` or compound form); each is a `Skip-Case` with a reason.
  - [x] AC2: the static check fails seeded bare-return guards in the compound and `Get-Command` shapes (mutation) and passes on the real file.
  - [x] AC3: with python, dotnet, ollama and git each hidden from PATH in a child run, the affected cases report SKIP (shown by a stand-in child run, as the S31 AC2 case does for git).
  - [ ] AC4: the full `test-kit.ps1` prints `0 failed`, `0 skipped` on this machine (all tools present), passed count unchanged apart from added cases.
- **Dev notes:** one task for the conversions, one for the detector extension. Run sequentially. Refs: S21, S31, S32, `grades/S32_GRADE.md`. AC4 on the owner's machine (measured 2026-11-25): `python` on PATH there is the Microsoft Store stub, not an interpreter, so "all tools present" does not hold and the full run reports exactly ONE skip - `python helpers compile - python on PATH is the Store stub, not an interpreter` - where it used to print a PASS for a case that ran nothing. That skip is this story working; AC4 is met as "0 failed, and no skip other than a tool that is really absent". By the Working agreement in CLAUDE.md (retro of 2026-11-25) this story, the first to close after 0.62.0, opened release 0.63.0 (VERSION, README banner, `## 0.63.0 - in progress`). Task commits: T35.1 4f65bde, T35.2 aab1f49.

### Story S36: The installer's sandbox skip branches are exercised with stub tools on PATH, and a stub copilot is covered   (R34, R37)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the `DAD_INSTALL_SANDBOX` seam is proven to SKIP npm, `code`, ollama and `sync-models` when those tools EXIST, and `install.ps1` is run once with a stub `copilot` on PATH, so the branches the narrowed-PATH tests only skip by absence are exercised.
- **Context:** `grades/S29_GRADE.md`, `grades/S33_GRADE.md` (suggestion 2) and QA on T29.9: the sandbox cases narrow PATH to `System32;$PSHOME`, so `Have npm|code|ollama|copilot` are false and the seam's `SKIP (sandbox): ...` branches (`install.ps1`, the `if ($sandbox) { ... } else { <original> }` pairs) never run; they were verified only by static reading. If a branch were mis-nested, a machine WITH those tools would run a real `npm install -g`, `ollama pull` or `code --install-extension`. A real `copilot` on PATH is also untested.
- **Behavior:**
  - Create stub executables (`npm.cmd`, `code.cmd`, `ollama.cmd`, `copilot.cmd`, plus a `node.cmd` if install.ps1's tool detection needs it) in a sandbox bin directory placed FIRST on the child's PATH. Each stub appends its name and arguments to a log file in the sandbox and exits 0; `copilot.cmd` prints a version string for `--version`; `ollama.cmd` answers `list` with one model line.
  - Run the real `install.ps1` through `Invoke-SandboxInstall` (extended with an optional extra PATH directory, keeping the narrowed base PATH) with `-Cloud`, then `-Local`, then `-Hybrid`, and `-CopilotCli`: assert the output contains the `SKIP (sandbox):` lines for npm, the VS Code extension, ollama pulls and sync-models; assert the stub log contains NO call to `npm install`, `code --install-extension`, `ollama pull` or `ollama create` (read-only calls such as `npm view`, `--version` and `ollama list` are allowed and may be logged); assert the exit code is 0 and the real-machine snapshot is unchanged.
  - Mutation: temporarily un-nest one skip branch in a TEMP copy of `install.ps1` (never the repo file, never a guard that reaches the real machine) and show the stub log then records the forbidden call and the case FAILs.
- **Data / interfaces:** `test-kit.ps1` (helper extension, cases). Not changed: `install.ps1`, `install-mode.ps1`.
- **Dependencies:** S33 (helpers), S35 optional (same file; run sequentially).
- **Acceptance (testable):**
  - [ ] AC1: for each of the four flag sets the stub log shows no forbidden call and the output shows the expected SKIP lines.
  - [ ] AC2: the mutation (a temp copy with one skip branch un-nested) makes the case FAIL, proving the stubs would catch a real call; the repo's `install.ps1` is byte-identical afterwards.
  - [ ] AC3: the before/after snapshot of the real machine is identical for every run.
  - [ ] AC4: the full `test-kit.ps1` prints `0 failed`.
- **Dev notes:** the stubs MUST be the only tools on PATH beyond `System32` and `$PSHOME`; assert that before launching. NEVER run `install.ps1` outside the seam; the first run of a stubbed PATH is done once by hand with the wide snapshot protocol of T29.9/T33.1. Because the stubs always exit 0, a regression that really ran a tool would show up only in the log, which is why the log assertion is the point of the case.

### Story S37: The S34 offline-claim test is hardened - in-suite seeded check, stricter blanking, and a narrower `fully offline` pattern   (R34)   <!-- Status: DONE closed:close-unit -->
- **Goal:** `Get-OfflineDefaultClaims` (the check that DESIGN makes no live "offline is the default" claim) catches what it should and does not trip on legitimate future prose.
- **Context:** `grades/S34_GRADE.md` (graded B+). Findings: (1) the mutation proof for the S34 case lives in the CHANGELOG and the task report, not in the suite; (2) the blanking is line-local and greedy, so a stray double quote on a line (for example an inch mark followed by a live claim and a later quote) pairs the wrong quotes and blanks a live claim (false negative), and an unclosed `*(Reworded` note could blank a large span; (3) the pattern `fully offline` has no context, so a legitimate sentence such as "Local mode runs fully offline" would fail the gate (false positive); (4) rephrased claims ("offline by default", "local-first by default") are not covered. Item (4) is a human decision, because every added pattern raises the false-positive risk on a locked design doc.
- **Behavior:**
  - **In-suite mutation:** the S34 case appends a seeded live claim to the REAL `docs/DESIGN.md` text (in memory) and asserts exactly one more finding, naming the right line; it also asserts that dropping the exclusion step (a variant of the function with blanking disabled) reports the known provenance-note hits, so the case proves it can fail without a hand run.
  - **Blanking limits:** an unclosed `*(Reworded` note blanks at most 8 lines (beyond that it is treated as text, and a finding names the unclosed note); a double-quote span is blanked only when the quotes pair within the same line AND the span contains no sentence-ending period followed by a capital letter (guards the stray inch-mark case); add seeded cases for a stray quote, an unclosed note, and an apostrophe or inch mark.
  - **`fully offline`:** narrow it to the shapes that were the actual claim (`agentic loop[^\r\n]* fully offline`, `fully offline[^\r\n]* DEFAULT`) so "Local mode runs fully offline" passes; add seeded cases for both.
  - **Rephrased claims:** the story records the candidate extra patterns (`offline by default`, `local-first by default`, `default backend is local`) with their false-positive risk; the human picks which to add (default: none), and the choice is recorded in the story.
- **Data / interfaces:** `test-kit.ps1` only (function and case). Not changed: `docs/DESIGN.md`, any script.
- **Dependencies:** S34 (done).
- **Acceptance (testable):**
  - [ ] AC1: the S34 case includes the in-suite seeded-claim check and the exclusion-disabled check, both failing when the function is broken (mutation shown).
  - [ ] AC2: seeded stray-quote, unclosed-note and inch-mark inputs behave as specified (live claim still flagged; note limit enforced).
  - [ ] AC3: "Local mode runs fully offline" gives 0 findings; the old Goal wording `Run the real Claude Code agentic loop fully offline` gives 1.
  - [ ] AC4: the real `docs/DESIGN.md` still gives 0 findings; the human's decision on rephrased patterns is recorded; the full `test-kit.ps1` prints `0 failed`.
- **Dev notes:** one task for the in-suite checks, one for the blanking limits, one for the `fully offline` narrowing; a fourth records the human decision (it WAITS for the human, like T34.3 did). Sequential. Refs: `grades/S34_GRADE.md`, S34, S28. Owner decision (2026-12-03, T37.4): add all three rephrased-claim patterns (`offline by default`, `local-first by default`, `default backend is local`), because the kit is no longer local-first and each phrase is now a false claim; an honest negation that trips one gets reworded.

<!-- S38-S46 (added 2026-11-10): the 0.60.0 / 0.61.0 refactor work, written up AFTER it was built. Source: a
     review of a project built with the kit (the Galactic Data Network review, 18 issues) plus the search-index
     question that followed. The work was implemented directly from that issue list on branch
     drdad-fixes-2026-11, NOT through /build, so these stories were marked DONE by hand at the owner's request
     and carry no close-unit stamp; doc-stats reports them as such, which is accurate. Each DONE story names its
     commits and the test-kit cases that hold it. No DESIGN requirement covers this work yet (DESIGN is LOCKED):
     T46.5 is the unlock that adds them. S46 is the catch-all, and holds everything still to do. -->

### Story S38: Refactor - generated project files are portable and belong where they are used   (R41)   <!-- Status: DONE -->
- **Goal:** a project scaffolded or upgraded by the kit commits nothing machine-specific, and its build products stay out of `docs/` and out of git.
- **Context:** review issues 1, 10, 15. A committed `.mcp.json` carried `D:\Tools\...` and the project's absolute docs path; the pre-commit hook named the scanner by one fixed path; `docs/API-SURFACE.md` was 1.3 MB, half test classes, committed in 445 commits; the gate log started eleven days after the scaffold.
- **Behavior:**
  - `.mcp.json` uses `${DAD_HOME}\local-tools\...` and the relative `docs`; `docs-dir.ps1` resolves a relative docs dir against the project root.
  - The pre-commit hook (v2) finds the kit through `DAD_HOME` at commit time, with the installing kit as fallback, and says "kit not found" when neither resolves.
  - The API surface is written to `.claude\API-SURFACE.md` (git-ignored, not indexed); test projects are skipped by csproj marker or name.
  - `new-project` creates `grades\gates-log.jsonl` before the initial commit.
  - `upgrade-project` converts an old project: portable `.mcp.json`, v2 hook, generated `docs\API-SURFACE.md` moved and untracked, gate log added.
- **Data / interfaces:** `new-project.ps1`, `upgrade-project.ps1`, `install-hooks.ps1`, `docs-dir.ps1`, `dad-doctor.ps1`, `api-surface.ps1`, `local-tools/ApiSurface.cs`, `close-unit.ps1`, `doc-stats.ps1`.
- **Dependencies:** none.
- **Acceptance (testable):**
  - [x] AC1: a fresh `.mcp.json` holds no drive path and a commit goes through the v2 hook, also with a stale `DAD_HOME` (`0.60.0 #1: new-project writes a PORTABLE .mcp.json ...`).
  - [x] AC2: `upgrade-project` rewrites an absolute `.mcp.json` and a v1 hook, leaves an external docs dir alone, and is idempotent (`0.60.0 #1 upgrade path: ...`).
  - [x] AC3: the API surface holds no test assembly, is not in `docs\`, is git-ignored, and a generated legacy copy is moved (`0.60.0 #10: ...`, `0.60.0 #10 upgrade path: ...`).
  - [x] AC4: the gate log is in the scaffold's initial commit; upgrade adds it once (`0.60.0 #15: ...`).
- **Dev notes:** commits ddeb376 (issue 1), b635882 (issue 10), cc76ad8 (issue 15). NOT measured live: `${DAD_HOME}` expansion by Claude Code and by Copilot CLI (T46.6). Old/new reproductions: `VERIFICATION.md`.

### Story S39: Refactor - close-unit is the only writer of close state, and a refusal cannot be walked around   (R42, R28)   <!-- Status: DONE -->
- **Goal:** a story is DONE in history only when close-unit closed it; a ratchet block needs a recorded human reason to pass; the commits close-unit makes are one per unit and named for it.
- **Context:** review issues 2, 3, 14. A DONE stamp left on disk by a close whose commit failed was banked by a hand commit while the story's tests were failing (S55); five ratchet blocks were followed seconds later by a reason-less `-AcceptShrink`; 36 doubled prefixes, three duplicate commits, and stories DONE with no story commit.
- **Behavior:**
  - `dad-status-guard.ps1` refuses a story heading that became DONE outside close-unit: in the pre-commit hook and at the start of every close-unit run. `DAD_ALLOW_STATUS_EDIT=1` is the human override.
  - A close whose commit does not land rolls back its tick, DONE stamp, STATUS, RECIPES rows, evidence file and archive.
  - `-AcceptShrink` without `-Reason` (ten characters or more) is refused; the reason lands in the commit and the gate log.
  - A leading `<id>:` is stripped from the title; a re-run that stages only gate-log lines makes no commit; a rolled-up story owes its story-level close before a task of another story may close; that close always leaves a `<story>:` commit.
- **Data / interfaces:** `close-unit.ps1`, `dad-status-guard.ps1` (+ `.cmd`), `install-hooks.ps1`, `ratchet.ps1`, `global/commands/build.md`, `global/commands/spec.md`.
- **Dependencies:** S38 (the v2 hook carries the guard).
- **Acceptance (testable):**
  - [x] AC1: a hand-marked DONE is refused by close-unit for another unit and by the hook; the override works (`0.60.0 #2: a story marked DONE by hand is refused ...`).
  - [x] AC2: a failed commit leaves no tick and no stamp on disk (`0.60.0 #2: when the commit does not land ...`).
  - [x] AC3: a bare `-AcceptShrink` exits 1 and changes nothing; with a reason it closes and the reason is recorded twice (`0.60.0 #3: ...`, `S30 AC6: ...`).
  - [x] AC4: no doubled prefix, no duplicate commit on a re-run, and the story-level close is enforced and leaves a commit (two `0.60.0 #14: ...` cases).
- **Dev notes:** commits 6565b0f (issue 2), 7eef38b (issue 3), 12c3180 (issue 14). The open-story list is local (`.claude\.dad-story-open`), so a roll-up inside an agent worktree is not enforced after the worktree is removed. Follow-up: T46.8 (the gate log does not name the story at roll-up).

### Story S40: Refactor - the dashboard and the scratch folder keep themselves current   (R43)   <!-- Status: DONE -->
- **Goal:** `docs/STATUS.md` cannot silently go stale, `_tmp\` does not accumulate, and an elevated agent shell is called out.
- **Context:** review issues 4, 18, 16 (warning half). A dashboard read "35/54 stories" while the documents said 42/109; `_tmp/` held 175 files after six weeks; the agent shell ran as Administrator for weeks.
- **Behavior:**
  - Every close that changes the bookkeeping regenerates the STATUS Snapshot in its own commit (`doc-stats -UpdateStatus -FromClose`); the Snapshot counts the units closed since the narrative was last refreshed.
  - `doc-stats -Findings` reports `[status]` for wrong counts, a template dashboard on a project with work done, or a narrative ten or more closes old.
  - A story close sweeps `_tmp\` files older than one hour (`tidy -Fix -TmpOnly -OlderThanHours 1`); recent files and anything git tracks stay.
  - `close-unit` and `dad doctor` WARN when the shell is elevated; they never block.
- **Data / interfaces:** `close-unit.ps1`, `doc-stats.ps1`, `tidy.ps1`, `dad-doctor.ps1`, `templates/_common/docs/STATUS.md`.
- **Dependencies:** none.
- **Acceptance (testable):**
  - [x] AC1: the Snapshot is regenerated per close and committed; a re-run does not touch it; a stale one is flagged (`0.60.0 #4: ...`).
  - [x] AC2: a story close removes old scratch and keeps recent and tracked files; a task close does not sweep (`0.60.0 #18: ...`).
  - [x] AC3: an elevated shell produces a WARN in close-unit and dad doctor, and a normal one does not (`0.60.0 #16 (warning part): ...`).
- **Dev notes:** commits 782acb4 (issue 4), 5e3f0ae (issue 18), ab4f9c9 (issue 16 warning).

### Story S41: Refactor - tests are checked at every task close, and the two test-writing agents stop duplicating each other   (R44)   <!-- Status: DONE -->
- **Goal:** the cheap checks that break between story closes run on every task close, and qa-agent adds coverage where it is missing.
- **Context:** review issues 12, 13. Source-scan tests broke on main and surfaced only at a later story close; about 60 components had mirrored `XTests` / `XQaTests` suites, `FakeProbe` was declared 31 times.
- **Behavior:**
  - An optional `- Fast test: <command>` line in a project's CLAUDE.md is run by close-unit on every task close; failure or zero tests refuses the close. The full `Test:` suite still runs at a story close.
  - qa-agent lists the existing tests first and adds only uncovered acceptance criteria or contract examples; both agents keep helpers in one fixtures folder.
- **Data / interfaces:** `close-unit.ps1`, `templates/generic/CLAUDE.md`, `templates/dotnet/PROFILE.md`, `upgrade-project.ps1`, `global/agents/qa-agent.md`, `global/agents/dev-agent.md`.
- **Dependencies:** none.
- **Acceptance (testable):**
  - [x] AC1: a failing or empty fast test stops a task close; no line means no change; a story close runs the full suite (`0.60.0 #12: ...`).
  - [x] AC2: the qa-agent and dev-agent prompts carry the list-first and shared-fixtures rules, in that order (`0.61.0 #13: ...`).
- **Dev notes:** commits daf7c49 (issue 12), a8f0894 (issue 13, option A - prompts only; no script check, by the owner's choice).

### Story S42: Refactor - grades rest on facts the grader cannot fake, and repeated suggestions force a retro   (R45)   <!-- Status: DONE -->
- **Goal:** a grade card quotes machine-made close evidence and obeys its cap; a suggestion the grader keeps making becomes a decision.
- **Context:** review issues 5, 6 (options A and A+C). Forty cards ranged only B+ to A, 28 written without build or tests being run; the same refactor was suggested on five consecutive cards.
- **Behavior:**
  - At roll-up close-unit writes `grades\<story>_EVIDENCE.md` (test result, closes blocked for failing tests, findings naming the story, grade cap B or none). `-RequireGrade` rejects a card that does not quote its Evidence line or grades above the cap.
  - `grade-trends` lists suggestions recurring on three or more cards; close-unit WARNs with them at every roll-up and, when five stories have closed since the last recorded retro, refuses the next roll-up. `/retro` records itself (`grade-trends -RecordRetro`).
- **Data / interfaces:** `close-unit.ps1`, `grade-trends.ps1`, `global/agents/grade-agent.md`, `global/commands/build.md`, `global/commands/retro.md`.
- **Dependencies:** S39 (the story-level close is where `-RequireGrade` runs).
- **Acceptance (testable):**
  - [x] AC1: the evidence file is written at roll-up with the right counts; a card without the line, or above the cap, is rejected; a story closed by an older kit is judged as before (`0.61.0 #5: ...`).
  - [x] AC2: recurrence needs three cards; the sixth roll-up without a retro is refused only when something recurs; recording a retro releases it (`0.61.0 #6: ...`).
- **Dev notes:** commits dabcd2e (issue 5), 004828c (issue 6). "Same suggestion" is same tag plus same theme - deliberately crude.

### Story S43: Refactor - scope and work in progress are bounded by rules the human owns   (R46)   <!-- Status: DONE -->
- **Goal:** new stories do not start while finished ones wait on the human; new epics name the Goal clause they serve; a story is reachable before it counts as done.
- **Context:** review issues 7, 8, 9 (options B, B, A). About 25 stories waited on a single human gate while fifteen epics were designed and built; only 34 of 101 stories mapped to the original brief; tested library code had no command that called it.
- **Behavior:**
  - `- Human-gate WIP limit: N` in a project's CLAUDE.md: over it, close-unit refuses the first task of a new story and lists the open gates; `doc-stats -HumanGates` prints the checklist.
  - `/design` step 4a asks for a quoted Goal clause before adding an epic (`- Serves: "..."`); an epic outside the Goal needs a dated human amendment or goes to `## Deferred`. `doc-stats` checks the quote against the Goal.
  - taskmap-agent tags one `[e2e]` task per story; close-unit refuses to roll a story up without one where `grades\e2e-exempt.txt` exists (empty for new projects; filled by upgrade with stories already under way).
- **Data / interfaces:** `close-unit.ps1`, `doc-stats.ps1`, `new-project.ps1`, `upgrade-project.ps1`, `templates/generic/CLAUDE.md`, `templates/_common/docs/DESIGN.md`, `templates/_common/docs/TASKS.md`, `global/commands/design.md`, `global/commands/build.md`, `global/agents/taskmap-agent.md`.
- **Dependencies:** none.
- **Acceptance (testable):**
  - [x] AC1: over the limit a new story cannot start, a started one continues, raising the limit or having no line lifts it (`0.61.0 #7: ...`).
  - [x] AC2: a missing, unquoted or unsupported `Serves:` is flagged; a design that has not adopted the convention is not (`0.61.0 #8: ...`).
  - [x] AC3: a story with no `[e2e]` task does not roll up where the rule is on; exempt stories and un-upgraded projects are untouched (`0.61.0 #9: ...`).
- **Dev notes:** commits c9ed856 (issue 7), 3cfa8af (issue 8), b442187 (issue 9). Not built, the owner's call: the limit on `/design` and `/stories` ("7B+"), and "no task of story B while story A has open non-human tasks" ("9D") - T46.13.

### Story S44: Refactor - the working documents stay small, and a source's tier says who set it   (R47)   <!-- Status: DONE -->
- **Goal:** TASKS.md stops growing with finished work, the security section holds one entry per decision, and only a human-stamped source tier counts.
- **Context:** review issues 11, 17 (options A, B). TASKS.md 3.6 MB; a security section of 1,200 lines from four appended passes; 317 of 334 sources tiered `primary`, labelled by the caller's instruction.
- **Behavior:**
  - The story-level close moves the bodies of the story's ticked tasks to `docs\archive\TASKS-<story>.md`; headings and every count stay. `dad archive-tasks -AllDone [-DryRun]` catches up an old project. `local-tools` does not index `docs\archive\`.
  - security-agent edits a decision in place and moves the old wording to `docs/archive/SECURITY-history.md`; `/design` step 3b proposes prose compaction and waits; `doc-stats` says when it is time.
  - `dad source-tier <ids> primary|secondary` asks a human at the console and stamps `human <date>` in a new `tiered` column; `source-stats` fails an unstamped tier; `-LockCheck` blocks locking a design that cites unknown or unstamped sources; upgrade marks existing tiers `legacy`.
- **Data / interfaces:** `archive-tasks.ps1` (+ `.cmd`), `close-unit.ps1`, `local-tools/Rag.cs`, `doc-stats.ps1`, `source-tier.ps1` (+ `.cmd`), `source-stats.ps1`, `upgrade-project.ps1`, `templates/_common/docs/SOURCES.md`, `global/agents/security-agent.md`, `global/agents/research-agent.md`, `global/commands/design.md`, `global/commands/research.md`.
- **Dependencies:** S39 (the story-level close), S45 (the corpus filter lives in the same file - a FORWARD reference by number only: the index work was built first and written up as S45 afterwards).
- **Acceptance (testable):**
  - [x] AC1: bodies move at the story-level close only, verbatim, into the story commit; doc-stats counts and the ratchet are unchanged; a second pass moves nothing (`0.61.0 #11: the story-level close archives ...`).
  - [x] AC2: `docs\archive\` is not in the corpus, a nested folder of that name still is (`0.61.0 #11: local-tools does not index ...`).
  - [x] AC3: an unstamped tier fails, a legacy one warns, the lock check blocks on cited unknown or unstamped sources, `source-tier` changes nothing without a console, and an upgraded ledger does not fail (`0.61.0 #17: ...`).
- **Dev notes:** commits e4ad399 (issue 11), 79f6f4a (issue 17). The stamping path itself (a human answering y at a console) is not exercised by the suite - it cannot be. Follow-up: T46.7 (`docs/sources` vs `docs/web`).

### Story S45: Refactor - the search index reuses its embeddings and is cheap to read   (R48)   <!-- Status: DONE -->
- **Goal:** a reindex costs in proportion to what changed, and a search does not parse the whole index from JSON.
- **Context:** measured on the reviewed project: about 160 searches against about 5,000 greps and direct reads; 164 explicit reindexes on top of one per close; a 279 MB `chunks.json`; every reindex re-embedded all 25,983 chunks (136 s).
- **Behavior:**
  - `IndexAsync` reuses the stored vector of every chunk whose text is unchanged and returns at once when nothing changed.
  - Vectors are stored as float32 in `.index\vectors.bin`; `chunks.json` keeps text only; `index.meta` names the embedding model; the server keeps the parsed index in memory until the files change.
  - An index written by an older kit is read as it is and converted, without re-embedding, by the first reindex.
- **Data / interfaces:** `local-tools/Rag.cs` (code) and `local-tools/README.md` (one sentence). Test-only model name `test-hash-embedding`.
- **Dependencies:** none.
- **Acceptance (testable):**
  - [x] AC1: a first index embeds everything; an unchanged corpus is skipped; one edited file embeds one chunk; search finds the exact text; an old-format index is searchable and converts with full reuse (`0.61.0 index: a reindex reuses unchanged chunks ...`).
  - [x] AC2: measured on a copy of the reviewed corpus: 279 MB -> 112 MB; reindex after one tick 136 s -> 1.3 s (4 chunks embedded); one shell search 4.6 s -> 0.4 s; same top result (CHANGELOG 0.61.0).
- **Dev notes:** commit dd541c7. Not done: a reindex still rereads and rechunks every file (seconds, not minutes); PDFs are reparsed each time.

### Story S46: Catch-all - outliers of the 0.60.0 / 0.61.0 work, and what is still to do   (R41, R42, R43, R44, R45, R46, R47, R48)   <!-- Status: DONE closed:close-unit -->
- **Goal:** one place for the pieces that fit no refactor story above, and for every follow-up the work left open, so nothing lives only in a chat log.
- **Context:** `PROPOSALS.md`, `VERIFICATION.md`, CHANGELOG 0.60.0 and 0.61.0, and the audit of 2026-11-10.
- **Behavior:** done so far - the kit's own suite runs clean from a never-built tree and from a long path, and ignores `_tmp\` (T46.1); `dad doctor` names broad allow rules and `-PrunePermissions` removes them on a human's yes (T46.2, review issue 16 option B); the verification record and reproduction script (T46.3); `docs/GUIDE.md` caught up (T46.4). Done since, by theme (as of 2026-12-06): T46.5-T46.18 - the human decisions, the measurements, the documentation catch-up of 0.60.0 / 0.61.0, the S38-S45 grade-card follow-ups; T46.19-T46.24 - the 8.3 short-path sweep of the other scripts, scan / ratchet / close-unit defects found while building S47, doc-stats findings that misread finished work; T46.25 - the suite's `-Only` filter and the `Fast test:` line; T46.26-T46.29 - follow-ups of the owner queue of 2026-11-28 (models.json errors, change-lib fences, change-apply edge cases); T46.30-T46.32 - grade-trends keyed on the suggestion, the grader's evidence file, the `Story test:` line; T46.33-T46.35 - change-impact / change-apply rework; T46.36-T46.43 - scan-secrets `-Strict`, `/design` step 4a for a TEDD project, evidence wording, `Get-TestCount` for Node, the harness stdin hang, kit-ci green on the Windows runner. Open: T46.44 (the owner-ack line for a removed feel tag, filed for the next release).
- **Data / interfaces:** per task.
- **Dependencies:** S38-S45.
- **Acceptance (testable):**
  - [x] AC1: the suite passes from an unpacked release zip in a long path (T46.1).
  - [x] AC2: broad rules are named and the prune plan is correct; nothing changes without a console (`0.61.0 #16: ...`) (T46.2).
  - [ ] AC3: DESIGN.md states the 0.60.0 / 0.61.0 behaviors as requirements and its three stale passages are corrected (T46.5).
  - [ ] AC4: `${DAD_HOME}` expansion is measured under Claude Code and Copilot CLI and recorded in DESIGN C5a (T46.6).
  - [ ] AC5: each remaining task T46.7-T46.18 is either done or closed by a recorded human decision.
- **Dev notes:** commits 5888ff4 (T46.2), da3e35b (T46.1), 18fe0af (T46.3), d07166e (T46.4). T46.5, T46.6, T46.12, T46.13 and T46.17 WAIT FOR THE HUMAN. S38-S45 were graded on 2026-11-10 (all B); the defects those cards found were fixed the same day, and what is left of their suggestions is T46.16 (agent work) and T46.17 (human decisions). Later tasks are recorded in `docs/TASKS.md` (the order lines list T46.19-T46.44 with the date and the owner decision behind each); the story closed through close-unit with a B card, and T46.44 was filed after that close.

<!-- 0.62.0 "truth pass" (2026-11-24): recommendation 1 of the external review of 2026-11-24. That review
     ran the suite on this source (306 cases, 4 failures, all from Windows 8.3 short paths or
     NoDefaultCurrentDirectoryInExePath=1) and listed the places where the kit's documents contradict its
     code. No new gates. Built through /build; closed by close-unit. -->

### Story S47: A project path given in 8.3 short form, or a shell that will not run a bare name from the current folder, breaks neither the scratch sweep nor the suite   (R19, R28, R35, R43)   <!-- Status: DONE closed:close-unit -->
- **Goal:** `tidy -TmpOnly` and the story-close sweep never delete a file git tracks, whatever form the project path arrives in; the four suite cases that failed on the reviewer's machine pass there and here.
- **Context:** review of 2026-11-24. `tidy.ps1` builds its list of git-tracked files from `Join-Path $proj ...`, where `$proj` comes from `Resolve-Path` (which KEEPS a short form such as `C:\Users\KOVERM~1\...`), and compares it with `Get-ChildItem`'s `FullName` (which is always the LONG form). With a short-form project path no tracked file matches, so a tracked file under `_tmp\` is swept. `close-unit.ps1` resolves its project path the same way and hands it to `tidy.ps1` at every story close. Measured on this machine 2026-11-24: `Resolve-Path` keeps `DADSHO~1`, `(Get-Item -LiteralPath <short>).FullName` returns the long name; drive C: has 8.3 names, drive D: does not. Three suite cases failed for the same reason in their own assertions (S29 and S33 compare a short-form TEMP path with `FullName`; `0.60.0 #18` is the product bug above), and `S21 AC5` runs a bare `runtests.cmd` through `cmd /c`, which `NoDefaultCurrentDirectoryInExePath=1` forbids.
- **Behavior:**
  - `tidy.ps1` normalises the project path to its full LONG form once, before anything is derived from it; the tracked list and the swept files are then compared in the same form.
  - `close-unit.ps1` normalises its project path the same way, so the story-close sweep and its own `FullName.Substring($proj.Length)` arithmetic hold for a short-form `-ProjectDir`.
  - The S29 and S33 install-conflict cases compare normalised long paths. The S21 AC5 fixture runs its runner as `.\runtests.cmd` (or by full path), in the fixture's `Test:` line as well as in the direct call.
  - A case that needs a real 8.3 short path generates one (`cmd /c for %I in ("<dir>") do @echo %~sI` on a folder whose name is longer than 8 characters) and calls `Skip-Case` with a reason when the volume has 8.3 names disabled.
  - The suite pins the strict shell for its own process, next to its other two pins: `NoDefaultCurrentDirectoryInExePath=1` and no `.` entry in `PATH`. Measured 2026-11-24: on a machine whose `PATH` holds a literal `.`, cmd.exe runs a bare name from the current folder even with the variable set, so without the pin a bare-name fixture passes there and fails elsewhere.
  - `ratchet.ps1` counts the `Test-Case "..."` definitions of a PowerShell suite as tests. Measured 2026-11-24: its markers (`[Fact]`, `def test_`, `it(`, ...) did not include that shape, so the kit's own `tests` row read 187 while the suite held 308 cases and stayed 187 when a case was added - the kit's own suite was outside its own ratchet.
- **Data / interfaces:** `tidy.ps1`, `close-unit.ps1`, `ratchet.ps1`, `test-kit.ps1`.
- **Dependencies:** none.
- **Acceptance (testable):**
  - [x] AC1: `tidy -Fix -TmpOnly -OlderThanHours 1` run with the 8.3 short form of a project path keeps an old file git tracks under `_tmp\`, removes an old untracked one beside it, and says the tracked file was left alone. The case fails against the 0.61.0 `tidy.ps1`.
  - [x] AC2: a story close through `close-unit.ps1` with `-ProjectDir` in 8.3 short form removes old untracked scratch, keeps the tracked file, and leaves the tree clean.
  - [x] AC3: the S29 and S33 conflict cases report no write when the sandbox profile path is in short form; a seeded real write is still reported.
  - [x] AC4: the S21 AC5 case passes with `NoDefaultCurrentDirectoryInExePath=1` set in the environment and with it unset; the suite sets the variable and drops `.` from `PATH` for its own process, and a case fails if either pin is removed.
  - [x] AC5: the suite's case count is 306 or higher and the ratchet does not report a shrink.
  - [x] AC6: in a fixture project whose suite is a `.ps1` file of `Test-Case "..."` definitions, the ratchet's `tests` count equals the number of definitions; adding one raises it, and removing one is refused as a shrink at the next close.
- **Dev notes:** the same `Resolve-Path` shape is in about 25 kit scripts (`doc-stats.ps1` and `api-surface.ps1` also slice `FullName` by `$proj.Length`); this story fixes the two the review named. The rest is recorded as T46.19. Commits: T47.1 9645bcd, T47.2 3a04f64, T47.3 f2c51e8, T47.4 ba3a609.

### Story S48: The kit's own documents say what the code does - mode, counts, commit trailers, who writes STATUS - and a status-guard refusal is logged   (R34, R38, R14, R19)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a reader of README, CHEATSHEET, SECURITY, SUBAGENTS, CLAUDE.md or an agent file is told nothing the code contradicts, and each corrected claim is held by a suite case so it cannot drift again.
- **Context:** review of 2026-11-24, each item checked against the source it cites:
  - README says Cloud is the default (R34a); `CHEATSHEET.md` lines 1-37 are written for local GPUs and call Qwen "DEFAULT for /build"; `SECURITY.md` says the kit "runs offline".
  - The repo-root `settings.json` is Local-shaped (`ANTHROPIC_BASE_URL` `http://localhost:11434`, `devstral-cc`). It is the installer's TEMPLATE: `install.ps1` step 7 reads it and edits the parsed object for the chosen mode. Nothing says so.
  - `SUBAGENTS.md` line 22 says "ten" agents; `global\agents\` holds 18.
  - `README.md` line 122 describes a `closed:close-unit` commit trailer. It is a STAMP in the story heading in `docs/STORIES.md` (`close-unit.ps1` 380-387); the commit trailers are `UX-reviewed:`, `Playtested:` and `Shrink-accepted:` only (`close-unit.ps1` 1041-1050).
  - `README.md` lines 61 and 124 say `dad gates-smoke` provokes each gate. It provokes three (`dad-gates-smoke.ps1` 5-15).
  - `README.md` line 20 says 270 checks; the suite has 306 cases.
  - `global\agents\librarian-agent.md` lines 8-9 (and CLAUDE.md, kit and templates) say the librarian is the only writer of `docs/STATUS.md`. Its `tools:` line has no Write or Edit, and `close-unit` rewrites the Snapshot through `doc-stats -UpdateStatus`.
  - `dad-status-guard.ps1` does not call `dad-gates-log.ps1`, so its refusals leave no line in `grades\gates-log.jsonl`.
- **Behavior:**
  - README states the real case count, the real trailers and where `closed:close-unit` lives, and names the three gates `gates-smoke` provokes.
  - CHEATSHEET leads with Cloud (the default); everything that applies only to a local GPU sits under one Local-mode section.
  - SECURITY.md says, per mode (Cloud, Hybrid, Local), what leaves the machine and what does not; no unqualified "offline".
  - The root `settings.json` stays where it is (the installer, the package and 49 suite references read it by that name); README and GUIDE say it is the Local-shaped install template and what `install.ps1` changes for Cloud and Hybrid.
  - SUBAGENTS.md gives the real agent count and roster.
  - Every document that names the writer of `docs/STATUS.md` says: the Snapshot is written by `close-unit` through `doc-stats -UpdateStatus`; the narrative sections are composed by librarian-agent and applied by the orchestrator (the main loop); nobody hand-edits the Snapshot.
  - `dad-status-guard.ps1` records each refusal through `dad-gates-log.ps1` as a `block` line (gate id `status-guard`), and stays silent in the log when it allows.
- **Data / interfaces:** `README.md`, `CHEATSHEET.md`, `SECURITY.md`, `SUBAGENTS.md`, `docs/GUIDE.md`, `CLAUDE.md`, `templates/*/CLAUDE.md`, `global/agents/librarian-agent.md`, `global/commands/audit.md`, `dad-status-guard.ps1`, `dad-gates-log.ps1`, `test-kit.ps1`. Not in this story: the product name in gate messages ("DAD-kit" vs DrDad) - a human decision, not tasked yet.
- **Dependencies:** none (S47 first only because both edit `test-kit.ps1`).
- **Acceptance (testable):**
  - [x] AC1: README states the case count as a floor ("more than N checks", N a multiple of 10); a suite case counts the `Test-Case` definitions in `test-kit.ps1` and fails when the real count is not above N or is 50 or more above it. The exact, dated count goes in the CHANGELOG entry. (the CHANGELOG line is written with the 0.62.0 entry)
  - [x] AC2: README does not call `closed:close-unit` a commit trailer; it names the three real trailers, and a suite case checks each named trailer against the strings `close-unit.ps1` writes.
  - [x] AC3: README's gates-smoke text names the gates it provokes, and a suite case fails when that number differs from the provocations in `dad-gates-smoke.ps1`.
  - [x] AC4: in CHEATSHEET the first mode described is Cloud, and "DEFAULT for /build" (or any other default claim for a local model) appears only inside the Local-mode section; a suite case checks both.
  - [x] AC5: SECURITY.md has one statement per mode and no unqualified offline claim; the S34 live-claim case (or a sibling) covers SECURITY.md and CHEATSHEET.md.
  - [x] AC6: README and GUIDE say the root `settings.json` is the Local-shaped install template; a suite case fails if that sentence goes while the file still carries an Ollama base URL.
  - [x] AC7: a suite case fails when the agent count stated in SUBAGENTS.md differs from the number of files in `global\agents\`.
  - [x] AC8: no kit document or agent file calls librarian-agent the "only writer" of STATUS.md; the corrected wording is present in `librarian-agent.md`, the kit CLAUDE.md and every template CLAUDE.md; a suite case checks it.
  - [x] AC9: a commit that hand-marks a story DONE is refused AND leaves a `block` line with gate `status-guard` in `grades\gates-log.jsonl`; an allowed run adds no line.
- **Dev notes:** counts in documents are checked by the suite rather than removed, so a reader still gets a number and the number cannot go stale. README's case count is a checked floor, not an exact figure, so that adding one case does not force a README edit; SUBAGENTS.md's agent count is exact (it changes rarely). The status-guard's gate id in the log is `status-guard`: DESIGN C3b says the `gate` field is not a closed enum, and the unlock that adds it to R38(b)'s list of four writers happened on 2026-11-24 (commit 289d4e4): DESIGN contract C3 now names `dad-status-guard.ps1` as a writer, gate id `status-guard`. Task commits: T48.1 debbf6d, T48.2 6bc6e0c, T48.3 fdecb47, T48.4 cdc4d50, T48.5 9792976, T48.6 567f1f7.

### Story S49: /proto is the recommended path for a small job, checks its own work once before it finishes, and asks about CLI conventions   (R5)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a reader with a small job is pointed at `/proto` instead of the full design -> stories -> taskmap -> build flow; a `/proto` pass does not end on code nobody built or tested; and a command-line prototype does not get its `--help` and exit codes by accident.
- **Context:** requested by the owner on 2026-11-24, as three items: (1) recommend `/proto` for small jobs in the README and GUIDE; (2) give `/proto` one cheap build-test-commit check before it finishes; (3) have `/proto`'s options step ask about CLI conventions such as `--help` and exit codes. Where things stand: `README.md` does not mention `/proto` at all; `docs/GUIDE.md` names it at lines 265 and 418 ("the lightweight alt to /design+/stories", "POCs / quick work") without recommending it for anything; `global/commands/proto.md` is 28 lines - its loop is options -> wait -> record the dated decision -> prototype -> "look at this" note, with no build, no test and no commit anywhere, and its options step (step 1) says only "Propose 2-3 options with tradeoffs; recommend one". The kit's DESIGN has no Epics section (stories are tagged by requirement), so "epic zero" is read here as the kit's own modes, R5, where `/proto` is defined.
- **Behavior:**
  - README and GUIDE each say when to reach for `/proto`: a small job (a script, a one-file tool, a spike, a change that fits in one sitting) where the full flow costs more than the work, what it gives up (no locked contract, no task map, no per-unit grade), and when to switch to `/design` (the job grew past one sitting, or a second person or agent needs the contract).
  - Before `/proto` finishes a pass that changed code, it runs ONE check: the project's `Build:` command, then its `Fast test:` command when CLAUDE.md has one, else its `Test:` command, then a commit of what the pass produced. A red build or red tests means no commit and a plain statement of what failed; a project with no `Test:` line gets the build check and a note that nothing was tested. A test command that exits 0 but reports NO test count is YELLOW (the owner's decision, 2026-11-24): the check still commits, but it warns instead of saying the tests were verified, its result line and its gate-log reason say so, and it writes no "verified" stamp. A run with no test command at all is yellow by the same rule (extended 2026-11-24 after the grade card pointed out that a build-only run was reported better than a run with uncounted tests; the owner may reverse it). HOW the check runs (a prose step in `proto.md`, or one script the command calls) was decided by the owner on 2026-11-24 - the script route: `dad proto-check -Title "<topic>"` (`proto-check.ps1`, `proto-check.cmd`, the shared `verify-lib.ps1`), gate id `proto-check` - since the kit's rule is that a script gate beats a prose instruction.
  - When the thing being prototyped has a command line, the options step asks about its conventions before any code is written: what `--help` / `-h` prints, the exit codes (0 for success, which non-zero codes for which failures), what goes to stdout and what to stderr, and the argument style. The answer is recorded as a dated decision in the design doc like any other.
- **Data / interfaces:** `README.md`, `docs/GUIDE.md`, `global/commands/proto.md`, `test-kit.ps1`; for the check, the script route (decided by the owner on 2026-11-24): `dad proto-check -Title "<topic>"` - `proto-check.ps1`, `proto-check.cmd` and the shared `verify-lib.ps1`, gate id `proto-check`. After `global/commands/proto.md` changes, `install.cmd` must be re-run for a live `/proto` to pick it up (human step).
- **Dependencies:** S48 (it rewrites the same README and GUIDE sections; build this after it).
- **Acceptance (testable):**
  - [x] AC1: `README.md` and `docs/GUIDE.md` each contain a recommendation of `/proto` for small jobs that names what it gives up and when to switch to `/design`; a suite case holds both.
  - [x] AC2: a `/proto` pass that changed code ends with the build and test commands having run and, on green, a commit; on red there is no commit. Held by a suite case on a fixture project (green -> one commit; red build -> none; red tests -> none; no `Test:` line -> build only, YELLOW; a clean exit with no test count -> YELLOW).
  - [x] AC3: `global/commands/proto.md`'s options step names `--help`, exit codes, stdout/stderr and argument style as questions to ASK when the prototype has a command line, and says the answer is recorded as a dated decision; a suite case holds it.
- **Dev notes:** R5 calls `/proto` "build-as-you-go"; AC2 and AC3 add behaviour that sentence does not state, so R5 gets one amending clause at the 0.62.0 unlock (T46.5), on the owner's OK. Not in this story: changing what `/build` or `/spec` do. Task commits: T49.1 1a9be6c, T49.3 2c1b73f, T49.2 cc54362.

<!-- Decisions of the owner, 2026-11-24, answering the questions the 0.62.0 work raised: (1) upgrade-project
     adds the human-gate WIP limit by default, at 10; (3) the product name in user-visible text becomes
     DrDad; (5) /proto's check is a script (T49.2); (6) `quality` stays the local /build recommendation,
     the cloud aliases move to three tiers (Fable 5.2 / Opus 5.5 / Sonnet 5.5, Haiku 5.5 for `fast`) and
     Qwen3.8 27B replaces the model behind `coder`. S50, S51 and S52 carry (1), (6) and (3). -->

### Story S50: upgrade-project adds the human-gate WIP limit when a project has none   (R15, R46)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a project brought up to the current kit is protected against piling new stories on top of finished ones that wait on the human, without anyone having to read an OPTIONAL note.
- **Context:** review of 2026-11-24: "The Human-gate WIP limit is silently off when CLAUDE.md lacks the line; upgrade-project.ps1:435-441 only suggests it." The owner's decision the same day: add it by default, with a limit of 10. Today `upgrade-project.ps1` prints an OPTIONAL note with `- Human-gate WIP limit: 3` and its comment says "Human-in-loop is YOUR section, so the WIP limit is never injected". `close-unit.ps1` and `doc-stats.ps1` read the number with `Human-gate WIP limit\*{0,2}\s*:\s*(\d+)`; no line, or a line without a number, means nothing is enforced. `templates/generic/CLAUDE.md` gives NEW projects `- Human-gate WIP limit: 3`; that stays (a fresh project has no backlog, an upgraded one usually does - which is why the upgrade value is the higher one).
- **Behavior:**
  - When the project's CLAUDE.md has no `Human-gate WIP limit` line, `upgrade-project` adds `- Human-gate WIP limit: 10` under the project's human-in-loop heading (the heading `templates/generic/CLAUDE.md` uses); when that heading is absent it appends the heading and the line at the end of the file. It says what it added and why, and how to change or switch it off.
  - A project that already has the line - any number, or a non-number such as `off` - is left exactly as it is. `- Human-gate WIP limit: off` is the documented way to decline: it has no number, so nothing is enforced, and the next upgrade does not add the line again.
  - The file's line endings and every other byte are preserved (S27); a second run changes nothing.
- **Data / interfaces:** `upgrade-project.ps1`, `templates/generic/CLAUDE.md` (the heading it targets; the template value stays 3), `README.md` / `docs/GUIDE.md` / `CHEATSHEET.md` (one sentence where the limit is described), `test-kit.ps1`.
- **Dependencies:** none.
- **Acceptance (testable):**
  - [x] AC1: upgrading a fixture project whose CLAUDE.md has the heading but no line adds exactly `- Human-gate WIP limit: 10` under it and reports it; `doc-stats -HumanGates` then prints the limit 10.
  - [x] AC2: a project with no such heading gets the heading and the line appended; a project that has the line with another number, or with `off`, is byte-identical after the upgrade; a second upgrade of any of them changes nothing.
  - [x] AC3: an LF file stays LF and a CRLF file stays CRLF.
  - [x] AC4: README, GUIDE or CHEATSHEET says that an upgrade adds the limit at 10 and that `off` declines it.
- **Dev notes:** R46(a) (the limit itself) and R15 (the upgrade path) got one clause each at the 0.62.0 unlock (commit 289d4e4). Task commit: T50.1 95d70ba. The readers (close-unit, doc-stats) accept the same line shapes the upgrade respects - a bullet of - * + or none.

### Story S51: the model guidance is current - three cloud tiers on the newest Claude models, and Qwen3.8 27B behind `coder`   (R9, R21, R34)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a fresh install resolves every alias to a model that is current, the documents recommend what the manifest says, and nothing in the kit names a model id that the manifest does not.
- **Context:** the owner's decisions of 2026-11-24. Cloud ids in `models.json` today: `fast` -> `claude-haiku-4-5`; `dev`, `coder`, `oss`, `gemma` -> `claude-sonnet-5`; `quality` -> `claude-opus-5`; `cloudSmallFast` `claude-haiku-4-5`. Current ids (Anthropic model reference, cached 2026-11-03): `claude-fable-5-2`, `claude-opus-5-5`, `claude-sonnet-5-5`, `claude-haiku-5-5`. Fable 5.2 is priced above Opus and is not offered to an organization on zero data retention. Local: the Ollama library page `https://ollama.com/library/qwen3.8` (fetched 2026-11-24) lists `qwen3.8:27b` - 18 GB, 256K context, text and image input, tools and thinking, updated two weeks earlier; `https://ollama.com/library/qwen3-coder` (fetched the same day) was last updated a year earlier. The owner already has `qwen3.8` pulled. CHEATSHEET and GUIDE call `quality` the default for `/build` while the manifest marks `dev` as the install default and describes `coder` as "recommended everyday /build": the owner's answer is that `quality` is the local `/build` recommendation. Old ids outside history: `models.json`, `install.ps1` (4, among them two hard-coded fall-backs), `test-kit.ps1` (7), `docs/DESIGN.md` (2).
- **Behavior:**
  - `models.json` cloud ids: `quality`, `coder` and `oss` -> `claude-opus-5-5` (`quality` was `claude-fable-5-2` until the owner's decision of 2026-11-27, commit 8fa8d56: Opus 5.5, because of Fable's usage limits; DESIGN R9 records it); `dev` and `gemma` -> `claude-sonnet-5-5`; `fast` -> `claude-haiku-5-5`; `cloudSmallFast` -> `claude-haiku-5-5`. `dev` stays the install default, so a fresh Cloud install runs Sonnet 5.5.
  - `models.json` local: `coder` becomes `qwen3.8-27b-cc` from `qwen3.8:27b` (about 18 GB of weights, the same class as the model it replaces). Its role text says what it is and that it has not yet been measured in the kit's loop; `quality`'s role text says it is the local recommendation for `/build`; no role text calls another model the recommendation for `/build`.
  - The model the manifest no longer names (`qwen3-coder-30b-cc`, from `qwen3-coder:30b`) is recorded in the manifest as retired, so `uninstall -Full` still removes it and `dad doctor` can say it is no longer used - an 18 GB model must not be orphaned silently.
  - `install.ps1`'s hard-coded fall-back ids are the current ones, or better, are read from the manifest only.
  - README, GUIDE, CHEATSHEET (Backend modes and the Local section) and SUBAGENTS describe the lineup as the manifest has it. No alias maps to Fable since 2026-11-27, so the documents carry no Fable caveats.
- **Data / interfaces:** `models.json`, `install.ps1`, `uninstall.ps1`, `sync-models.ps1`, `use-model.ps1`, `dad-doctor.ps1`, `README.md`, `docs/GUIDE.md`, `CHEATSHEET.md`, `SUBAGENTS.md`, `test-kit.ps1`. `docs/DESIGN.md` (2 mentions of the old ids) at the 0.62.0 unlock.
- **Dependencies:** S48 (it rewrote the CHEATSHEET Local section and Backend modes that this story updates).
- **Acceptance (testable):**
  - [x] AC1: every `cloud` id and `cloudSmallFast` in `models.json` is one of `claude-opus-5-5`, `claude-sonnet-5-5`, `claude-haiku-5-5`, mapped as above (no `claude-fable-5-2`); a suite case holds the mapping, and a sandboxed Cloud install writes `claude-sonnet-5-5` as the model and `claude-haiku-5-5` as the small fast model.
  - [x] AC2: no tracked file outside history (CHANGELOG, STORIES, TASKS, archive, grades) names `claude-sonnet-5`, `claude-opus-5` or `claude-haiku-4-5` as a current id, or `qwen3-coder-30b-cc` / `qwen3-coder:30b` except as the retired entry; a suite case holds it.
  - [x] AC3: `sync-models -Report` and `use-model coder` (in a sandbox profile) resolve `coder` to `qwen3.8-27b-cc` in Local and to `claude-opus-5-5` in Cloud; `uninstall -Full`'s removal list (sandboxed) still contains `qwen3-coder-30b-cc`.
  - [x] AC4: CHEATSHEET, GUIDE and README name `quality` as the local recommendation for `/build`, and the existing case `prose never names a model alias or roster count that is not real` passes over all of them.
  - [ ] AC5 (human): on a Local install, a real Claude Code run on `qwen3.8-27b-cc` completes one `/proto` step with a tool call; the result and the harness version are recorded (the same kind of measurement as S16). Until then the documents say "not yet measured".
- **Dev notes:** which Claude model each alias takes, and where Qwen3.8 goes, were the owner's choices among stated options (2026-11-24); `quality` moved from Fable 5.2 to Opus 5.5 on 2026-11-27 (8fa8d56). The kit sets the model id only; the harness talks to the provider. Rescoped 2026-11-30: AC1-AC4 shipped with T51.1 / T51.2 (closed) and are held by the suite cases `S51 AC1`..`S51 AC4` (AC1's table already has `quality = claude-opus-5-5`); models.json, README:266-267, CHEATSHEET:9-10/154-156, GUIDE:410-412 and the manifest's `retired` entry were read to confirm. AC5 measured 2026-12-03 (see docs/TASKS.md T51.3).

### Story S52: the product is called DrDad in everything a user sees, and installs made under the old name keep working   (R8)   <!-- Status: DONE closed:close-unit -->
- **Goal:** no banner, gate message, commit author, managed marker or placeholder path says "DAD-kit"; and a machine or project set up by an older kit is recognised and migrated, not broken.
- **Context:** review of 2026-11-24 ("Gate messages say DAD-kit; the product is DrDad") and the owner's decision the same day to rename. Counted that day: 151 occurrences in 36 tracked files. By kind: (a) text a user reads - `dad.cmd` usage banner, the Stop-hook message in `dad-guard.ps1` ("DAD-kit stop guard: ..." - 291 of the reviewed project's 300 Stop-hook blocks carried it), `install.ps1` and `uninstall.cmd` / `uninstall.ps1` banners and messages, the suite's own banner, `publish-run.ps1`'s index text, script header comments, two GUIDE lines; (b) the git identity `user.name="DAD-kit"`, `user.email="dad-kit@local"` in `close-unit.ps1` (twice), `new-project.ps1`, `upgrade-project.ps1`, `publish-run.ps1`, and the commit subjects `DAD scaffold: initial commit` / `DAD upgrade: baseline commit`; (c) managed markers - the `~/.bashrc` block `# >>> DAD-kit >>>` ... `# <<< DAD-kit <<<` written by `install.ps1` and stripped by `uninstall.ps1`, and the hook header `# DAD-kit pre-commit (dad-hook-version: 2)` written by `install-hooks.ps1`; (d) the dev-path placeholder `C:\Projects\Claude\MCP\DAD-kit` (42 occurrences: `settings.json`, `.mcp.json`, `copilot-hooks.json`, the two template `.mcp.json` files, `install.ps1`, `package-kit.ps1`'s check, CLAUDE.md's convention, the suite); (e) history - CHANGELOG, STORIES, TASKS, grade cards, DESIGN prose - which stays as written. Story S5 renamed the distribution package only ("cosmetic only") and the suite already has the case `the old brand is gone, and pre-rename projects still work` from an earlier rename: read it first, it shows the pattern this story follows. NOT renamed: the command `dad`, the `dad-*.ps1` script names, `DAD_HOME`, `.dad-*` state files - those are the tool's name, not the product's.
- **Behavior:**
  - Every string of kind (a) says DrDad.
  - The git identity is `DrDad` / `drdad@local` and the two commit subjects start `DrDad scaffold:` / `DrDad upgrade:`. Nothing in the kit may depend on the OLD author or subject to recognise its own commits; where something does, it accepts both.
  - Markers: `install.ps1` writes `# >>> DrDad >>>` and REPLACES an existing old-name block instead of stacking a second one; `uninstall.ps1` strips either. `install-hooks.ps1` writes the new header and treats a hook with the old header as its own (it upgrades it; it does not refuse it as foreign).
  - The placeholder becomes `C:\Projects\Claude\MCP\DrDad` everywhere it is written or rewritten, and `install.ps1` still rewrites the OLD placeholder if it meets it in a file it processes.
  - Documents that explained "you will still see DAD-kit inside" (README, PUBLISHING) say what is true after the rename.
- **Data / interfaces:** `dad.cmd`, `dad-guard.ps1`, `install.ps1`, `uninstall.ps1`, `uninstall.cmd`, `install-hooks.ps1`, `close-unit.ps1`, `new-project.ps1`, `new-project.cmd`, `upgrade-project.ps1`, `publish-run.ps1`, `package-kit.ps1`, `dad-doctor.ps1`, `voice.cmd`, `voice.py`, `settings.json`, `.mcp.json`, `copilot-hooks.json`, `templates/_common/.mcp.json`, `templates/unity/.mcp.json`, `global/commands/scaffold.md`, `CLAUDE.md`, `README.md`, `docs/GUIDE.md`, `docs/PUBLISHING.md`, `test-kit.ps1`. `docs/DESIGN.md` (5 mentions) at the 0.62.0 unlock.
- **Dependencies:** S48, S49, S51 (they edit the same documents and scripts; this story goes last so its sweep is final).
- **Acceptance (testable):**
  - [x] AC1: no tracked file outside history contains `DAD-kit` or `dad-kit@local`, except the lines that exist to recognise the old name (each marked with a comment saying so); a suite case holds it and names the allowed lines.
  - [x] AC2: the Stop-hook block message, `dad` with no arguments, and the install and uninstall banners say DrDad (cases on real output).
  - [x] AC3: a unit closed by `close-unit`, a scaffold and an upgrade baseline are authored by `DrDad <drdad@local>`; every existing case that inspects kit commits passes with the new identity.
  - [x] AC4: installing over a profile whose `~/.bashrc` holds an old-name block leaves exactly ONE block, with the new markers; uninstall removes a block of either name; a project hook with the old header is upgraded in place and still runs the scanner and the status guard (sandboxed cases).
  - [x] AC5: `install.ps1` rewrites both the new and the old placeholder to the real location; the packaged kit carries the new placeholder; a sandboxed install leaves no placeholder of either name in the installed settings.
- **Dev notes:** R8 names the installer; the rename is recorded there at the 0.62.0 unlock. Commits already in a project's history keep their old author - history is not rewritten. Task commits: T52.1 b51bb57, T52.2 deccbdf, T52.3 f6daca2, T52.4 10d75ad. Checked in git history (2026-11-25): the version-2 hook header first appears in commit ddeb376 (0.60.0), which already wrote the status-guard lines, so no kit ever wrote a v2 hook without the guard and the header-only rename cannot leave a project unguarded.

<!-- 0.63.0 (2026-11-25): recommendation 2 of the external review of 2026-11-24 - a LOCKED design is changed
     through a proposal, not by unlocking it. Requirements R49-R52 and contract C7 (design commit c2ea0cc).
     The owner's decisions of 2026-11-25: the apply runs at a console only, and close-unit warns but never
     refuses. S53 is the walking skeleton; S54-S57 extend it. Every case runs on a fixture project in a
     sandbox (R35), never on this repo's own design.
     2026-11-26: the 17 open questions these stories raised were answered by the owner, with twelve
     follow-ups (docs/TASKS.md, Open questions, points 1-29), and the design was amended and re-locked
     (commit 588a145). The stories state the decided behaviour and no longer cite those questions. -->

### Story S53: Walking skeleton - one MODIFIED requirement travels from a proposal through `dad change-impact` and `dad change-apply` into a LOCKED design   (R49, R50, R51)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the change flow exists end to end, however narrow: on a fixture project a proposal with ONE `### MODIFIED R<n>` is validated, gets its `Base:` and its Impact block, and is applied - the design holds the new text and its stamp, is LOCKED again, the folder is archived and there is one commit. Every later story widens something that already runs.
- **Context:** review of 2026-11-24, recommendation 2, and the owner's decisions of 2026-11-25 (R49-R52, C7; the apply is console-only) and answers of 2026-11-26 (the amended R49-R52 and C7; docs/TASKS.md, Open questions, points 1-29). Today the only way to change a LOCKED design is to unlock it through `/design`; nothing computes what a change touches and nothing ties a changed requirement to the reason it changed. Pieces that exist and are reused, not rewritten: the console check of `source-tier.ps1` (`[Console]::IsInputRedirected`, refusal with exit 3 and "NOT changed"), `source-stats.ps1 -LockCheck`, the reindex behind `dad reindex`, the requirement-line pattern the ratchet counts (C7 "Item boundaries"), and the roll-back idea of `close-unit.ps1` (R42). `dad.cmd` runs `<subcommand>.cmd` from its own folder, so two new wrappers are all the dispatch needs.
- **Behavior:**
  - `dad change-impact <name> [-ProjectDir <dir>]` first refuses a `<name>` that is not lowercase kebab-case (`^[a-z0-9]+(-[a-z0-9]+)*$`, C7 "Name") - before any file is read. It then reads `docs/changes/<name>/proposal.md` (C7 format), finds the design named by its `Design:` line, and for each `### MODIFIED R<n>` locates the item by C7's requirement boundary. Valid here means: the id exists in the design and the operation carries the item's text. On a valid proposal it writes the `Base:` line (C7 hash) under an operation heading that has none - a `Base:` line that is there is never rewritten - and the Impact block between the two markers - always C7's five lines in C7's order (`Affected ids:`, `Stories citing them:`, `Tasks citing them:`, `DONE work to review:`, `No story covers:`), a list that is empty written `none`, an id cited only as a whole word (C7 "Format") - and exits 0. On an invalid or a stale proposal it exits 1, the faults go to the console and it writes NOTHING: the proposal is byte-identical (R50). The proposal file is the only thing it ever writes.
  - `dad change-apply <name> [-ProjectDir <dir>]` validates first and asks last (R51; C7 "Order"). (1) The same name check, before any file is read. (2) Every other refusal, each changing nothing and naming its cause. This story builds the ones its one path cannot work without: the project is not a git repository (there is no `-NoCommit`); the design's `Status:` is not LOCKED (a DRAFT design is edited through `/design`, and the message says so - R51); the proposal is invalid; the MODIFIED operation has no `Base:` line (the message names the id and says to run `dad change-impact <name>` first). The rest of R51's list is S54. (3) The console check: when its input is not a console it says that nothing was changed and how the owner runs it, and exits non-zero - as `source-tier.ps1` does. (4) Only then does it show what will change (id, old text, new text) and ask.
  - On yes it does seven things in this order, and all seven are ONE function in `change-apply.ps1` (C7 "Test seam"): it writes the design (unlock, replace the item with the proposal's text, add ONE line `Amended <date> (human), change <name>.` at the item's continuation indent - the indent of the text's second line when it has one, else the width of the first line's bullet-and-checkbox prefix, 6 spaces for `- [ ] R2:`); runs `source-stats -LockCheck`; re-locks - the design's `Status:` line is then byte-identical to the line before the apply, with no new stamp; rewrites the proposal's `Status:` as `APPLIED <date> (human)`; moves the folder to `docs/changes/archive/<date>-<name>/`; reindexes, after the move; and makes ONE commit with the subject `change <name>: <ids>` - the ids in the order of the proposal's operation headings, each followed by its operation word in lower case (`change export-json: R2 modified` for this story's fixture) - and the kit identity `DrDad <drdad@local>`. It ends by printing `/change follow-up <name>` as the next step (the command behind that line is S57).
  - Test seam: a case dot-sources `change-apply.ps1` and calls that one function. No flag and no environment variable reaches the yes path; the refusal case still covers the console check itself.
  - Scope fence: a proposal that holds an ADDED, a REMOVED or a contract id is refused WHOLE by both scripts with a message that says so - never applied in part. S54 and S55 lift the fence.
  - Release bookkeeping (CLAUDE.md "Working agreement"; retro of 2026-11-25): this story bumps `VERSION` and the README banner to 0.63.0 and opens `## 0.63.0 - in progress` at the top of `CHANGELOG.md` with its own paragraph. S54-S57 each add their paragraph before their story-level close; the last of them replaces `in progress` with the release date.
- **Data / interfaces:** new in the kit root, beside `source-tier.*`: `change-impact.ps1`, `change-impact.cmd`, `change-apply.ps1`, `change-apply.cmd`. Called: `source-stats.ps1`, the reindex wrapper. Read: the design named by `Design:`, `docs/STORIES.md`, `docs/TASKS.md`. Written: the proposal (impact); the design, the proposal's `Status:` line, the folder move, the index and one commit (apply). Also `VERSION`, `README.md`, `CHANGELOG.md`, `test-kit.ps1`.
- **Dependencies:** none in the backlog. The test seam is decided (C7 "Test seam"; the owner, 2026-11-26), so no AC waits on anything.
- **Acceptance (testable):** every case builds its own fixture in a sandbox: a git repository with a LOCKED `docs/DESIGN.md` holding C7's example requirements R2 and R3, a STORIES.md with `S1 ... (R2)` DONE, a TASKS.md with open T2.1 `Refs: R3`, and `docs/changes/export-json/proposal.md` with one `### MODIFIED R2`.
  - [ ] AC1: `dad change-impact export-json` exits 0; the proposal now has `Base: 157297728351` under `### MODIFIED R2` (C7's own vector for `- [x] R2: **Export.** The tool exports CSV.`) and, between the markers, exactly five lines in this order: `Affected ids: R2 (modified)`, `Stories citing them: S1 (DONE) cites R2`, `Tasks citing them: none` (T2.1 cites R3, which this proposal does not touch), `DONE work to review: S1`, `No story covers: none`; the design, STORIES.md and TASKS.md are byte-identical; a second run leaves the proposal byte-identical.
  - [ ] AC2: `dad change-apply export-json` on the valid proposal with redirected input (`'y' | ...`, from cmd.exe and from PowerShell) says that nothing was changed and how the owner runs it, and exits non-zero; the design, the proposal and the folder are byte-identical and there is no new commit. The `param()` block of `change-apply.ps1` declares the name and `-ProjectDir` and nothing else (no flag reaches the yes path).
  - [ ] AC3: a case dot-sources `change-apply.ps1` and calls the one function that holds the steps after the answer (C7 "Test seam"): the design holds the proposal's R2 text followed by exactly ONE line `Amended <today> (human), change export-json.` at the continuation indent (6 spaces here - the text has one line, so the width of its `- [ ] ` prefix; with a second line in the proposal's text, that line's indent), R3 is untouched, and the design's `Status:` line is byte-identical to the line before the apply (LOCKED); the output shows that `source-stats -LockCheck` and the reindex ran, and ends with `/change follow-up export-json` as the next step.
  - [ ] AC4: after AC3's apply `docs/changes/export-json/` is gone, `docs/changes/archive/<today>-export-json/proposal.md` exists with `Status: APPLIED <today> (human)`, the repository has exactly ONE commit more than before - subject `change export-json: R2 modified`, author `DrDad <drdad@local>` - that commit holds the amended design and the moved folder, and the working tree is clean.
  - [ ] AC5: a proposal holding `### ADDED R4`, `### REMOVED R3` or `### MODIFIED C1` is refused whole by both scripts (non-zero exit, a message naming the unsupported operation) - by the apply with plain redirected input too, because the refusals come before the console check; nothing is written to the design or to the proposal.
  - [ ] AC6: `dad change-impact` and `dad change-apply` reach their scripts through `dad.cmd` from cmd.exe and from PowerShell with the script's exit code (the existing wrapper case T46.23 (j) passes with the two new wrappers); `VERSION`, the README banner and the first release heading of `CHANGELOG.md` all say 0.63.0.
  - [ ] AC7: each of these is refused with plain redirected input - non-zero exit, a message naming the cause, the design, the proposal and the folder byte-identical, no new commit: `dad change-impact Export-Json` and `dad change-apply Export-Json` while the valid `docs/changes/export-json/` exists (the name is not lowercase kebab-case; the refusal comes before any file is read, so the existing folder does not help); `dad change-apply export-json` on a copy of the fixture without its `.git` folder (the message says it is not a git repository); `dad change-apply export-json` on a fixture whose design `Status:` line says DRAFT, committed (the message says the design is not LOCKED and names `/design`); `dad change-apply export-json` on the proposal with its `Base:` line deleted (the message names R2 and says to run `dad change-impact export-json` first).
  - [ ] AC8: `dad change-impact` on a proposal with one `### MODIFIED R9` (an id the design lacks) exits 1 and names R9 on the console; the proposal is byte-identical - no `Base:` line and no Impact line was written - and so are the design, STORIES.md and TASKS.md. (The stale case of the same rule is S54 AC8.)
- **Dev notes:** how the suite handles `dad source-tier`'s console check today: it pipes `'y'` into the command, which makes `[Console]::IsInputRedirected` true, and asserts exit 3, the text `NOT changed` and a byte-identical ledger (cases "0.61.0 #17" and "T46.23 (a)"). It tests the REFUSAL only - the yes path of `source-tier.ps1` is never run by the suite. The seam for the apply is decided (the owner, 2026-11-26; C7 "Test seam"): everything after the answer is ONE function in `change-apply.ps1`, and a case dot-sources the script and calls it. There is no flag and no override variable in the manner of `DAD_ASSUME_ELEVATED` - R51 exists so that a model cannot approve its own change. What follows from that: dot-sourcing the script must define the function without running the script's body; the seam proves the apply and not the prompt line, so the question itself and an answer other than yes are not reached by any case (AC2 covers the console check). The order is part of the contract, not a detail: every refusal before the console check, and after yes the Status rewrite and the move BEFORE the reindex (C7 "Order" steps 5-11). The case that runs the real reindex needs the built server, so under `-SkipBuild` it reports SKIP (S21), never PASS. Not in this story: ADDED, REMOVED, the remaining refusals of R51 and the undo (S54); contracts (S55); the `/change` command and the documents (S56); findings, the close WARN and `/change follow-up <name>` (S57).

### Story S54: ADDED and REMOVED requirements, every validity rule of R50 and every refusal of R51 - the apply is all or nothing   (R49, R50, R51)   <!-- Status: DONE closed:close-unit -->
- **Goal:** C7's worked example runs exactly as written - one MODIFIED, one ADDED and one REMOVED requirement - and every case in which the design must NOT change leaves the design, the proposal and the folder byte-identical.
- **Context:** review of 2026-11-24, recommendation 2; the owner's decisions of 2026-11-25 and answers of 2026-11-26 (the amended R50, R51 and C7). S53 applies a MODIFIED requirement and fences everything else off. R50 lists what valid means; R51 lists the refusals - all of them before the console check and the question - and the undo; C7 pins the tombstone line, the order REMOVED -> MODIFIED -> ADDED, the stamp rule, six invariants and one counter-example that MUST refuse (a stale `Base:`). C7 also warns that a line inside a fenced code block must never be taken for the start of an item - the kit's own design carries requirement-shaped lines in its examples.
- **Behavior:**
  - `dad change-impact` validates all of R50: every MODIFIED and REMOVED id exists in the design and is not a tombstone (a MODIFIED would bring a removed id back; the fault names the id); the text of a MODIFIED or an ADDED begins with the item line of its OWN id - the requirement bullet of the `R<n>` the operation names, never another's (the fault names the id); every ADDED id is free - not in use and not a REMOVED tombstone (C7 invariant ii) - and it need NOT be the next free one (the next free id is what `/change` suggests, not a validity rule); MODIFIED and ADDED carry the item's full text; REMOVED carries a `Reason:` and a `Migration:`; no id appears in two operations; any level-3 heading under `## What changes` that is not exactly `### MODIFIED <id>`, `### ADDED <id>` or `### REMOVED <id>` is an error. On a valid proposal it writes `Base:` under a MODIFIED or REMOVED heading that has none, and the Impact block gains `(removed)` and `(added)`; its forms are C7's ("Format"): all five lines always, an empty list written `none`, entries separated by a comma and a space with one entry per unit and id, `Affected ids` ordered R before C, then by number, then by letter - not in the order of the operation headings - `No story covers:` listing only the ADDED ids that no story heading cites, and an id cited only as a whole word. It works in a project that is not a git repository.
  - A `Base:` line that is there is never rewritten. When it no longer matches the design the proposal is STALE: `dad change-impact` KEEPS the line, names the id and exits 1. A rebase is the author's act by hand - re-read the item, rewrite the proposal's text, delete the old `Base:` line, and the next run writes a new one; there is no `-Rebase` switch. On an invalid or a stale proposal it writes NOTHING: the proposal is byte-identical and the faults go to the console.
  - `dad change-apply` applies REMOVED, then MODIFIED, then ADDED. REMOVED: the item becomes the ONE line `- R<n>: REMOVED <date> (human), change <name>: <Reason> Migration: <Migration>`. ADDED: the item is inserted directly after the last line of the last requirement, with no blank line before it, followed by `Added <date> (human), change <name>.` at the continuation indent found by S53's rule (the indent of the text's second line, else the width of the bullet-and-checkbox prefix). The commit subject lists every id in the order of the proposal's operation headings (`change export-json: R2 modified, R4 added, R3 removed`).
  - Stamps (C7 "Stamp lines"): a stamp line - a line of the exact shape the apply writes, `Amended <date> (human), change <name>.` or `Added <date> (human), change <name>.` - is not part of the text a proposal contributes. The apply strips every stamp line the proposal's text carries and writes exactly ONE, for this change; every other line is written verbatim, a hand-written provenance line of another shape included. The `Base:` hash is of the item AS IT STANDS in the design, a stamp line from an earlier apply included.
  - It refuses, changing nothing and naming the cause, BEFORE the console check and the question (C7 "Order" steps 1-2), so a caller whose input is not a console is still told why: a `<name>` that is not lowercase kebab-case (both scripts, before any file is read), a project that is not a git repository and a design whose `Status:` is not LOCKED (all three built in S53); an invalid proposal; a MODIFIED or REMOVED operation with no `Base:` line (the message names the id and says to run `dad change-impact <name>` first); a recomputed `Base:` that differs from the proposal's (it prints which id is stale); an ADDED id that has been taken; an archive folder `docs/changes/archive/<date>-<name>/` that already exists; a design file with uncommitted changes.
  - Undo: a failure at any step after the answer - `source-stats -LockCheck` fails, the Status rewrite or the move fails, the reindex fails, the commit is refused - puts the design, the proposal (`Status: PROPOSED` again) and the folder (back in `docs/changes/<name>/`, no archive folder) back byte for byte, with the design LOCKED and no commit left behind.
  - Neither script takes a line inside a fenced code block of the design for the start of an item.
  - The S53 fence is lifted for ADDED and REMOVED requirements; a contract id stays fenced until S55.
- **Data / interfaces:** `change-impact.ps1`, `change-apply.ps1`, `ratchet.ps1` (read by a case, not changed - the requirement count), `CHANGELOG.md` (this story's paragraph under `## 0.63.0 - in progress`), `test-kit.ps1`.
- **Dependencies:** S53 (the function seam, the name check, the git and missing-`Base:` refusals, the order of the run).
- **Acceptance (testable):** fixtures as in S53, with the proposal of C7's worked example unless a case says otherwise.
  - [ ] AC1: after `dad change-impact export-json` the proposal has `Base: 157297728351` under MODIFIED R2 and `Base: 919208939e85` under REMOVED R3, and the Impact block holds C7's five lines exactly (`Affected ids: R2 (modified), R3 (removed), R4 (added)` ... `No story covers: R4`).
  - [ ] AC2: after the apply the design's requirement lines are C7's five result lines with today's date - R2 with its `Amended` line, the one-line R3 tombstone, R4 with its `Added` line, in that order; the count of lines matching the ratchet's requirement pattern is 2 before and 3 after (it never drops); the design's `Status:` line is byte-identical to the line before the apply; the folder is `docs/changes/archive/<today>-export-json/` with `Status: APPLIED <today> (human)` in its proposal; there is ONE new commit, subject `change export-json: R2 modified, R4 added, R3 removed`, author `DrDad <drdad@local>`; the output ends with `/change follow-up export-json`.
  - [ ] AC3: each of these proposals makes `dad change-impact` exit 1 and name the fault on the console, with the proposal itself, the design, STORIES.md and TASKS.md byte-identical (nothing is written - no `Base:` line, no Impact line): MODIFIED of an id the design lacks; REMOVED of one; ADDED of an id in use; ADDED of an id that is a tombstone; MODIFIED with no text; ADDED with no text; REMOVED with no `Reason:`; REMOVED with no `Migration:`; one id under two operations; `### RENAMED R2`; `### Modified R2`; `### MODIFIED  R2` (two spaces); `### MODIFIED R2` whose text begins with the bullet of R3 (R2 is named); `### ADDED R4` whose text begins with the bullet of R2 (R4 is named); and, on a fixture design in which R3 is already the one-line tombstone of an earlier change, `### MODIFIED R3` and `### REMOVED R3` (each names R3).
  - [ ] AC4: the apply refuses with PLAIN REDIRECTED INPUT (the refusals come before the console check) - the output names the cause and not merely the missing console, non-zero exit, design + proposal + folder byte-identical, no new commit - for: an invalid proposal; R2 edited in the design after the impact run (the output names R2 as stale - C7's counter-example); R4 added to the design after the impact run; the `Base:` line deleted under `### REMOVED R3` (the output names R3 and says to run `dad change-impact export-json` first); an existing `docs/changes/archive/<today>-export-json/`; a design file with an uncommitted edit; a fixture without its `.git` folder; and, for BOTH scripts, the names `Export-Json`, `export_json` and `export--json` (not lowercase kebab-case - refused before any file is read).
  - [ ] AC5: undo, through S53's function seam - with the fixture's design citing a source that `source-stats -LockCheck` blocks, the apply ends non-zero with the design byte-identical and LOCKED, the proposal byte-identical with `Status: PROPOSED` in `docs/changes/export-json/`, no archive folder and no new commit; the same holds when the commit itself is refused (a fixture pre-commit hook that exits 1) - the last step, so the Status rewrite and the move are both taken back.
  - [ ] AC6: fenced lines - a fixture design that carries, inside a fenced block, a line `- [x] R2: decoy` ABOVE the real R2: the `Base:` is the real item's hash, the apply changes the real item, and the fenced line is byte-identical afterwards.
  - [ ] AC7: boundaries - a multi-line requirement (continuation lines, then a blank line, then `## Contracts`): the `Base:` covers the continuation lines and not the trailing blank line; the same design saved with CRLF gives the same `Base:` (C7: trailing whitespace removed, lines joined with LF).
  - [ ] AC8: stale at a second impact run - R2 edited in the design after `dad change-impact export-json`: a second run exits 1, names R2, keeps the line `Base: 157297728351` and leaves the proposal byte-identical. After the author's rebase by hand (the proposal's R2 text rewritten, the old `Base:` line deleted) the next run writes a new `Base:` and exits 0. `dad change-impact` gives the same results on a fixture without its `.git` folder.
  - [ ] AC9: an ADDED id that is free but not the next free one is VALID - C7's example with `### ADDED R7` in place of R4: `dad change-impact` exits 0 with `R7 (added)` and `No story covers: R7`, and the apply inserts R7 after the last requirement with its `Added` line.
  - [ ] AC10: stamps - after AC2's apply a second change modifies R2. Its `Base:` is the hash of R2 as it stands, the line `Amended <today> (human), change export-json.` included (it differs from the hash of R2's first line alone). Its text repeats that `Amended` line and carries one hand-written line of another shape: after the apply R2 carries exactly ONE stamp line, the one of the second change, and the hand-written line is there verbatim.
  - [ ] AC11: the Impact block's forms (C7 "Format"), on a fixture with requirements R2, R3, R10 and R20, a DONE story S1 whose heading cites `(R2, R3)`, a story S2 whose heading cites `(R20)`, and a proposal whose operation headings stand in the order MODIFIED R10, MODIFIED R3, MODIFIED R2: the block reads `Affected ids: R2 (modified), R3 (modified), R10 (modified)` (by id, not by heading order), `Stories citing them: S1 (DONE) cites R2, S1 (DONE) cites R3` (one entry per unit and id; S2 is not listed - `R20` does not cite `R2`), `Tasks citing them: none`, `DONE work to review: S1`, `No story covers: none`. With C7's example and a story heading that cites R4 the last line is `No story covers: none`; with two ADDED ids of which a story heading cites one, it lists the other only. An ADDED item is inserted with NO blank line between the last line of the last requirement and its own first line, in a design with a blank line after the last requirement and in one without.
- **Dev notes:** the refusals come before the console check (R51; C7 "Order"), so AC4 needs no seam - and a model can read WHY its proposal cannot be applied; only AC2, AC5, AC9 and AC10 go through S53's function seam. An apply that writes a CRLF design keeps its line endings, as S27 did for `upgrade-project`. An item shows its latest change only: the stamp of an earlier change is stripped even when the proposal's text repeats it, and the earlier changes are in git and in the archive folders (C7 "Stamp lines"). Because the hash covers the stamp, any apply that touched an item makes every other proposal's `Base:` for it stale - that is the refusal that catches two proposals on one id (C7 "Out of scope"). The order after yes is: write the design, lock check, re-lock, Status rewrite, move, reindex, commit - the undo has to take back whichever of them ran. Every refusal and the undo ship with their case in the same task (the kit's rule: a fix or a feature ships with a suite case).

### Story S55: Contracts and lettered sub-contracts go through the same proposal - MODIFIED, ADDED and REMOVED by contract id   (R49, R50, R51)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a pinned contract is changed the way a requirement is: by its stable id, with a `Base:`, a stamp, and nothing applied in part.
- **Context:** review of 2026-11-24, recommendation 2; the owner's decisions of 2026-11-25 and answers of 2026-11-26. R49 names three kinds of stable id - `R<n>`, `C<n>`, `C<n><letter>`. C7 "Item boundaries": a contract item starts at its heading (`### C<n>:` or `#### C<n><letter>:`) and runs to the line before the next heading of the same or a higher level, without trailing blank lines, so a `### C<n>` item includes its lettered sub-contracts and ends at its last line that is not blank. Split from S54 on purpose: the requirement path does not have to wait for the contract path. The four points about contracts that were open on 2026-11-25 are decided and pinned in C7 - how a proposal carries a contract's text (one fence), where the stamp sits, where an ADDED item goes, what a REMOVED contract leaves and what becomes of its sub-contracts - with a second worked example (change `json-lines`) that this story's cases take their expected text from. The story is not blocked.
- **Behavior:**
  - In the proposal the text of a MODIFIED or ADDED contract is ONE fenced code block under the operation heading, the contract's own heading line included (`### C<n>: ...` or `#### C<n><letter>: ...`). The fence opens with a line of three or more backticks and is closed by the NEXT line of exactly that many; backticks only, never tildes; when the contract's text holds a fence, the outer one has more backticks than any inside it; `/change` always writes four. A line inside a fence is never a heading, so C7's rule on level-3 headings under `## What changes` is unchanged. Requirements stay unfenced.
  - `dad change-impact` finds a contract item by C7's contract boundary, validates it by the rules of R50, and writes its `Base:` over the whole item (for a `### C<n>`, its lettered sub-contracts included), trailing blank lines excluded. Contract validity (R50; C7 "Validity of contract ids"): an ADDED `C<n><letter>` needs a parent `C<n>` that exists and is not a tombstone; no lettered id under a tombstoned `C<n>` is ever free; a proposal that names both a contract and one of its own sub-contracts is INVALID and the fault names both ids; a MODIFIED or ADDED whose fence does not begin, as its first line, with the heading of its OWN id is INVALID, and so is a MODIFIED or REMOVED that names a tombstone (each fault names the id). As in S54, an invalid or a stale proposal gets exit 1 and nothing written.
  - `dad change-apply`, MODIFIED: the item is replaced by the content of the proposal's fence, verbatim but for stamp lines, and the stamp is the line directly under the item's heading - a column-0 bullet `- Amended <date> (human), change <name>.`, above the Status bullet. For a `### C<n>` the stamp sits under the parent's heading and not in a sub-contract.
  - ADDED: the fence's content is inserted with `- Added <date> (human), change <name>.` directly under its heading. An ADDED `C<n><letter>` goes at the END of its parent `### C<n>` item - after the parent's last sub-contract, or after the parent's own body when it has none. An ADDED `C<n>` goes after the last `### C` item of the Contracts section. Position is by place in the file, not by letter order. In both cases the inserted item goes DIRECTLY after the previous item's last line that is not blank: the apply puts no blank line before it, so an item inserted after one the apply did not touch follows it with none.
  - REMOVED: the heading stays and the body becomes ONE line, a column-0 bullet that does not repeat the id: `- REMOVED <date> (human), change <name>: <Reason> Migration: <Migration>`. The lettered sub-contracts of a REMOVED `### C<n>` go with it and the line names them after the change name: `- REMOVED <date> (human), change <name>, with C1a, C1b: <Reason> Migration: <Migration>` - the `, with ...` part only when there were sub-contracts.
  - Blank lines after an item belong to no item: the apply leaves exactly ONE blank line between an item it wrote or inserted and the next heading, whatever stood there before. The order, the refusals, the undo, the stamp stripping and the commit subject (`change json-lines: C1b modified, C1c added, C2 removed`) are those of S54.
  - A fenced code block inside a contract never yields an item: a `### C<n>:` line or a requirement-shaped line inside a fence is text (the kit's own C7 holds both).
  - The S53 fence is gone: a proposal may mix requirement and contract operations.
- **Data / interfaces:** `change-impact.ps1`, `change-apply.ps1`, `CHANGELOG.md` (this story's paragraph), `test-kit.ps1`.
- **Dependencies:** S54 (the order of the run, the refusals, the undo, the stamp rule, the commit subject).
- **Acceptance (testable):** fixture: the S53 project with a `## Contracts` section holding the four contracts of C7's second worked example exactly as written there - `### C1: Export file`, `#### C1a: CSV dialect`, `#### C1b: JSON shape`, `### C2: Import file`, no blank line between them - then one blank line and `### C3: Notes`, whose body holds a fenced block with a `### C5:` line and a `- [x] R2:` line. Applies go through S53's function seam.
  - [ ] AC1: C7's second example, the proposal `json-lines` (MODIFIED C1b, ADDED C1c, REMOVED C2; four-backtick fences). After `dad change-impact json-lines` the `Base:` under MODIFIED C1b is the hash of C1b's three lines, from `#### C1b: JSON shape` to `- **Decision:** one array of objects.`, and the one under REMOVED C2 the hash of C2's two lines; the same fixture with extra blank lines after C1b or after C2 gives the same two hashes. After the apply the lines from `### C1: Export file` to C2's body line are C7's result text exactly, with today's date: `- Amended <today> (human), change json-lines.` directly under `#### C1b: JSON shape` and above its Status bullet; one blank line, then `#### C1c: Line ending` with `- Added <today> (human), change json-lines.` under it; one blank line, then `### C2: Import file` over the ONE line `- REMOVED <today> (human), change json-lines: importing moved to a separate tool. Migration: use csv2db.`; exactly one blank line before `### C3:`; no blank line added after C1a; C1's own lines, C1a and C3 byte-identical. ONE commit, subject `change json-lines: C1b modified, C1c added, C2 removed`, author `DrDad <drdad@local>`.
  - [ ] AC2: MODIFIED `C1` - the `Base:` covers `### C1:` through C1b's last line that is not blank; the proposal carries the new text in one fence that begins with the `### C1: ...` line and holds the `#### C1a:` and `#### C1b:` lines; the apply replaces the whole item with the fence's content, with `- Amended <today> (human), change <name>.` directly under the `### C1:` heading and no stamp under either sub-contract. A three-backtick fence around a contract text that holds no fence is valid; the same `### C1: ...` text with no fence around it is invalid (a level-3 heading that is not an operation heading), exit 1.
  - [ ] AC3: REMOVED `C1` (same Reason and Migration as the example) - the `### C1: Export file` heading stays over the ONE line `- REMOVED <today> (human), change <name>, with C1a, C1b: importing moved to a separate tool. Migration: use csv2db.` and the `#### C1a:` and `#### C1b:` headings are gone. Tombstones are never free: after it `### ADDED C1`, `### ADDED C1a` and `### ADDED C1d` are each invalid, and after AC1's apply `### ADDED C2` and `### ADDED C2a` are (exit 1, the id named, nothing written). A tombstone is neither modified nor removed: after AC1's apply `### MODIFIED C2` and `### REMOVED C2` are each invalid (exit 1, C2 named, nothing written).
  - [ ] AC4: ADDED `C4` lands after the last `### C` item (C3) with `- Added <today> (human), change <name>.` directly under its heading; ADDED `C3a` (its parent has no sub-contract) lands after C3's own body, fenced block included; ADDED `C6` is valid although C4 is free; ADDED of a lettered id whose parent contract the fixture does not hold (the case builds the id from a contract number above the fixture's highest) is invalid - the parent does not exist (exit 1, nothing written).
  - [ ] AC5: the fenced `### C5:` and `- [x] R2:` lines inside C3 are never taken for items - `MODIFIED C5` is "id not in the design" (exit 1), and a MODIFIED R2 changes the real R2 while the fenced line stays byte-identical.
  - [ ] AC6: a stale contract `Base:` (C1b edited in the design after the impact run) makes the apply refuse with plain redirected input and name C1b; a proposal mixing MODIFIED R2 with MODIFIED C1b applies both in ONE commit (subject `change <name>: R2 modified, C1b modified`), or neither. The Impact block's forms hold for contract ids (C7 "Format"): a proposal whose headings stand in the order MODIFIED C1b, MODIFIED R2 gets `Affected ids: R2 (modified), C1b (modified)` (R before C); and with a story whose heading cites `C1a` and a proposal that modifies C1 alone, that story is not listed - `C1a` does not cite `C1` - and `Stories citing them:` reads `none`.
  - [ ] AC7: C7's counter-example - a proposal with both `### MODIFIED C1` and `### MODIFIED C1b`: `dad change-impact` names C1 and C1b, exits 1 and leaves the proposal byte-identical. The same result, with the one id named, for `### MODIFIED C1b` whose fence begins with the `#### C1a: CSV dialect` heading (C1b is named) and for `### ADDED C1c` whose fence begins with the `#### C1b: JSON shape` heading (C1c is named).
  - [ ] AC8: after AC1's apply a second change modifies C1b: its `Base:` covers the `- Amended <today> (human), change json-lines.` bullet; its fence repeats that bullet; after the apply C1b carries exactly ONE stamp bullet, the one of the second change, directly under its heading, and still exactly one blank line before `#### C1c:`.
- **Dev notes:** every rule here is C7's as amended on 2026-11-26 ("Format", "Item boundaries", "Validity of contract ids", "Stamp lines", "What apply writes, CONTRACTS") and the expected text is its second worked example; the `| ` gutter in the design's example is NOT part of the fixture files. The `Base:` values of that example are not worked out in C7 ("<12 hex digits>"), so the case computes them from the item's lines by C7's hash rule, with a hash routine of its own and not by calling the script under test. The Impact block needs no new rule: a story heading or a task `Refs:` line cites `C<n>` the same way it cites `R<n>`. Until this story is built, a change to a contract of the kit's own LOCKED design still goes through `/design`.

### Story S56: `/change` writes a proposal and leaves the design LOCKED - the command file, the documents and the inventory   (R49)   <!-- Status: DONE closed:close-unit -->
- **Goal:** someone who needs to change a LOCKED design has one command for it, can find it in every document that lists commands, and an uninstall removes it again.
- **Context:** review of 2026-11-24, recommendation 2; the owner's decisions of 2026-11-25. After S53-S55 the two scripts work on a proposal somebody wrote by hand; R49 gives the writing to `/change`, which "touches nothing else: the design stays LOCKED, STORIES and TASKS are not edited, `/build` goes on". The kit keeps its command list in several places a suite case already checks: `uninstall.ps1`'s `$commands` array ("uninstall.ps1 lists every command (and no ghosts)"), the frontmatter ("each command has description frontmatter"), and README / GUIDE naming what a release added (the case "T46.18: README or GUIDE names every command and gate ...").
- **Behavior:**
  - `global/commands/change.md`: for `/change <summary>` the model picks the `<name>` - short, lowercase kebab-case (`^[a-z0-9]+(-[a-z0-9]+)*$`: lower-case letters, digits, single hyphens), two to four words from the summary - and STATES it before writing. When `docs/changes/<name>/` already exists it writes nothing and stops: an existing proposal is never overwritten or merged into. Otherwise it writes `docs/changes/<name>/proposal.md` in the format of C7: `# Change: <name>`, `Status: PROPOSED`, `Design:`, `Created:`, `## Why` (one to three sentences), `## What changes` with one level-3 operation heading per stable id, and `## Impact` with the two markers. A requirement's text is written unfenced; a contract's text in ONE fence of four backticks, its own heading line included (C7 "Format"). It then runs `dad change-impact <name>` and relays what it reported. It edits no other file.
  - The command states R49's rules where the model reads them: three operations on a stable id and no RENAMED (a new title is a MODIFIED); MODIFIED carries the COMPLETE new text, never a diff; for an ADDED it suggests the next free id (any free id is valid); REMOVED carries a Reason and a Migration; the Goal, the security decisions, the epics and the solution architecture are out of a proposal's reach and go through `/design`.
  - It ends by telling the owner to read the proposal and to run `dad change-apply <name>` in a terminal. The command never runs the apply and says why (R51: a model cannot approve its own change).
  - Documents: `dad` usage gains `dad change-impact` and `dad change-apply`; README, `docs/GUIDE.md` and `CHEATSHEET.md` each say in a sentence what `/change`, the two subcommands and `docs/changes/` are for, next to the commands they belong with; `uninstall.ps1` lists `change`.
  - Five more places point at `/change` (R49): EVERY template `templates\*\CLAUDE.md` that carries its own mode list names `/change` in that list, so a new project of any kind starts with the line, and a template without a mode list is left alone; `/design` run on a LOCKED design names `/change` BEFORE it offers to unlock (`global/commands/design.md`); the CLAUDE.md of the kit repository itself - not a template for new projects; those are separate - names it in the mode list and beside "Never edit DESIGN prose when LOCKED"; the gap text of `/spec` and `/build` names it (`global/commands/spec.md`, `global/commands/build.md`); and `upgrade-project` adds the `/change` line to the mode list of an EXISTING project's CLAUDE.md, keeping the file's line endings (S27), with a second run changing nothing.
- **Data / interfaces:** `global/commands/change.md` (new), `global/commands/design.md`, `global/commands/spec.md`, `global/commands/build.md`, `CLAUDE.md` (the kit repository's own), `upgrade-project.ps1`, `uninstall.ps1`, `dad.cmd` (usage text only), `README.md`, `docs/GUIDE.md`, `CHEATSHEET.md`, every `templates/*/CLAUDE.md` that carries its own mode list (`templates/generic/CLAUDE.md` is one), `CHANGELOG.md` (this story's paragraph), `test-kit.ps1`. After the change to `global/`: `install.cmd` again (CLAUDE.md "Conventions").
- **Dependencies:** S53 and S54 (the command runs `dad change-impact` and describes all three operations); the fenced contract form the command writes is validated by S55.
- **Acceptance (testable):**
  - [ ] AC1: `global/commands/change.md` exists with `description:` and `argument-hint:` frontmatter, and the existing cases "uninstall.ps1 lists every command (and no ghosts)" and "each command has description frontmatter" pass with it; a sandboxed install puts `change.md` into the sandbox profile's commands folder and a sandboxed uninstall takes it out.
  - [ ] AC2: a case holds these literal anchors in `change.md`: `docs/changes/<name>/proposal.md`; `lowercase kebab-case` and "two to four words" for the name, and a sentence that the name is stated before anything is written; a sentence that an existing `docs/changes/<name>/` means it writes nothing and stops; `### MODIFIED`, `### ADDED`, `### REMOVED`; a sentence that there is no RENAMED; "complete" text for MODIFIED; "next free" for an ADDED id; a contract's text in a fence of four backticks with its heading line; `Reason:` and `Migration:`; `/design` for the Goal, the security decisions, the epics and the solution architecture; `dad change-impact`; and a sentence giving `dad change-apply` to the owner at a console. Seeded: the same check fails on a copy with any one anchor removed.
  - [ ] AC3: the proposal skeleton `change.md` carries, with its placeholders filled by the case for the S53 fixture (one MODIFIED R2), is valid for `dad change-impact` (exit 0), and its two marker lines are the ones `change-impact.ps1` writes, byte for byte.
  - [ ] AC4: `dad` with no arguments lists `dad change-impact` and `dad change-apply`, the second with the words that the owner runs it at a console; README or GUIDE, and CHEATSHEET, each name `/change`, `dad change-impact`, `dad change-apply` and `docs/changes/` (a case in the shape of T46.18, with its seeds).
  - [ ] AC5: the case walks ALL of `templates\*\CLAUDE.md` and does not hard-code the list: every template that carries its own mode list names `/change` in that list, a template without a mode list holds no `/change` line, and the case fails when it finds no template with a mode list at all (a walk over nothing checks nothing); a project scaffolded into a sandbox from the generic template names `/change` in its CLAUDE.md mode list; every count of commands a kit document states still equals the number of files in `global/commands/` (the existing count and inventory cases pass with one command more).
  - [ ] AC6: a case holds these anchors, each seeded as AC2 is: in `global/commands/design.md`, the passage for a LOCKED design names `/change`, and its first `/change` stands before the offer to unlock; the gap text of `global/commands/spec.md` and of `global/commands/build.md` each names `/change`; the kit repository's own `CLAUDE.md` names `/change` in a line of the `## Modes / flow` list and again in the line that holds `Never edit DESIGN prose when LOCKED`.
  - [ ] AC7: `upgrade-project` on fixture projects (never on the kit repository - S26), in the manner of S50: (a) an existing project whose CLAUDE.md mode list has no `/change` line names `/change` in that list after the upgrade, and the upgrade's output says so; (b) a project whose mode list already has the line is byte-identical after a further upgrade; (c) an LF file stays LF and a CRLF file stays CRLF. (d) a project whose `## Modes` section was edited by hand: after the upgrade the section is the template's, `/change` line included, and the hand edit is gone - the section is kit-owned and is replaced whole, as before this story.
- **Dev notes:** a command file is prose for a model, so what the suite can hold is its anchors, its skeleton (AC3 runs it through the real validator) and the inventory - not that a model obeys it (that the model states the name first, or stops on an existing folder, is held as an anchor only). If the command hands any step to an agent it must name the Task tool (the case "agent-spawning commands name the Task tool"). The after-apply half, `/change follow-up <name>` (R52), is S57 and adds a section to the same file. ASCII only, as every kit text. The kit's own CLAUDE.md is edited by the owner's decision of 2026-11-26 (R49), in the build of this story and nowhere else. A customised mode list (settled 2026-11-26, docs/TASKS.md Open questions point 30): step 3 of `upgrade-project.ps1` treats `## Modes` as a kit-owned section and replaces it whole from the template, so the `/change` line arrives with that refresh and a hand edit of the section is overwritten, as it always was. This story adds no new upgrade behaviour: the template gains the line and AC7 shows the upgrade delivers it.

### Story S57: An applied change becomes work and an unapplied one stays visible - `[change]` findings, the close-unit WARN, the hand-off, and an archive that is not indexed   (R52)   <!-- Status: DONE closed:close-unit -->
- **Goal:** after an apply nothing depends on anyone remembering what the change touched: the Impact list reaches `/stories` and `/taskmap`, `doc-stats -Findings` names a proposal that has gone wrong or was left half followed up, and a unit built against text that is about to change is closed with a warning.
- **Context:** review of 2026-11-24, recommendation 2; the owner's decisions of 2026-11-25 and answers of 2026-11-26 (the amended R52, R51 and C7) - `close-unit` WARNS and does not refuse ("a proposal is not yet the contract, and a refusal would let anyone who can write a proposal stall `/build`", R52). C7: an applied change lives in `docs/changes/archive/<YYYY-MM-DD>-<name>/` "and that folder is not indexed". Today `local-tools\Rag.cs` leaves out `<docs>\archive\` only (the 0.61.0 rule), so `docs\changes\archive\` WOULD be indexed - and the apply moves the folder BEFORE it reindexes (C7 "Order", steps 9 and 10), so that the index the apply itself makes holds the amended design and not the applied proposal, which is true only once `Rag.cs` leaves that folder out; `doc-stats.ps1` has `[scribe]`, `[status]`, `[e2e]`, `[wip]`, `[human]` and `[ratchet]` findings and none about proposals; `close-unit.ps1` does not look at `docs/changes/` at all.
- **Behavior:**
  - `doc-stats -Findings` reports `[change]`, naming the proposal and the id or story, on FOUR conditions (R52): an active proposal that names an id the design does not have; an active proposal whose `Base:` is stale; an applied (archived) change whose "to review" items are still undecided; an applied change with an ADDED id that no story heading cites. Each of the last two findings names `/change follow-up <name>`. A project without `docs/changes/` gets no `[change]` line and the rest of the output is as before.
  - A DONE story on the "to review" list is DECIDED in one of exactly two ways, the only two shapes `doc-stats` recognises: a task of that story whose `Refs:` line contains `change <name>` (the rework) - the line is read in TASKS.md AND in `docs/archive/TASKS-S<n>.md` of that story, so a rework task that was closed and whose body `dad archive-tasks` moved still counts and the finding stays quiet - or a line `- <YYYY-MM-DD> S<n>: no rework - <why>` in the `## Follow-up` section of the ARCHIVED proposal, after the Impact block's end marker (C7 "Format").
  - `close-unit` prints a WARN naming the proposal and the id when the unit it closes cites an id that an ACTIVE proposal modifies or removes. A STORY close cites by its heading; a TASK close by its `Refs:` line OR by its parent story's heading. The close then goes on exactly as it would without the proposal. An ADDED id and an archived proposal give no WARN.
  - `/change follow-up <name>` - the line `dad change-apply` prints as the next step - is the after-apply half of the command. It hands the Impact list on: every ADDED id gets a story (`/stories`); for each DONE story on the "to review" list it asks the owner "rework task, or no rework and why". A rework becomes a task (`/taskmap`) whose `Refs:` line contains `change <name>`; for a "no rework" it writes the `## Follow-up` line with the reason the OWNER gave, never one of its own. It then makes ONE commit with the subject `change <name>: follow-up` and the kit identity `DrDad <drdad@local>`. The owner may also add the line by hand.
  - `docs/changes/archive/` is not indexed; an active `docs/changes/<name>/` still is. The apply moves the folder before it reindexes, so the index made by the apply already leaves the archived proposal out.
  - Release: this is the last story of 0.63.0 - after its own CHANGELOG paragraph it replaces `in progress` in the heading with the release date. If the owner moves another story of S53-S57 to the end, that duty moves with it.
- **Data / interfaces:** `doc-stats.ps1`, `close-unit.ps1`, `local-tools\Rag.cs` (then the build, and `install.cmd`), `global/commands/change.md` (the `/change follow-up <name>` section), `global/commands/stories.md` and `global/commands/taskmap.md` (only where they must say that they accept an Impact list), `README.md` / `docs/GUIDE.md` / `CHEATSHEET.md` (one sentence on `[change]` and on the WARN), `CHANGELOG.md`, `test-kit.ps1`.
- **Dependencies:** S54 (`Base:`, the archive folder, the move before the reindex, the `/change follow-up <name>` line the apply prints), S56 (the command file). S55 only for findings about contract ids.
- **Acceptance (testable):** fixtures as in S54, in a sandbox.
  - [ ] AC1: an active proposal with `### MODIFIED R9` on a design without R9 -> `dad doc-stats -Findings` prints one `[change]` line naming the proposal and R9; with a valid proposal, and with no `docs/changes/` folder, it prints none; the proposal files are byte-identical after every run.
  - [ ] AC2: R2 edited in the design after `dad change-impact` -> one `[change]` line naming the proposal and R2 as stale. A second `dad change-impact` run alone does not clear it (the `Base:` line is kept, exit 1 - S54 AC8); it is gone after the author's rebase by hand - the proposal's text rewritten, the old `Base:` line deleted, `dad change-impact` run again with exit 0.
  - [ ] AC3: C7's example applied, S1 on "DONE work to review" -> a `[change]` line names the archived change, S1 and `/change follow-up export-json`. It is gone once TASKS.md holds a task of S1 whose `Refs:` line contains `change export-json`; it stays gone when that task's body stands in `docs/archive/TASKS-S1.md` instead and TASKS.md no longer holds its `Refs:` line (the archived rework task still counts), while the same body in the archive file of ANOTHER story does not clear it; and, separately, once the archived proposal holds, after the Impact block's end marker, `## Follow-up` with a line `- <YYYY-MM-DD> S1: no rework - <why>`. It is NOT gone for: a task of another story with that `Refs:` text; a task of S1 whose `Refs:` lacks `change export-json`; the same line placed before the end marker; a line of another shape (`- S1: fine`).
  - [ ] AC4: closing a fixture task whose `Refs:` cites R2 while `export-json` is active and modifies R2 succeeds - tick, commit and exit code as without the proposal - and the output holds a WARN naming `export-json` and R2; the same for a task whose `Refs:` line does not cite R2 but whose parent story's heading does; the same for a story close whose heading cites R3 (removed); no WARN when the proposal only ADDS, or once it is archived.
  - [ ] AC5: C7's example applied through S53's function seam with the built server: the index the APPLY made - no further reindex is run - lists the design and does not list `changes/archive/<today>-export-json/proposal.md`. And reindexing a fixture docs folder that holds `changes/archive/2026-12-01-x/proposal.md` and `changes/y/proposal.md`: the list of indexed files names the second and not the first, and a `docs/archive/` file stays out as before. Needs the built server: SKIP, never PASS, under `-SkipBuild` (S21).
  - [ ] AC6: a case holds the anchors of the follow-up section of `change.md`: `/change follow-up`; `/stories` for every ADDED id; the question "rework task, or no rework and why"; a `Refs:` line containing `change <name>` for a rework task (`/taskmap`); the line shape `- <YYYY-MM-DD> S<n>: no rework - <why>` under `## Follow-up`; a sentence that the reason is the owner's and never the command's own; the commit subject `change <name>: follow-up` and `DrDad <drdad@local>`; seeded as S56 AC2. GUIDE or README names `[change]` and `/change follow-up`.
  - [ ] AC7: the first release heading of `CHANGELOG.md` is `## 0.63.0 - <YYYY-MM-DD>` with no `in progress`, it has a paragraph for each of S53-S57 that was closed, and `VERSION` and the README banner say 0.63.0.
  - [ ] AC8: the fourth condition - C7's example applied and no story heading in STORIES.md cites R4 -> one `[change]` line naming the archived change, R4 and `/change follow-up export-json`; it is gone once a story heading cites R4.
- **Dev notes:** the WARN is a WARN by the owner's decision of 2026-11-25 - no flag turns it into a refusal. The `[change]` conditions are R52's four and no more; the fourth - an ADDED id of an applied change that no story heading cites - was added by the owner on 2026-11-26. The two "decided" shapes are exact: `doc-stats` recognises nothing looser. The follow-up section is prose for a model, so the suite holds its anchors (AC6) and the recognisers (AC3, AC8), not that a model asks the owner; a `## Follow-up` line may equally be written by the owner by hand, and `doc-stats` cannot tell the two apart and does not try. `Rag.cs` is the kit's only compiled piece: the change needs the full suite, not `-SkipBuild`, and a fresh `install.cmd` before `dad` sees it. `doc-stats` should reuse the item-boundary and hash code of `change-impact.ps1` and not carry a second copy that can drift.

<!-- S58 (decided by the owner 2026-11-26; R58 and contract C10, design commit 60d385f): a model pinned per
     agent, set by the installer. Built BEFORE S53 by the owner's wish, so that the change-flow build
     (S53-S57) already runs with the pins. It belongs to release 0.63.0: its CHANGELOG paragraph goes under
     `## 0.63.0 - in progress`. Every install in its cases is a sandboxed one (R35) - never the real profile. -->

### Story S58: A model is pinned per agent from ONE table in `models.json` - the installer writes the pins for Cloud and Hybrid and none for Local   (R58)   <!-- Status: DONE closed:close-unit -->
- **Goal:** routine units run on a cheaper model without downgrading the whole conversation: `models.json` says which alias each of the 18 agents runs on, `install.ps1` writes that as one `model:` line into each INSTALLED agent file for Cloud and Hybrid, and a Local install leaves every installed copy without one.
- **Context:** the owner's decision of 2026-11-26 (R58, C10; docs/TASKS.md, Open questions, "a model pinned per agent, set by the installer" and the C10 part of "the last 16 edge cases"). Today no agent file carries `model:`, so every agent runs on the model of the conversation that starts it. What exists and is reused: `models.json` is already the one source for models (`models` entries with `alias` and `cloud`; top-level keys `embedModel`, `smallFastModel`, `cloudSmallFast`, each with a `_...Comment` string); step 6 of `install.ps1` copies `global\agents\*.md` into `%USERPROFILE%\.claude\agents\` through `Write-NoBom` and `Convert-DevPath`, after `Resolve-InstallMode` has set `$mode` (Cloud, Hybrid or Local); every kit agent file's frontmatter is `name:`, `description:`, `tools:` in that order; `dad-doctor.ps1` and `use-model.ps1` read the mode back from the profile's `settings.json`; the suite installs into a sandbox profile through `Invoke-SandboxInstall` (the S33 and S36 cases), which also accepts a kit COPY under `%TEMP%` (`-KitRoot`). What the feature relies on is documented by Claude Code (read 2026-11-26): the agent file's `model:` field takes an alias of Claude Code's own or a full model id, and the precedence is the per-call override, then the agent file, then `CLAUDE_CODE_SUBAGENT_MODEL`, then the model of the conversation that starts the agent.
- **Behavior:**
  - FIRST, before anything else is built: the documented behaviour is CONFIRMED in a real run (R58; C10 "Edge cases"). If the run does not confirm it - the field is ignored, or the conversation's model wins - the story STOPS there and goes back to the owner; nothing is built on an unconfirmed harness behaviour (R37c).
  - The table: a top-level object `agentModels` in `models.json`, agent name -> the `alias` of one `models` entry, never a model id, with a string `_agentModelsComment` beside it that says who reads it. Exactly the 18 agents of R58: `quality` for `architect-agent`, `taskmap-agent`, `grade-agent`, `security-agent`, `codebase-analyst`; `oss` for `scribe-agent`, `requirements-agent`, `librarian-agent`, `research-agent`, `corpus-agent`; `dev` for `dev-agent`, `qa-agent`, `ui-agent`, `ux-agent`, `playtest-agent`, `hygiene-agent`, `survey-agent`; `fast` for `doc-researcher`.
  - The install, after it has copied the agent files: in Cloud and in Hybrid it writes exactly `model: <cloud id>` - the `cloud` value of the entry the alias names, nothing after it - as the LAST line of the frontmatter of every installed copy the table names, directly above the closing `---`; a frontmatter line that already begins with `model:` is replaced, so a copy never holds two; the line ends as the file's other frontmatter lines end; the file stays ASCII with no BOM; nothing below the closing `---` is read or changed. In Local no installed copy holds a `model:` line, and there is no switch that pins in Local. The mode is the one the install resolved and prints, whether a switch gave it or not. An agent absent from the table gets no pin in any mode.
  - A change of mode leaves the copies as the new mode says: a Local install removes the lines an earlier Cloud or Hybrid install left, and a Cloud install after a Local one pins again. A second install of the same mode from the same kit changes no byte of any installed agent file.
  - The whole table is checked BEFORE any agent file is written: a value that is not the `alias` of a `models` entry (a model id included), or an alias whose `cloud` value is missing or empty, is an install ERROR that names the agent and the alias and leaves every installed copy as it was. A table key for which `global\agents\` has no file is an install WARN, and the install goes on.
  - The repository's `global\agents\*.md` are read and never written: no install changes a byte of them and none carries a `model:` line. The Copilot CLI copies (`%USERPROFILE%\.copilot\agents\`, a project's `.github\agents\`) never get one, and `-CopilotCli` changes nothing about the pins.
  - `dad doctor` prints ONE summary line for the pins - how many agents are pinned, and the mode - and a WARN naming every installed agent whose `model:` line disagrees with the table and the mode, with "re-run install.cmd". `use-model` neither reads the table nor writes a `model:` line. `uninstall.ps1` needs nothing new.
  - Documents: README, `docs/GUIDE.md` and `CHEATSHEET.md` each say in a sentence that the pins come from the `agentModels` table of `models.json`, are written by the installer for Cloud and Hybrid, and that Local has none.
  - Release: 0.63.0. This story adds its paragraph under `## 0.63.0 - in progress` in `CHANGELOG.md` before its story-level close. It is built before S53: if that heading is not there yet, this story is the first of the release and does what CLAUDE.md "Working agreement" gives the first story (the bump of `VERSION` and the README banner, the heading), and S53's own bookkeeping then finds it done.
- **Data / interfaces:** `models.json` (`agentModels`, `_agentModelsComment`), `install.ps1` (step 6, after the copy), `dad-doctor.ps1`, `README.md`, `docs/GUIDE.md`, `CHEATSHEET.md`, `CHANGELOG.md`, `test-kit.ps1`. Read and NOT changed: `global\agents\*.md`, `use-model.ps1`, `uninstall.ps1`, `sync-models.ps1`. After the change: `install.cmd` again, by the owner (the suite never installs into the real profile).
- **Dependencies:** none in the backlog. AC1 gates every other AC of this story.
- **Acceptance (testable):** every install runs through `Invoke-SandboxInstall` into a sandbox profile under `%TEMP%`; a case that needs another table runs a kit COPY under `%TEMP%` (`-KitRoot`) with its `models.json` altered. Expected ids are READ from `models.json` by the case (the `cloud` value behind the alias), never written into the case.
  - [ ] AC1 (a PERSON or a real-harness run settles this; not a suite case; done FIRST): with the Claude Code CLI on the cloud, one kit agent file that Claude Code loads is given by hand the line `model: <cloud id of the alias fast>` as the last line of its frontmatter, and that agent is started from a conversation running on a DIFFERENT model. The agent's reply is produced by the pinned model and not by the conversation's (read from what the harness reports for that agent run). The result - date, Claude Code version, both model ids, where the answering model was read - is written into this story's CHANGELOG paragraph. If it does NOT confirm, the story stops, AC2-AC14 are not built, and the finding goes to the owner.
  - [ ] AC2: `models.json` parses, has no BOM, and holds a top-level object `agentModels` with exactly 18 keys and a string `_agentModelsComment`; the case holds R58's table literally and the object equals it key for key - five on `quality`, five on `oss`, seven on `dev`, `doc-researcher` on `fast` - and every value is the `alias` of a `models` entry whose `cloud` value is not empty.
  - [ ] AC3: both ways round - every `*.md` under `global\agents\` has a key in `agentModels` (its file name without `.md`, equal to its `name:` line), and every key has a file. Seeded: the check fails on a copy of the table with one key removed and on one with a key added.
  - [ ] AC4 (static): no file under `global\agents\` has a frontmatter line that begins with `model:`, and none holds the `cloud` id of any `models` entry anywhere in its text.
  - [ ] AC5: after a sandboxed `-Cloud` install the installed `dev-agent.md`, `architect-agent.md`, `scribe-agent.md` and `doc-researcher.md` each hold exactly ONE line that begins with `model:`; it is `model: <the cloud id of dev / quality / oss / fast, read from models.json>` with nothing after the id; it is the last line of the frontmatter, directly above the closing `---` and directly below `tools:`; and with that one line taken out, each installed copy is byte for byte what the same install wrote before this story (the repository file through `Convert-DevPath`, no BOM, ASCII). All 18 installed copies hold one such line.
  - [ ] AC6: a sandboxed `-Hybrid` install gives the same lines as AC5, compared agent by agent.
  - [ ] AC7: after a sandboxed `-Local` install NO installed agent file holds a line that begins with `model:` - all 18 are checked, and each is byte-identical to what the install wrote before this story.
  - [ ] AC8: mode changes on ONE sandbox profile: `-Cloud` then `-Local` leaves no `model:` line in any installed copy; `-Local` then `-Cloud` pins all 18 as in AC5; `-Hybrid` then `-Local` removes them. An install with no mode switch over that profile leaves the copies as C10's table says for the mode its output names.
  - [ ] AC9: idempotence - the SHA-256 of every installed agent file is the same after a second `-Cloud` install as after the first, and the same for `-Hybrid` twice and for `-Local` twice.
  - [ ] AC10: the SHA-256 of every `global\agents\*.md` in the repository, and in the kit copy a case used, is the same before and after every install of AC5-AC9 and AC11.
  - [ ] AC11: on a kit copy, starting from a profile pinned by a good `-Cloud` install - (a) `"qa-agent": "sonnet"` in the table: the output holds an ERROR that names `qa-agent` and `sonnet`, and every installed agent file is byte-identical to before (the table is checked before any file is written); (b) `"qa-agent": "claude-sonnet-5-5"` (a model id, read by the case from the `dev` entry) fails the same way; (c) an alias whose `models` entry has its `cloud` value removed, and one whose value is the empty string: an ERROR naming the agent and the alias, files byte-identical; (d) an extra key `"ghost-agent": "dev"`: the output holds a WARN that names `ghost-agent`, the install goes on, no `ghost-agent.md` appears, and the 18 real copies are pinned as in AC5; (e) the key `survey-agent` removed from the table: the installed `survey-agent.md` holds no `model:` line after `-Cloud`, after `-Hybrid` and after `-Local`, and the other 17 are pinned in the first two.
  - [ ] AC12: a sandboxed `-Cloud -CopilotCli` install: no file under the sandbox's `.copilot\` holds a frontmatter line that begins with `model:`, and the Claude Code profile copies are byte-identical to those of AC5.
  - [ ] AC13: `dad doctor`, run with the child's `USERPROFILE` set to the sandbox home (as the case "S29 AC1/AC2: dad-doctor reads Cloud and Local back from settings.json ..." runs it): after `-Cloud` it prints exactly ONE line about the pins that holds the number 18 and the mode Cloud, and no pin WARN; after `-Local` one line that holds 0 and the mode Local, and no pin WARN; after the case rewrites the installed `qa-agent.md` pin to another id, a WARN that names `qa-agent` and holds `re-run install.cmd`; after the case deletes one pin from a Cloud profile, and after it adds a `model:` line to a copy in a Local profile, a WARN naming that agent.
  - [ ] AC14: `use-model.ps1` holds neither the word `agentModels` nor a path under an `agents` folder (static); run against a sandbox profile pinned by `-Cloud` (the seam of the case "cloud mode: -Cloud drops the Ollama redirect, and use-model resolves an alias to its cloud id"), it leaves every installed agent file byte-identical. README or GUIDE, and CHEATSHEET, each hold `agentModels`, `models.json` and a sentence that Local has no pins (a case in the shape of T46.18, seeded).
- **Dev notes:** AC1 needs the Claude Code CLI and cloud access, and a person or a real-harness run to read which model answered - the suite cannot reach it and no case stands in for it; it is the FIRST task, and C10 says what happens when it fails. A copy of the agent file in a scratch project's own agents folder is enough for it and keeps the real profile untouched; that choice is the owner's. The suite's part is sandboxed installs only (R35): `Invoke-SandboxInstall` asserts that both paths are under `%TEMP%` before it launches. Do the pin as its own small step after the copy loop of step 6 and check the table before that loop writes anything - C10 wants an error to leave every installed copy as it was, so the check cannot sit inside the loop. The place of the line is by rule (the last frontmatter line), not by line number. `$Cloud` is deliberately true for Hybrid in `install.ps1`; read `$mode`. In Local the install REMOVES a line it finds: an earlier Cloud install may have left one, and the fresh copy from `global\agents\` has none, so writing the copy and adding nothing is enough - AC8 holds that. The pins hold cloud ids at the time of the install: after an edit of a `cloud` value in `models.json` the installed copies are stale until the next install, and that is the disagreement `dad doctor` WARNs about. The exact wording of the doctor lines is not pinned by C10 beyond what AC13 asserts. OPEN QUESTION (for the owner; C10 says "install ERROR" and "leaves every installed copy as it was" and no more): does a table error END the install with a non-zero exit, before the later steps (settings, hooks) run, and is the table checked in a Local install too, where no pin would be written? AC11 asserts only what C10 states - the ERROR text and the untouched agent files.

<!-- 0.64.0, motion and feel (the owner's prompt of 2026-11-26, kept outside the repository; requirements
     R53-R57, contracts C8 and C9, the amended playtest-agent clause of R6; design commit 60d385f).
     The incident it closes, measured 2026-11-24 and not re-derived: the same photo CMS brief was built three
     ways on one model. The run WITHOUT the kit drifted every photo across the screen, speed tied to depth
     (far 5 px/s, near 17 px/s). Both kit runs built a near-static slideshow: fixed slots (a 4 x 3 grid; 18
     hard-coded positions), a 10-30 px or +/-12 px sway over 24-55 s and a fade swap every 6 s - the feel had
     been pinned as a contract (the formula `dx = ((i*7)%5 - 2)*6`), 538 unit tests pinned it, ux-agent
     reviewed single screenshots (one commit says UNVERIFIED), and no person ever judged the motion.
     Release bookkeeping (CLAUDE.md "Working agreement"): S59, the first of these stories, bumps `VERSION`
     and the README banner to 0.64.0 and opens `## 0.64.0 - in progress` in CHANGELOG.md WITH the incident
     record and its numbers; S60-S64 each add their paragraph before their story-level close; S65, the
     last, sets the date. S59 is the walking skeleton; S60-S65 extend it. Every case runs on fixture pages
     and fixture projects in a sandbox (R35). A case that needs a browser reports SKIP with its reason
     when neither Edge nor Chrome is found (S35: SKIP, never a silent PASS).
     Rescoped 2026-12-02 (owner): 0.64.0 is cut at S59-S62 plus T63.1-T63.2 and S65 dates it; T63.3-T63.5, S64 and S66 ship in 0.64.1 or later and S67 carries their docs and the owner's verification run. -->

### Story S59: Walking skeleton - `dad motion-check` tells a static page from a moving one inside ONE page load and reports reduced motion, end to end through `dad.cmd`   (R56)   <!-- Status: DONE closed:close-unit -->
- **Goal:** motion can be measured at all: on three tiny fixture pages loaded from disk, `dad motion-check` says STATIC and exits 1 for the page that stands still, says MOVING and exits 0 for the page that drifts, reports `stops` for the reduced-motion frames, and leaves the frames, a contact sheet and a summary behind - through `dad.cmd`, a real headless browser and a real `docs\STYLE.md`. Every later story of the release consumes this.
- **Context:** the owner's prompt of 2026-11-26 and the decisions of the same day (R56, C8; docs/TASKS.md, Open questions, "0.64.0, motion and feel" and "the 18 gaps"). In the incident ux-agent reviewed single screenshots, and a still frame cannot show motion. The capture spike measured, on this machine (Edge 158, 1280 x 720, tolerance 8, pairs 1.5 s apart, three runs each): a static page 0; a random layout inside ONE load 0, and 19% across two loads; a blinking 6 x 40 px bar 0.026%; a slight sway in place 0.08% to 0.13%; a continuous drift about 12%; every reduced-motion pair 0. What exists and is reused: `dad.cmd` runs `<subcommand>.cmd` from its own folder, so one new wrapper is all the dispatch needs; the suite's `Skip-Case` (S21, S35) for a missing prerequisite. The kit has no script that starts a browser today.
- **Behavior:**
  - `dad motion-check <url> [-ProjectDir <dir>] [-Browser auto|<path.exe>]` with C8's defaults and nothing tunable yet: `<url>` is an `http://`, `https://` or `file://` address or the path of a local HTML file. It starts a headless browser (`--headless=new`, a debugging port the browser picks, its own profile directory under the temp directory whose name starts with `dad-motion-`), drives it over the Chrome DevTools Protocol, and loads the page ONCE - one tab, ONE `Page.navigate`, viewport 1280 x 720 at device scale factor 1. There is no Playwright path.
  - Schedule (C8): wait for the load to end, wait 1000 ms, capture frame 1, then three more frames after 1300, 1500 and 1700 ms; then switch reduced motion on by emulation in the SAME load (`Emulation.setEmulatedMedia`, `prefers-reduced-motion` = `reduce`), wait 300 ms and capture two more frames 1500 ms apart.
  - Score: for each pair of consecutive frames the number of changed pixels divided by ALL pixels of the frame, as a percentage; a pixel is changed when the largest of its three absolute channel differences (red, green, blue) is GREATER than 8; every pixel is compared, no sampling. The minimum is 0.05% (`default`). The page is MOVING when at least 2 of the 3 pairs reach the minimum, else STATIC.
  - "STYLE.md declares motion": `docs\STYLE.md` under `-ProjectDir` (default: the current directory) has, between `## Motion` and the next `## ` heading, a line `- Kind: <text>` (C8's pattern) whose text is not `no motion` or `static`. This story builds the declared case and the no-STYLE.md case; the rest of the matrix is S60.
  - Exit codes, every path setting one explicitly: 0 - MOVING, or STATIC while motion is not declared (with a note that says so); 1 - STATIC and STYLE.md declares motion; 3 - no browser was found, or the one found could not be started, and the message names what was looked for and the value of `-Browser`. Exit 0 never follows from a missing browser. Codes 2 and 4 and their cases are S60.
  - Reduced motion is a REPORT: the score of the one reduced-motion pair beside the word `stops` when it is below the minimum, `still moves` when not, and whether the page saw the emulation. It never changes the exit code.
  - Outputs, in a new directory `_tmp\motion-check\<yyyyMMdd-HHmmss>\` under `-ProjectDir`: `frame-00.png` to `frame-03.png`, `frame-04-reduced.png`, `frame-05-reduced.png`, `contact-sheet.png` (all frames side by side in capture order, each labelled with its index and its time, the reduced-motion ones marked) and `summary.json` (C8 "Outputs"). The console gets the per-pair scores, the minimum, the result, every note and the path of the contact sheet. At the end, on every path, it stops its own browser and removes its temp profile.
  - Release bookkeeping: this story bumps `VERSION` and the README banner to 0.64.0 and opens `## 0.64.0 - in progress` at the top of `CHANGELOG.md` with the incident record - the numbers of the comment above this story - and its own paragraph.
- **Data / interfaces:** new in the kit root: `motion-check.ps1`, `motion-check.cmd`. `dad.cmd` (usage text only). Read: `docs\STYLE.md` of the project. Written: the output directory only. Also `VERSION`, `README.md`, `CHANGELOG.md`, `test-kit.ps1`.
- **Dependencies:** none in the backlog. S58 and S53-S57 (0.63.0) are not needed by it.
- **Acceptance (testable):** every case writes its own fixture into a sandbox: a project directory with `docs\STYLE.md` holding `## Motion` and `- Kind: parallax conveyor`, and tiny HTML pages loaded from disk - `static.html` (nothing moves), `drift.html` (a block that travels across the page all the time and stands still under `prefers-reduced-motion: reduce`), `drift-always.html` (the same, ignoring reduced motion) and `random.html` (blocks placed by a random source once at load, then still). Cases AC1-AC6 need a browser: with neither Edge nor Chrome found they report SKIP with that reason, never PASS.
  - [ ] AC1 (static fails): `dad motion-check <static.html> -ProjectDir <fixture>` exits 1; the console and `summary.json` say STATIC, every one of the three pair scores is 0, the minimum is 0.05% from `default`, and motion is declared.
  - [ ] AC2 (moving passes): on `drift.html` it exits 0 and says MOVING; at least 2 of the 3 pair scores are at or above 0.05%.
  - [ ] AC3 (reduced motion stops): on `drift.html` the summary and the console report the reduced-motion pair's score, below the minimum, beside the word `stops`, and that the page saw the emulation; on `drift-always.html` the word is `still moves` and the exit code is still 0.
  - [ ] AC4 (one load): on `random.html` every pair scores 0, the result is STATIC and the exit code 1; `frame-03.png` and `frame-04-reduced.png` hold the same pixels (a second load would have laid the blocks out again).
  - [ ] AC5 (outputs): after AC2's run the fixture holds exactly one new directory under `_tmp\motion-check\` whose name matches `^\d{8}-\d{6}$`, with `frame-00.png`, `frame-01.png`, `frame-02.png`, `frame-03.png`, `frame-04-reduced.png`, `frame-05-reduced.png`, `contact-sheet.png` and `summary.json`; each frame is 1280 x 720; the contact sheet is wider than one frame; `summary.json` parses and holds the address, the frame count and times, three pair scores, the reduced-motion score and word, the minimum and `default`, whether STYLE.md declares motion, the result, the exit code, and the browser's path and version; the console names the path of the contact sheet.
  - [ ] AC6 (not declared): the same `static.html` with a `-ProjectDir` that has no `docs\STYLE.md` exits 0, says STATIC, reports its scores and carries a note that there is no STYLE.md.
  - [ ] AC7 (no browser - needs none, so it never SKIPs): `-Browser <a path to an .exe that does not exist>` exits 3 - not 0 and not 1 - and the message names the value of `-Browser`.
  - [ ] AC8: `dad motion-check` reaches the script through `dad.cmd` from cmd.exe and from PowerShell with the script's exit code - 3 for AC7's call, and with a browser 1 for AC1's and 0 for AC2's (the existing wrapper case T46.23 (j) passes with the new wrapper); `dad` with no arguments lists `dad motion-check`.
  - [ ] AC9: after the runs of AC1-AC4 no process is left whose command line holds `dad-motion-`, and the temp directory holds no directory whose name starts with `dad-motion-`.
  - [ ] AC10: `VERSION`, the README banner and the first release heading of `CHANGELOG.md` say 0.64.0; that entry is `in progress` and holds the incident record with its numbers: `5 px/s` and `17 px/s`, `4 x 3`, `18 hard-coded positions`, `24-55 s`, `every 6 s`, `538 unit tests` and `UNVERIFIED`.
- **Dev notes:** C8 is the contract; build to it. A working spike exists outside the repository at `D:\projects\DrDad-owner-files\motion-spike\` (`motion-check.ps1`, `fixtures\`, the measurements): read it as reference - how the protocol connection, the capture and the pixel comparison were made to work under PowerShell 5.1 - and do not copy it blindly; where the spike and C8 differ, C8 wins. Three things the spike learned and C8 pins as invariants: under `powershell -File` a throw exits 1, which would read as "static", so everything runs inside a handler and every exit names its code; a failed `Page.navigate` is reported in `errorText` of the reply; `--virtual-time-budget` drops the connection and is never used. The fixture pages are the suite's own, a few lines each, written into the sandbox by the case; scores on a real browser vary a little from run to run, so AC2 asserts the rule (2 of 3 pairs at or above the minimum) and not a number. A browser case costs about ten seconds (1 s settle, 4.5 s of frames, 1.8 s of reduced-motion frames, the start); keep their number small and reuse one run for several assertions (AC2, AC3 and AC5 are one run). Not in this story: `-Frames`, `-IntervalMs`, `-SettleMs`, `-Selector`, `-Out`, `-Browser edge|chrome`, the `Motion check minimum` line, exit codes 2 and 4, the sweep of left-over browsers and the RECIPES entry (S60); the template's `## Motion` section (S61); who calls the tool (S64).

### Story S60: `dad motion-check` in full - the tunable minimum, every argument, the five exit codes and the clean-up, as C8 pins them   (R56)   <!-- Status: DONE closed:close-unit -->
- **Goal:** C8's worked example holds row by row: a sway in place passes the default minimum and fails a `Motion check minimum: 2%`, a page that should not move is reported and not failed, a wrong call is exit 2 and never a result, and a run that cannot capture is exit 3 or 4 and never a pass.
- **Context:** the owner's decisions of 2026-11-26 (R56, C8 with its "Edge cases"; docs/TASKS.md, Open questions, "the 18 gaps", points 1-9, and "the last 16 edge cases"). S59 runs C8's defaults on a declared-motion project. The third row of C8's table is the incident itself: a slideshow built where travel was chosen moves a little, so only a minimum the owner raised fails it mechanically.
- **Behavior:**
  - Arguments (C8 "Command line"): `-Frames` (default 4, at least 3), `-IntervalMs` (default 1500, at least 400), `-SettleMs` (default 1000), `-Selector <css>`, `-Out <dir>`, `-ProjectDir <dir>`, `-Browser auto|edge|chrome|<path.exe>`. There is no parameter for the minimum, the tolerance or the viewport.
  - Schedule: the intervals cycle through base - 200 ms, base, base + 200 ms, where base is `-IntervalMs`: 1300, 1500, 1700 by default; 800, 1000, 1200, 800, 1000 for `-Frames 6 -IntervalMs 1000`. The two reduced-motion frames are `-IntervalMs` apart, after a 300 ms wait. The time recorded for a frame is the time of its capture request, in ms from the request of frame 1.
  - Rule: MOVING when the number of pairs at or above the minimum is at least two thirds of the number of pairs, rounded up - 2 of 2 for `-Frames 3`, 2 of 3 for 4, 3 of 4 for 5, 4 of 5 for 6, 4 of 6 for 7. The comparison uses the unrounded score.
  - `-Selector` clips every frame to the bounding box of the first element it matches, measured ONCE before the first frame; the score is then the share of that rectangle's pixels.
  - The minimum: ONE line `- Motion check minimum: <n>%` in the `## Motion` section (C8's pattern) raises it. A number below 0.05 is IGNORED with a warning, on the console and in the summary, and the default is used. A line of the section that begins with the words `Motion check minimum` and does not match the shape in full, or two such lines, is exit 2, naming the file and the line(s). The summary says which minimum was used and where it came from: `default`, or the file and line.
  - Declared or not (C8): motion is NOT declared when there is no STYLE.md, no `## Motion` section, no `Kind` line, a `Kind` line that reads `no motion` or `static` without regard to case, or one still holding the template's placeholder (a text that begins with `<` and ends with `>`). The script then still captures, reports every score and the result, adds a note that says which case applied, and exits 0. ONLY the `- Kind:` line decides: placeholders elsewhere in the section change nothing. Two `- Kind:` lines in the section are exit 2.
  - Exit 2, bad arguments: no `<url>`; a local file that does not exist; `-Frames` below 3; `-IntervalMs` below 400; a `-ProjectDir` that does not exist; a `-Selector` that matches nothing or whose box is empty or off screen; the minimum and `Kind` faults above. Exit 4, any other failure: the navigation (read from `errorText`), the protocol connection, a capture, the file system, two frames of different size.
  - Browser: `auto` looks for Microsoft Edge, then Google Chrome; `edge` and `chrome` look for that one only; a path to an `.exe` is used as given. Nothing found, or a browser that does not start: exit 3.
  - Clean-up (C8 invariants iv and v): at start it sweeps the browser processes an earlier, killed run left behind, matched by the `dad-motion-` profile name on their command line and by nothing else - it never stops a browser the user started.
  - `docs/RECIPES.md` gains the working syntax of the tool (R56), as an entry in that file's own shape.
- **Data / interfaces:** `motion-check.ps1`, `docs/RECIPES.md` (then a reindex), `CHANGELOG.md` (this story's paragraph under `## 0.64.0 - in progress`), `test-kit.ps1`.
- **Dependencies:** S59 (the single load, the score, the outputs, exit codes 0, 1 and 3).
- **Acceptance (testable):** fixtures as in S59, plus `sway.html` (a small block that shifts a little in place, all the time) and `onload.html` (a block that moves for about 600 ms after the load and then stands still). Cases that start a browser report SKIP with the reason when neither Edge nor Chrome is found; the first call of AC5 needs none.
  - [ ] AC1 (C8's third row): the case first reads from a default run that every pair of `sway.html` scores at or above 0.05% and below 2% - MOVING, exit 0; with the line `- Motion check minimum: 2%` added to the fixture's `## Motion` section the same page is STATIC, exit 1, and the summary gives the minimum as 2% with the file and the line number of that line; `drift.html` is MOVING, exit 0, under both.
  - [ ] AC2: with `- Motion check minimum: 0.01%` the run warns on the console and in the summary that the line is ignored, uses 0.05% and gives the results of the default; with `- Motion check minimum: two percent` it exits 2 and names `docs\STYLE.md` and the line number; with two minimum lines it exits 2 and names both line numbers.
  - [ ] AC3 (declared or not), `static.html` and `drift.html` against each `## Motion` section: `- Kind: no motion` and `- Kind: Static` - the static page exits 0, STATIC, with the note that motion is not declared, and the drifting page exits 0, MOVING, with the note that the `Kind` line reads `no motion` (or `static`); `- Kind: <the kind of motion>` - both exit 0 with their scores and the note that the `Kind` line is still a placeholder; a STYLE.md with no `## Motion` section, and a section with no `Kind` line - exit 0 with the note for that case; `- Kind: parallax conveyor` beside other lines of the section that still hold `<...>` - motion IS declared and the static page exits 1; two `- Kind:` lines - exit 2.
  - [ ] AC4 (exit 2): no `<url>`; a path to an HTML file that does not exist; `-Frames 2`; `-IntervalMs 399`; a `-ProjectDir` that does not exist - each exits 2 with a message naming the fault and writes no frame; so do a `-Selector` that matches nothing and one whose element has an empty box. All of them run on a machine with a browser (SKIP otherwise): C8 does not say which of exit 2 and exit 3 wins when both apply, and no case asserts it.
  - [ ] AC5 (exit 3 and 4, never 0 or 1): `-Browser <an existing .exe that is not a browser and ends at once>` exits 3 and the message names the value of `-Browser`; with a browser, `http://127.0.0.1:<a port nothing listens on>/` exits 4 with the navigation's error text, and an `-Out` that is the path of an existing FILE exits 4. In each of the three the console does not say MOVING or STATIC.
  - [ ] AC6 (schedule and rule): `-Frames 6 -IntervalMs 1000` writes `frame-00.png` to `frame-05.png`, `frame-06-reduced.png` and `frame-07-reduced.png` and five pair scores; the recorded times of the six frames are in order and none is earlier than its place in the schedule 0, 800, 1800, 3000, 3800, 4800 ms. `drift.html` with `-Frames 3` is MOVING (2 of 2). `onload.html` with `-SettleMs 0 -Frames 5`: the first pair scores above the minimum, the other three 0 - STATIC, exit 1 (3 of 4 are needed); with the default settle every pair is 0.
  - [ ] AC7 (`-Selector`, `-Out`, `-ProjectDir`): `-Selector` naming a 200 x 100 px element gives frames of 200 x 100 px, and a block that moves only outside that element scores 0 there while the unclipped run of the same page is MOVING; `-Out <dir>` puts the eight files into that directory and nothing under `_tmp\motion-check\`; run from ANOTHER current directory with `-ProjectDir <fixture>`, the fixture's STYLE.md is the one read (the result follows its `Kind` line) and the default output directory is under the fixture.
  - [ ] AC8 (browser choice): `-Browser auto` records the browser's path and version in the summary; when the machine has Edge, `auto` and `edge` name the same executable; `-Browser chrome` on a machine without Chrome exits 3 and names Chrome and the value `chrome` (each half reports SKIP with its reason where the machine does not offer the precondition).
  - [ ] AC9 (clean-up): a headless browser the case starts itself with a profile directory named `dad-motion-<x>` is gone after the next `dad motion-check` run; one the case starts with a profile directory of another name is still running after it, and the case stops it. After a run that ended with exit 4 no `dad-motion-` process and no `dad-motion-` temp directory is left.
  - [ ] AC10 (static, on the script's text): `motion-check.ps1` holds neither `--virtual-time-budget` nor the word `playwright`, calls `Page.navigate` in ONE place, and its `param()` block declares the address, `-Frames`, `-IntervalMs`, `-SettleMs`, `-Selector`, `-Out`, `-ProjectDir`, `-Browser` and nothing else.
  - [ ] AC11: `docs/RECIPES.md` holds an entry for `dad motion-check` with the command line, what it does, when to use it, a gotcha and a verified date; `dad docs-find` or the index lists it after the reindex (needs the built server: SKIP, never PASS, under `-SkipBuild` - S21).
- **Dev notes:** C8 is the contract, "Edge cases" included; the spike at `D:\projects\DrDad-owner-files\motion-spike\` is reference only (S59 Dev notes). The order of the checks is not pinned by C8 - neither among the exit-2 faults nor between a bad argument and a missing browser - so the cases assert one fault at a time on a machine that has a browser. The scores of `sway.html` belong to the fixture, not to C8: the case reads them from a default run before it asserts the 2% result, so a browser that renders the page a little differently fails the precondition loudly instead of the assertion silently. Two frames of different size (exit 4) have no cheap fixture and are held by review of the code path, not by a case - say so in the task. The rule's table for 6 and 7 frames is covered by the same code as 3, 4 and 5; AC6 runs three of the five rows because every run costs seconds. The `-Selector` faults "off screen" and "empty box" are the spike's findings (C8 marks them so).

### Story S61: The motion of a UI is chosen by a person in STYLE.md - the `## Motion` section, `/design` step 2c and `/proto`   (R53)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a new project has a place where the owner's choice of motion is written in words a person can picture, `/design` asks for that choice and waits, `/proto` records it there and not in the design, and the two lines `dad motion-check` reads are in that place from the first day.
- **Context:** the owner's prompt of 2026-11-26 (R53; C8 "The two lines read from STYLE.md"). In the incident `/proto` had recorded "12 slots, 6 s rotation" and the design had pinned it; the person judged only the run without the kit correct. `templates/_common/docs/STYLE.md` has Vibe, Reference, Palette, Typography, Layout, Components, Branding and an accessibility floor that names `prefers-reduced-motion`, and no word on motion; `/design` step 2c proposes the visual direction from the domain, gives two or three directions and WAITS for the pick, and says STYLE.md is not locked; step 3 of `global/commands/proto.md` records the dated decision "into the design doc"; the kit's own CLAUDE.md says `/proto` records dated decisions into DESIGN.
- **Behavior:**
  - `templates/_common/docs/STYLE.md` gains a `## Motion` section (R53): the kind of motion on a line `- Kind: <text>`, with the examples "parallax conveyor", "slow sway with fade swaps", "static" beside it; how speed, blur, size, opacity and haze vary with depth; what "rotation" or "cycling" looks like on screen; how a new item enters and an old one leaves; the reduced-motion behaviour; the `Motion check minimum` line (C8); and one worked example in plain words that a person can picture. The lines are `<...>` placeholders to fill in, as the rest of the template is. An unfilled section declares nothing: `dad motion-check` reports and exits 0 with the note that the `Kind` line is still a placeholder (C8).
  - `/design` step 2c proposes two or three motion directions ALONGSIDE the palette - a one-line rationale each, and a recommendation - and WAITS for the owner's pick, exactly as it does for the visual direction. With the chosen direction it writes the `## Motion` section and proposes the `Motion check minimum` line. A static UI gets the line `- Kind: no motion`. The design does not pin the motion (R54 is S62).
  - `/proto` records a dated motion decision in `docs/STYLE.md`, `## Motion` - not in DESIGN - and offers a `dad motion-check` look before it ends.
  - STYLE.md stays editable while DESIGN is LOCKED, so the owner retunes motion without an unlock; the command files say so where they speak of the lock.
  - The kit's own CLAUDE.md, in its `/proto` line, says that the motion decision goes to STYLE.md (docs/TASKS.md, "the 18 gaps": not a design change, a task of this release).
- **Data / interfaces:** `templates/_common/docs/STYLE.md`, `global/commands/design.md` (step 2c), `global/commands/proto.md`, `CLAUDE.md` (the kit repository's own, the `/proto` line), `CHANGELOG.md` (this story's paragraph), `test-kit.ps1`. After the change to `global/`: `install.cmd` again.
- **Dependencies:** S59 and S60 (the `Kind` line, the minimum line and the placeholder note are read by the real script in AC2 and AC3).
- **Acceptance (testable):**
  - [ ] AC1: `templates/_common/docs/STYLE.md` has ONE `## Motion` heading; between it and the next `## ` heading there is exactly one line that C8's `Kind` pattern reads, and its text begins with `<` and ends with `>`; the section names speed, blur, size, opacity and haze with depth, rotation or cycling, how an item enters and leaves, reduced motion, and holds a worked example; the three example kinds "parallax conveyor", "slow sway with fade swaps" and "static" stand in it; the file is ASCII.
  - [ ] AC2 (needs a browser; SKIP otherwise): in a project scaffolded into a sandbox from the generic template, `docs\STYLE.md` has the section, and `dad motion-check` on S59's `static.html` and on its `drift.html` with that project as `-ProjectDir` exits 0 both times, with the scores and the note that the `Kind` line is still a placeholder - not exit 1 and not exit 2.
  - [ ] AC3 (needs a browser; SKIP otherwise): the same scaffolded STYLE.md with its `Kind` line filled in as `- Kind: parallax conveyor` and its minimum line as `- Motion check minimum: 2%`: the summary says that motion is declared and gives the minimum as 2% with that file and line, and `static.html` exits 1; with `- Kind: no motion` the static page exits 0.
  - [ ] AC4: a case holds these anchors in step 2c of `global/commands/design.md`, each seeded (the check fails on a copy with the anchor removed): two or three motion directions; alongside the palette; a one-line rationale each and a recommendation; WAIT for the pick; `## Motion`; `- Kind:`; `Motion check minimum`; `- Kind: no motion` for a static UI; a sentence that STYLE.md stays editable while the design is LOCKED.
  - [ ] AC5: a case holds these anchors in `global/commands/proto.md`, seeded as AC4 is: a DATED motion decision; `docs/STYLE.md` and `## Motion` as the place; a sentence that the motion decision does NOT go into the design doc; `dad motion-check` offered before the command ends. The kit's own `CLAUDE.md` names STYLE.md in its `/proto` line.
  - [ ] AC6: the palette check is unchanged by the new section: the existing `[style]` cases pass, and a freshly scaffolded project (unfilled palette, unfilled Motion) gets no `[style]` and no `[feel]` finding from `dad doc-stats -Findings`.
- **Dev notes:** a command file is prose for a model, so the suite holds anchors (AC4, AC5) and the template's behaviour under the real script (AC2, AC3) - not that a model waits; that the owner is asked and picks is seen in the owner's run (S65). C8 gives the section's two machine-read lines and their patterns; everything else in the section is prose for people and its wording is this story's, within R53's list. Existing projects: R53 changes the template, and neither it nor C8 gives `upgrade-project` anything to do - a project without the section simply declares no motion (C8) - so this story adds no upgrade behaviour. OPEN QUESTION (for the owner): C8 says the template carries BOTH lines, "to be filled in as its other `<...>` lines are", and its worked example says a project with the template's lines left as they were exits 0 with the placeholder note; but C8 "Minimum" makes a line that begins with `Motion check minimum` and does not match `<n>%` in full an exit 2. What does the UNFILLED minimum line of the template look like so that AC2 holds - a parseable default such as `0.05%`, the line inside an HTML comment until `/design` proposes it, or no line at all until then? AC1 and AC2 are written so that any of the three satisfies them; AC3 fills the line in.

### Story S62: Contracts pin behaviour and invariants, never feel - architect-agent's rule and the `[feel]` finding for a contract that pins animation parameters   (R54)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a contract that writes down an animation formula, an easing function or a timed transition is named by `doc-stats -Findings` with its id and line, unless the owner asked for exactly that and the contract says so in the owner's words; and architect-agent is told what belongs in a contract and what belongs in STYLE.md.
- **Context:** the owner's prompt of 2026-11-26 (R54; C9 "The two `[feel]` findings", the second; decision G4 of docs/TASKS.md "the 18 gaps"). In the incident architect-agent pinned the feel as a contract of that project ("replace the oldest slot every 6 s", plus the drift formula `dx = ((i*7)%5 - 2)*6`), and once feel was a contract everything downstream built to it. `doc-stats.ps1` has `[style]` (the CSS has left the palette), `[ux]` and `[playtest]` findings, all WARNs that block nothing, and already locates contracts by heading for `-Contract <id>`; it has nothing that reads a contract's body.
- **Behavior:**
  - `doc-stats -Findings` reports `[feel]` when a line under a `### C<n>:` or `#### C<n><letter>:` heading of the design's `## Contracts` section - fenced code blocks INCLUDED - matches one of C9's four shapes: a keyframes at-rule with its name and opening brace; an easing function (`cubic-bezier` or `steps`) with its first argument; a CSS `animation` or `transition` declaration that carries a duration; an offset or drift variable (`dx`, `dy`, `offset`, `offsetx`, `offsety`, `drift`) assigned an arithmetic expression. The patterns are C9's, taken literally. One finding per contract, naming the contract's id, the line number and the matched text.
  - The bare words (keyframes, easing, drift, offset, animation, transition) and plain numbers with a unit never match, and exact timings or coordinates written as prose are NOT matched - they cannot be told from a behavioural limit such as "appears within 1 s".
  - A contract that carries the owner's line - a bullet `Feel pinned by the owner <YYYY-MM-DD>: <what was asked>`, read with C9's pattern - is SKIPPED and listed by id as pinned by the owner, with the date, on an informational line that is not a WARN.
  - It is a finding, as `[style]` and `[ux]` are, not a refusal: it blocks no close and no lock. `[style]` keeps its one meaning.
  - `global/agents/architect-agent.md` says (R54): pin what must hold - behaviour and invariants, for example "every stored photo is shown within N cycles", "reduced motion stops movement but keeps photos visible", "a new upload appears within 1 s"; do NOT pin animation formulas, easing, exact timings or layout coordinates unless the owner asks for that explicitly; those belong in STYLE.md `## Motion`, as tunable values with the picture they produce; and the line `- Feel pinned by the owner <YYYY-MM-DD>: <what was asked>` is written only with the owner's own words.
- **Data / interfaces:** `doc-stats.ps1` (`-Findings`), `global/agents/architect-agent.md` (then `install.cmd`), `CHANGELOG.md` (this story's paragraph), `test-kit.ps1`.
- **Dependencies:** none of S59-S61 in code; it follows S61 so that the prompt can point at a `## Motion` section that exists.
- **Acceptance (testable):** fixture: a sandbox project whose `docs/DESIGN.md` has a `## Contracts` section with several contracts built by the case; the case writes the contract ids itself and takes them from the ones the kit's design has.
  - [ ] AC1 (the contract finding): four contracts, each holding ONE of these lines - `@keyframes drift {`; `cubic-bezier(0.2, 0.8, 0.2, 1)`; `transition: transform 600ms ease`; `dx = ((i*7)%5 - 2)*6` (the incident's formula) - give four `[feel]` lines from `dad doc-stats -Findings`, each naming its contract's id, the line number of the match and the matched text. A fifth contract holding `steps(4, end)` inside a fenced code block is reported too.
  - [ ] AC2 (what must NOT match): a contract whose body holds the words keyframes, easing, drift, offset, animation and transition in prose, "a new upload appears within 1 s", "replace the oldest slot every 6 s", "sway 12 px over 24 s" and the four pattern texts of C9 themselves gives no `[feel]` finding.
  - [ ] AC3 (where it looks): AC1's four lines placed in a requirement, in the `## Components` section, and under a heading of `## Contracts` that is not a contract heading give no finding; a contract with TWO matching lines gives ONE finding for that contract; a matching line in a lettered sub-contract names the lettered id.
  - [ ] AC4 (pinned by the owner): AC1's fourth contract with the bullet `- Feel pinned by the owner 2026-11-26: drift each photo by the formula I gave, do not retune it` gives no WARN for that contract and ONE informational line that names the contract's id, says it is pinned by the owner and gives `2026-11-26`; the same bullet with no date, with nothing after the colon, or standing in ANOTHER contract does not skip it.
  - [ ] AC5: the finding run over the kit's OWN `docs/DESIGN.md` reports no contract that pins animation parameters (C9: none of the four patterns matches its own pattern text, and C8 and C9 name the bare words).
  - [ ] AC6: it blocks nothing - with AC1's design in place a task close and `source-stats -LockCheck` on the fixture end as they do without it; the existing `[style]`, `[ux]` and `[playtest]` cases pass unchanged; a project without a `## Contracts` section gets no `[feel]` line.
  - [ ] AC7: a case holds these anchors in `global/agents/architect-agent.md`, each seeded: behaviour and invariants are pinned; animation formulas, easing, exact timings and layout coordinates are not, unless the owner asks explicitly; STYLE.md `## Motion` as the place for them; the literal `Feel pinned by the owner`; a sentence that the line is written only with the owner's own words.
- **Dev notes:** the four patterns are in C9 ("The two `[feel]` findings", 2) and are copied from there character for character - the list is deliberately short, and a fifth shape is a change to the contract, not a tweak in the script. Write the story's own examples so that this file stays quiet: STORIES.md is not what the finding reads, but the kit's design is (AC5), and a pattern text quoted in a contract must not match itself. What "one finding per contract" names when two lines match (the first, or all) is not stated by C9; the case asserts one finding line that names a matching line, and the task says which it chose. The second `[feel]` finding - closed `[feel]` tasks with no recorded review - is S63, and both carry the same tag by the owner's decision (docs/TASKS.md, "0.64.0, motion and feel", c).

### Story S63: A `[feel]` task closes only on the owner's console sign-off - `close-unit -FeelReviewed -FeelNote`, the refusals, the exemption file, `-HumanGates` and the `[feel]` finding   (R55)   <!-- Status: DONE closed:close-unit -->
- **Goal:** no model and no unattended run closes a unit whose acceptance is how it looks and moves: `close-unit` refuses a `[feel]` task without the sign-off, refuses the sign-off when its input is not a console, refuses when the tag was taken away, and until a person signs off the task is an open human gate that `doc-stats` lists and counts.
- **Rescoped 2026-12-02 (owner):** ships in 0.64.1 or later; T63.1-T63.2 shipped in 0.64.0. AC13 is settled in S67's verification run (S65 AC4 moved there).
- **Context:** the owner's prompt of 2026-11-26 (R55, C9 with its "Edge cases"; docs/TASKS.md, Open questions, decisions a, b, g and G1-G3, points 10-13). In the incident the unattended run's standing answers stood in for the human look, and one commit recorded the motion as UNVERIFIED, which was written down and never became a gate. What exists and is reused, not rewritten: `close-unit.ps1` has `-UxReviewed` / `-UxNote` and `-Playtested` / `-PlaytestNote`, which add a trailer paragraph to the commit and only WARN when missing; its refusals print `[close-unit] <CAUSE> - '<id>' is NOT closed. Nothing was ticked or committed.`, exit 1 and write to the gate log; `-SkipVerify` skips the verification and several gates; the human-gate limit refuses the first task of a new story (`HUMAN-GATE WIP LIMIT REACHED`); `grades\e2e-exempt.txt` is read by it. `source-tier.ps1` holds the console check (`[Console]::IsInputRedirected`, counted as redirected when it cannot be read; exit 3). `doc-stats.ps1 -HumanGates` lists open tasks whose heading carries `[human]`, and its `[wip]` finding and the limit count the stories that wait only on those.
- **Behavior:**
  - The tag: `[feel]` in a task heading, recognised anywhere in the heading line and in any case (`(?i)\[feel\]`), beside another tag or alone (C9 "The tag").
  - Without the flag: a TASK close of a unit whose heading carries `[feel]` and whose id is not exempt is REFUSED before anything is ticked or committed, exit 1, logged as the other refusals are. The message begins `[close-unit] FEEL GATE - '<id>' is NOT closed. Nothing was ticked or committed.`, says that a person has to look at this unit, gives the sign-off command line with the unit's id, says that the owner must type it in a terminal, and tells an agent to stop and hand that line over. `-SkipVerify` does NOT skip this gate: the refusal is the same.
  - The sign-off: `dad close-unit -Id <id> -Title "<short title>" -FeelReviewed -FeelNote "<what I saw>"`. Refused FIRST, exit 1, whether or not the input is a console: `-FeelReviewed` with the id of a task whose heading does not carry the tag, or with a story id (the message says which of the two it is), and `-FeelReviewed` without `-FeelNote` or with one that is empty or only spaces. THEN the console check, the one of `source-tier.ps1`: when the input is not a console it prints `NOT closed: a feel sign-off is the owner's own look, and input is not a console.` and `Run it yourself in a terminal:` followed by the command line, and exits 3; nothing is ticked, written, staged or committed. No flag and no environment variable reaches past the check. At a console the close runs as any close does and adds ONE paragraph to the commit body, `Feel-reviewed: <note>`.
  - A removed tag: at a task close the heading in the working copy of TASKS.md is compared with the heading of the same task id in HEAD. When HEAD's carries `[feel]` and the working one does not, the close is REFUSED before anything is ticked or committed, exit 1, by a message that names the task and the removed `[feel]` tag and says that only the owner removes it; `-SkipVerify` and `-FeelReviewed` do not change that. A task that is not in HEAD is not refused by this check.
  - `grades/feel-exempt.txt` is the owner's file and the gate does not depend on its existence. One task id per line with its reason, read as `grades\e2e-exempt.txt` is: the id is the text before the first `#`, the reason the text after it, both trimmed; blank lines and lines that start with `#` are skipped. A line with no `#`, or with nothing but spaces after it, exempts NOTHING. `close-unit` closes an exempt `[feel]` task without `-FeelReviewed`, prints a WARN that names the unit, quotes the reason and says that no feel review is recorded, and writes no trailer.
  - A human gate: `doc-stats` treats an open `[feel]` task exactly as an open `[human]` task - `-HumanGates` lists it, and a story that is not DONE and whose every open task is `[human]` or `[feel]` waits on a human gate and counts toward the `Human-gate WIP limit` (R46). An open `[feel]` task that is EXEMPT is not a human gate: it is not listed as one, does not count, and `-HumanGates` lists it apart, as exempt, with its reason.
  - `doc-stats -Findings`, three `[feel]` lines, all WARNs that block nothing (C9 finding 1 and "Edge cases"): NO RECORDED FEEL REVIEW - at least one CLOSED task whose heading carries `[feel]`, whose id is not exempt, and for which no commit whose subject begins with `<id>: ` has a body line matching `(?im)^\s*Feel-reviewed:`; said once, naming those task ids and `-FeelReviewed`. EXEMPTIONS - their own line, listing every exempt id with its reason, whenever the file exempts at least one task, also when no closed task lacks a review. A REMOVED TAG - a task whose heading carried `[feel]` in any earlier commit of the task map and does not carry it now.
  - `-UxReviewed` and `-Playtested` are unchanged and may stand on the same command line as `-FeelReviewed`.
- **Data / interfaces:** `close-unit.ps1` (two parameters, the refusals, the trailer, the exemption WARN), `doc-stats.ps1` (`-HumanGates`, the human-gate count, `-Findings`), read by both: `grades/feel-exempt.txt` of the project, `docs/TASKS.md` and its git history. `CHANGELOG.md` (this story's paragraph), `test-kit.ps1`.
- **Dependencies:** none of S59-S62 in code - the gate knows nothing of `dad motion-check`, by C9's invariant (iv). It is built before S64, whose prompts name the flag and the refusal.
- **Acceptance (testable):** fixture, in a sandbox, built the way the existing close-unit and `-HumanGates` cases build theirs: a git repository with a CLAUDE.md that has a build command and `- Human-gate WIP limit: 3`, a STORIES.md with story S12, and a committed TASKS.md with C9's worked example - T12.1 and T12.2 ticked, and `### [ ] T12.3 - [feel] the photo wall drifts as STYLE.md Motion describes   (Story S12)`. "Nothing changed" below means: TASKS.md and STORIES.md byte-identical, nothing staged, no new commit.
  - [ ] AC1 (refused without the flag): `dad close-unit -Id T12.3 -Title "photo wall drift"` exits 1; the output holds the line `[close-unit] FEEL GATE - 'T12.3' is NOT closed. Nothing was ticked or committed.` and the sign-off line `dad close-unit -Id T12.3 -Title "photo wall drift" -FeelReviewed -FeelNote "<what I saw>"`, says that the owner types it in a terminal and tells an agent to stop; nothing changed; the gate log has one more refusal entry. The same for headings written `[FEEL]` and `[ui] [feel]`.
  - [ ] AC2 (`-SkipVerify` does not skip it): the same call with `-SkipVerify` is refused with the same first line and exit 1; nothing changed.
  - [ ] AC3 (the standing-answer exclusion: a model's input is never a console): `'y' | dad close-unit -Id T12.3 -Title "photo wall drift" -FeelReviewed -FeelNote "looks fine"`, from cmd.exe and from PowerShell, prints `NOT closed: a feel sign-off is the owner's own look, and input is not a console.` and a line that begins `Run it yourself in a terminal:` and holds `dad close-unit -Id T12.3 -Title "photo wall drift" -FeelReviewed -FeelNote "looks fine"`; the exit code is 3; nothing changed - T12.3 is still `[ ]`. The `param()` block of `close-unit.ps1` gained `-FeelReviewed` and `-FeelNote` and nothing else, and no `$env:` read stands between the console check and the call of the one function that does the close (clarified 2026-12-05 (human), as built: the build, the tests and the other gates in between read the environment for their own purposes).
  - [ ] AC4 (the note is required): `-FeelReviewed` with no `-FeelNote`, with `-FeelNote ""` and with `-FeelNote "   "` each exits 1 with a message naming `-FeelNote`; nothing changed.
  - [ ] AC5 (the flag where there is no gate - refused first, also with redirected input): `-FeelReviewed -FeelNote "fine"` with `-Id T12.2` on a fixture where T12.2 is open and untagged, and with `-Id S12`, each exits 1 - not 3 - with a message that says the flag is for a `[feel]` task and which of the two cases this is; nothing changed, and no commit holds `Feel-reviewed:`.
  - [ ] AC6 (a removed tag): the working TASKS.md heading edited to `### [ ] T12.3 - the photo wall drifts as STYLE.md Motion describes   (Story S12)` while HEAD still carries the tag: `dad close-unit -Id T12.3 -Title "photo wall drift"` exits 1, the message names T12.3 and the removed `[feel]` tag and says that only the owner removes it; the same with `-SkipVerify`; with `-FeelReviewed -FeelNote "x"` the close is refused with exit 1 as well (C9 gives two exit-1 refusals for that call - the removed tag, and the flag on a heading without the tag - and does not say which speaks first; the case accepts either message); nothing changed beyond the case's own edit. A task added to the working TASKS.md that HEAD does not hold, untagged, closes as before.
  - [ ] AC7 (the exemption): with `grades/feel-exempt.txt` holding `T12.3   # the wall shipped in 1.2 and the owner judged it then, before this gate existed`, `dad close-unit -Id T12.3 -Title "photo wall drift"` exits 0, T12.3 is ticked, the output holds a WARN that names T12.3, quotes that reason and says that no feel review is recorded, and the new commit's body has no line matching `Feel-reviewed:`. With the line `T12.3` alone, with `T12.3   #`, with the file holding only a `#` comment line and a blank line, and with no file, the close is refused as in AC1.
  - [ ] AC8 (the `-HumanGates` listing): `dad doc-stats -HumanGates` on the fixture prints, after the `== human gates: <project path> ==` line, exactly C9's lines: `  [ ] * T12.3 - [feel] the photo wall drifts as STYLE.md Motion describes   (Story S12)`, an empty line, `  1 open human task(s). * = the ONLY thing its story is waiting for (1 stor(y/ies): S12).` and `  limit (CLAUDE.md 'Human-gate WIP limit'): 3`. With AC7's exemption line T12.3 is not listed as a human gate, the count line does not name S12, and T12.3 is listed apart as exempt with its reason. On a fixture in which T12.3 is ticked it prints `  none open.` and the limit line.
  - [ ] AC9 (the limit counts it): with `- Human-gate WIP limit: 2` and three stories that are not DONE and whose only open tasks are `[feel]` or `[human]` tasks (two of them `[feel]`), the close of the first task of a fourth story is refused with `HUMAN-GATE WIP LIMIT REACHED`; with the two `[feel]` tasks exempt it is not. The limit refuses ABOVE N, not at it: two waiting stories at a limit of 2 still let a new story start (clarified 2026-12-05 (human), as built; R46a).
  - [ ] AC10 (the finding - no recorded feel review): on a fixture whose history holds the commit `T12.3: photo wall drift` with T12.3 ticked and no trailer, `dad doc-stats -Findings` prints ONE `[feel]` line that names T12.3 and `-FeelReviewed`; it is gone when that commit's body holds the paragraph `Feel-reviewed: far photos drift slower than near ones; new upload develops in; reduced motion holds still` (a commit the case makes with git on the fixture); it is NOT gone when the trailer stands only on a commit whose subject begins with another id; an OPEN `[feel]` task gives no such line; an exempt closed task is not named as unreviewed.
  - [ ] AC11 (the other two lines): with AC7's exemption line `-Findings` prints a `[feel]` line that lists T12.3 with its reason - also on the fixture of AC10 after the trailer commit, where no closed task lacks a review; and on a fixture where one commit removed the tag from T12.3's heading and a later one ticked it, `-Findings` prints a `[feel]` line that names T12.3 and the removed tag.
  - [ ] AC12 (unchanged): every existing case on `-UxReviewed`, `-Playtested`, `[ux]`, `[playtest]`, `[human]`, `[wip]` and `-HumanGates` passes unchanged, and a fixture without any `[feel]` task gives byte-identical output from `dad doc-stats -HumanGates` and no `[feel]` line from `-Findings`.
  - [ ] AC13 (for the OWNER, at a console - not a suite case; settled in S65's verification run unless the open question below gives the suite a way in): the sign-off typed in a terminal ticks the task, rolls the story up when it was the last task, and the commit `<id>: <title>` carries the paragraph `Feel-reviewed: <the note as typed>`; with `-UxReviewed -UxNote` on the same line the commit carries both paragraphs.
- **Dev notes:** the order inside `close-unit` is C9's and follows the change flow (C7 "Order"): every refusal that does not depend on the console comes first - the flag without a gate, the missing note, the removed tag - then the console check, and only then anything that writes. How the suite handles a console check today: it pipes `'y'` into the command, which makes `[Console]::IsInputRedirected` true, and asserts exit 3, the refusal text and byte-identical files (the `source-tier` cases "0.61.0 #17" and "T46.23 (a)"); AC3 is that pattern and it IS the test of the standing-answer exclusion - a standing answer is given to a model, and a model's input is never a console (C9 "Standing answers and unattended runs"). The finding's recogniser does not need the sign-off to be run: AC10 makes its commits with git on the fixture. Where the FEEL GATE refusal sits among the gates `-SkipVerify` skips matters: it must stand outside every `if (-not $SkipVerify)` block. The exemption file cannot be told from the owner's own edit and nothing tries to (C9); the bans on agents - removing a tag, writing that file - are prompt text and belong to S64. OPEN QUESTION (for the owner): C9 pins no test seam for the sign-off's yes path, where C7 pins one for `dad change-apply` ("everything after the answer is ONE function ... a test case dot-sources the script and calls that function"). Without one no suite case can show the `Feel-reviewed:` trailer being WRITTEN by `close-unit`, only the refusals around it and the recogniser. Is the yes path held by the owner's run alone (AC13), or does C9 get a seam of C7's kind - and if so, which?

### Story S64: A `[feel]` unit is tagged, built, reviewed over time and handed to the owner - taskmap-agent, `/build`, ux-agent, playtest-agent and the dev / ui / qa guidance   (R55, R56, R57)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the pieces of S59-S63 are used: an experiential task gets the tag when the task map is written, `/build` takes a `[feel]` unit through ui-agent, ux-agent on several frames, qa-agent with `dad motion-check` and playtest-agent in ANY project kind, and then STOPS with the protocol, the contact sheet and the sign-off line for the owner; motion that could not be captured is called UNVERIFIED and raises the gate; and no prompt lets testability flatten continuous motion.
- **Rescoped 2026-12-02 (owner):** ships in 0.64.1 or later, not in 0.64.0; the owner's verification run named in the Dev notes is S67's (S65 AC3, AC4, AC6 moved there).
- **Context:** the owner's prompt of 2026-11-26 (R55, R56, R57; the amended playtest-agent clause of R6; C9 "What `/build` does with a `[feel]` unit", "UNVERIFIED motion", "Standing answers and unattended runs", "Edge cases"; C8 "What a caller does with the code"). In the incident playtest-agent was routed only to experience (TEDD) projects, so a general project whose key story was experiential never got a feel review; ux-agent looked at single screenshots; and the scene became pure functions with a seeded random source so that 538 unit tests could pin it, and what they pinned was a slideshow. Today: `global/commands/build.md` has step 2 (dev-agent, or ui-agent for a `[ui]` task), step 2b (ux-agent on ONE screenshot; "say the visual half is UNVERIFIED"), step 3 (qa-agent), step 3b (playtest-agent, "EXPERIENCE / TEDD projects, interactive units ONLY") and step 4 (close-unit, with `-UxReviewed` and `-Playtested`); `global/commands/taskmap.md` and taskmap-agent write `[ui]`, `[e2e]` and `[human]` before the `(Story ...)` part of a heading; ux-agent and playtest-agent have Bash and `describe_image` and do not edit.
- **Behavior:**
  - taskmap-agent and `/taskmap` (R55; C9 "The tag"): a task is tagged `[feel]` when its acceptance is experiential - motion, animation, "looks like", depth, mood - and a story whose Goal is experiential gets at least one `[feel]` task, in ANY project kind. The tag stands after `T<id> - ` and before the title. A re-run tags OPEN tasks only, never a ticked one, and its report names every tag it added, by task id.
  - `/build`, for a `[feel]` unit, in this order (C9): step 2, ui-agent builds it; step 2b, ux-agent reviews the surface AND its motion on the frames of `dad motion-check`, and its P1 and P2 go back to ui-agent; step 3, qa-agent accepts the task, and that acceptance runs `dad motion-check`; step 3b, playtest-agent - in any project kind, a TEDD is not required - returns the look-and-feel protocol; then the orchestrator relays the protocol, the path of the contact sheet and the COMPLETE sign-off command line for this unit (with `-UxReviewed` where step 2b ran) and stops work on this unit. It does not run `close-unit` for it, with the flag or without. The owner looks and types the command in a terminal, or says what is wrong, and those words go back to ui-agent.
  - What a caller does with the exit code (C8): 0 with MOVING - the page moves, and whether it is the chosen KIND is still ux-agent's reading (P2) and the owner's sign-off; 0 with MOVING and the note that the `Kind` line reads `no motion` or `static` - ux-agent reports P2; 1 - ux-agent reports P1 and qa-agent fails the acceptance back to the builder; 2 - the call was wrong, correct it and run again; 3 and 4 - the motion is UNVERIFIED, written with the tool's message: not a failed test, the build goes on, and NEVER a pass. No code of the tool closes or waives a feel gate, 0 included.
  - ux-agent (R56): it checks motion against STYLE.md `## Motion` on the frames (by default 4, about 1.5 s apart) and on the reduced-motion frames, read from the contact sheet; P1 when a surface that STYLE.md says moves is static - little or no displacement between frames; P2 when the motion contradicts the chosen direction (for example sway in place where parallax travel was chosen). When the frames cannot be captured it marks the motion UNVERIFIED; it never passes silently.
  - UNVERIFIED (C9): on a `[feel]` unit the orchestrator passes the word UNVERIFIED and the tool's message to the owner with the protocol, and the unit stays open until the console sign-off. When ux-agent reports the motion UNVERIFIED on a unit that is NOT tagged, `/build` itself writes `[feel]` into that task's heading in TASKS.md, in the tag's place, and says in its output that it did and why.
  - playtest-agent (R6 as amended; R55): besides the playtest of an experience project, which is unchanged, it serves a `[feel]` unit in ANY project kind and returns a concrete look-and-feel protocol - what to watch for, for how long, at what window sizes - drawn from STYLE.md `## Motion`. It does not edit, does not judge the feel and closes nothing.
  - End of scope (C9): a `/build` run that ends with open `[feel]` tasks lists them in its end-of-scope report - the `[feel]` lines of `dad doc-stats -HumanGates`, each with its sign-off command line - and every exempt id with its reason. A standing answer never satisfies the gate; the command file says so and says why (a model's input is not a console).
  - Two bans, in the prompts of dev-agent, qa-agent, ui-agent, hygiene-agent and taskmap-agent and in `/build` (C9 "Edge cases"): an agent never removes a `[feel]` tag, and never writes `grades/feel-exempt.txt`. Adding the tag is always allowed.
  - R57, in the prompts of dev-agent, ui-agent and qa-agent: inject the clock and the random source so the code is testable, and do NOT reshape continuous motion into discrete or static behaviour just to make it unit-testable; the invariants (R54) are unit-tested; the motion itself is verified end to end with `dad motion-check`, run from qa-agent's acceptance of the `[feel]` task.
- **Data / interfaces:** `global/commands/build.md`, `global/commands/taskmap.md`, `global/agents/taskmap-agent.md`, `ux-agent.md`, `playtest-agent.md`, `dev-agent.md`, `ui-agent.md`, `qa-agent.md`, `hygiene-agent.md`; `CHANGELOG.md` (this story's paragraph); `test-kit.ps1`. After the change to `global/`: `install.cmd` again.
- **Dependencies:** S59 and S60 (the tool and its exit codes), S61 (`## Motion`), S63 (the flag, the refusal text, `-HumanGates`). S58, when built, changes nothing here: the frontmatter of the agent files keeps `name:`, `description:`, `tools:` in that order.
- **Acceptance (testable):** every anchor case is seeded - the same check fails on a copy of the file with that anchor removed.
  - [ ] AC1 (`[feel]` tagging): `global/agents/taskmap-agent.md` and `global/commands/taskmap.md` each hold: the literal `[feel]`; the five words motion, animation, "looks like", depth and mood for what is experiential; a sentence that a story whose Goal is experiential gets at least one `[feel]` task in ANY project kind, general or experience; the example heading shape with the tag after `T<id> - ` and before the title; a sentence that a re-run tags OPEN tasks only and never a ticked one; a sentence that the report names every tag added, by task id.
  - [ ] AC2 (`[feel]` routing): `global/commands/build.md` holds, for a `[feel]` unit and in this order in the file: `ui-agent`; `ux-agent` with `dad motion-check`; `qa-agent` with `dad motion-check`; `playtest-agent` with the words that it is spawned in ANY project kind and that `docs/TEDD.md` is not required; then the relay of the protocol, the contact sheet's path and the sign-off line holding `-FeelReviewed -FeelNote`; and a sentence that the orchestrator does NOT run `close-unit` for a `[feel]` unit, with the flag or without, and stops. Step 3b no longer limits playtest-agent to experience projects for a `[feel]` unit.
  - [ ] AC3 (exit codes and UNVERIFIED): `build.md` holds the five codes with what the caller does - `P1` beside 1, "run again" beside 2, `UNVERIFIED` beside 3 and 4 - a sentence that 3 and 4 are never a pass, and a sentence that no exit code of the tool closes or waives a feel gate; and the rule that when ux-agent reports the motion UNVERIFIED on a unit that is not tagged, `/build` writes `[feel]` into that task's heading and says that it did and why.
  - [ ] AC4 (end of scope and standing answers): `build.md`, in its `## End of scope` section, holds `dad doc-stats -HumanGates`, the open `[feel]` tasks each with its sign-off command line, and every exempt id with its reason; and the file holds a sentence that a standing answer ("take your recommended option") never satisfies a feel gate.
  - [ ] AC5 (ux-agent): `global/agents/ux-agent.md` holds: STYLE.md `## Motion`; `dad motion-check`; several frames over time from ONE page load and the reduced-motion frames; the contact sheet; `P1` for a surface that STYLE.md says moves and that is static; `P2` for motion that contradicts the chosen direction, with the sway-against-parallax example; `P2` for a page that moves where the `Kind` line reads `no motion`; `UNVERIFIED` when the frames cannot be captured, with a sentence that this is never a pass.
  - [ ] AC6 (playtest-agent): `global/agents/playtest-agent.md` holds: `[feel]`; ANY project kind; a look-and-feel protocol with what to watch for, for how long, at what window sizes; STYLE.md `## Motion` as its source; a sentence that it does not judge the feel and closes nothing; and its `description:` frontmatter no longer says that it is for experience projects only. The existing playtest anchors for an experience project are still there.
  - [ ] AC7 (R57): `dev-agent.md`, `ui-agent.md` and `qa-agent.md` each hold a sentence to inject the clock and the random source, and a sentence NOT to reshape continuous motion into discrete or static behaviour to make it unit-testable; `qa-agent.md` also holds `dad motion-check` as the end-to-end check run at its acceptance of a `[feel]` task, that exit 1 fails the acceptance back to the builder, and that exit 3 or 4 is UNVERIFIED and not a pass.
  - [ ] AC8 (the two bans): each of `dev-agent.md`, `qa-agent.md`, `ui-agent.md`, `hygiene-agent.md`, `taskmap-agent.md` and `build.md` holds a sentence that an agent never removes a `[feel]` tag and a sentence that an agent never writes `grades/feel-exempt.txt`.
  - [ ] AC9 (routing meets the gate, on a fixture - no model in the loop): on S63's fixture, with an OPEN untagged task T13.1 of a story S13, the case does by hand what `build.md` tells the orchestrator to do after an UNVERIFIED report - it rewrites the heading to `### [ ] T13.1 - [feel] the upload tile develops in   (Story S13)` and commits it - and from then on `dad close-unit -Id T13.1 -Title "upload tile"` is refused with the FEEL GATE line and `dad doc-stats -HumanGates` lists T13.1; the sign-off line printed by the refusal is the one `build.md` tells the orchestrator to relay, flag for flag.
  - [ ] AC10 (inventory): the existing cases on agent frontmatter names, on agents referenced by commands, on commands naming the Task tool and on ASCII-only text pass with the edited files; every edited agent file still begins with `name:`, `description:`, `tools:` in that order.
- **Dev notes:** these files are prose for a model, so what the suite can hold is their anchors and, in AC9, that the words in `build.md` and the behaviour of the scripts agree - not that a model follows them; that a `/build` run really stops and hands the line over is seen in the owner's verification run (S65). "`[feel]` tagging and routing" of the owner's prompt is therefore covered three ways: the tag's recognition by the scripts (S63 AC1, AC8), the anchors here (AC1, AC2), and the owner's run. Keep each edit small and in the step it belongs to: step 2b gains the frames, step 3 the motion check, step 3b the `[feel]` case beside the unchanged experience case, step 4 a pointer that a `[feel]` unit is NOT closed by the orchestrator. ux-agent reads images through `describe_image`: the contact sheet is the one image that shows all frames side by side, which is why C8 writes it. The tool's exit code reaches ux-agent and qa-agent through `dad.cmd` (S59 AC8). `/build` adding a tag is the one edit of TASKS.md an orchestrator makes outside `close-unit`; C9 allows it because adding is always allowed. Nothing in this story changes `-Playtested` or the playtest of an experience project (C9 invariant v).

### Story S65: The documents, the owner's short check, the end report and the release of the 0.64.0 cut   (R53, R55, R56)   <!-- Status: DONE closed:close-unit -->
- **Goal:** someone who reads the GUIDE or the CHEATSHEET finds what 0.64.0 ships - the `[feel]` tag, the FEEL GATE and its console sign-off, the exemption file, `dad motion-check`, STYLE.md `## Motion` and the `[feel]` contract finding; the owner has SEEN `dad motion-check` once on a real page and its contact sheet; and 0.64.0 is dated with its numbers written down, then merged into main, tagged and pushed on the owner's go.
- **Rescoped 2026-12-02 by the owner:** 0.64.0 is CUT at S59, S60, S61, S62 and T63.1-T63.2 of S63 (the `[feel]` close gate, its console sign-off, the exemption file). T63.3-T63.5, S64 (taskmap tagging, `/build` routing of a `[feel]` unit) and S66 (`dad dashboard`) ship as 0.64.1 and later patch releases, each with its own docs; their documents and the full `/proto` + `/build` verification run are S67's. AC3, AC4 and AC6 moved to S67 (numbers kept); AC1, AC5 and AC8 are reworded to the cut.
- **Context:** the owner's prompt of 2026-11-26, "Docs" and "Done", and the owner's cut of 2026-12-02. The prompts and command files of the cut are S61 and S62 and the RECIPES entry is S60; what is left are the documents a person reads, the owner's short check, the short report, and the release bookkeeping of CLAUDE.md "Working agreement". The console sign-off of S63 refuses any input that is not a console, so the run that exercises it at the owner's console is S67's, with the `/build` routing that hands the sign-off line over.
- **Behavior:**
  - `CHEATSHEET.md`: the `close-unit` flags gain `-FeelReviewed -FeelNote "<what I saw>"` (console only); the task tags gain `[feel]`; the `dad` subcommands gain `dad motion-check <url>` with its exit codes in one line. `docs/GUIDE.md` (and README where it lists what a release added): STYLE.md `## Motion` and who chooses it; that contracts pin behaviour and not feel - architect-agent's rule and the `[feel]` contract finding; the feel gate - the FEEL GATE refusal, the sign-off `-FeelReviewed -FeelNote` at a console, the `Feel-reviewed:` trailer, `grades/feel-exempt.txt` with its required reason; `dad motion-check` and the contact sheet. They do NOT describe the `/build` routing, the taskmap tagging, the `-HumanGates` listing, the closed-task or removed-tag findings or `dad dashboard` - those are documented with the patch that ships them (S67).
  - The owner's short check: the orchestrator walks the owner through `dad motion-check` on a real animated page and its contact sheet. The full verification run through `/proto` and `/build` is S67's.
  - The end report, in the conversation and not in a file of its own (CLAUDE.md: summaries go in chat): what shipped; tests before -> after; findings before -> after; any open STOP decision. Its numbers go into the CHANGELOG entry.
  - Release: after its own paragraph this story replaces `in progress` in the heading `## 0.64.0 - in progress` with the release date; then, on the owner's go and not before, the working branch is merged into main, tagged and pushed.
- **Data / interfaces:** `CHEATSHEET.md`, `docs/GUIDE.md`, `README.md`, `CHANGELOG.md`, `test-kit.ps1` (the document cases); git (the merge into main, the tag and the push, on the owner's go). Nothing in `global/` and no script.
- **Dependencies:** S59, S60, S61, S62 and T63.1-T63.2 of S63. Not T63.3-T63.5, S64 or S66 (S67).
- **Acceptance (testable):** AC1-AC2 and AC7-AC8 are suite cases or checks on files; AC5 is FOR THE OWNER - no suite case and no agent settles it, and the story is not closed on an agent's word that it was done. AC3, AC4 and AC6 moved to S67; their numbers stay so that existing citations resolve.
  - [ ] AC1: `CHEATSHEET.md` names `-FeelReviewed`, `-FeelNote`, `[feel]` and `dad motion-check`; README or GUIDE names those four and `## Motion`, `FEEL GATE`, `Feel-reviewed:`, `grades/feel-exempt.txt`, the `[feel]` contract finding and architect-agent's rule that contracts pin behaviour and not feel (a case in the shape of T46.18, with its seeds). `dad doc-stats -HumanGates` and `UNVERIFIED` moved to S67 AC1 (rescoped 2026-12-02).
  - [ ] AC2: every count of commands, agents and `dad` subcommands that a kit document states still equals what the kit holds (the existing count and inventory cases pass), and `dad` with no arguments lists `dad motion-check`.
  - [ ] AC3: moved to S67 (rescoped 2026-12-02) - S67 AC3.
  - [ ] AC4: moved to S67 (rescoped 2026-12-02) - S67 AC4.
  - [ ] AC5 (OWNER, the short check): the orchestrator walks the owner through `dad motion-check` on a real animated page - the kit's own `site/index.html` qualifies; the `contact-sheet.png` that run wrote exists under the `_tmp\motion-check\` of the project it ran in (gitignored), shows the frames side by side with the reduced-motion ones marked, and the owner has looked at it; its `summary.json` says MOVING, the minimum in use and where it came from; the owner's words on it go into the CHANGELOG entry.
  - [ ] AC6: moved to S67 (rescoped 2026-12-02) - S67 AC6.
  - [ ] AC7: the full suite, `test-kit.ps1` without `-SkipBuild`, prints `0 failed`; the report gives the number of cases before the release and after it, the number of SKIPs with their reasons - on the owner's machine no browser case of S59-S61 is among them - and the `doc-stats -Findings` output of the kit repository before and after.
  - [ ] AC8: the first release heading of `CHANGELOG.md` is `## 0.64.0 - <YYYY-MM-DD>` with no `in progress`; the entry holds the incident record with its numbers (S59 AC10), a paragraph for each of S59-S62, one for the shipped part of S63 (T63.1-T63.2) and one for S65, the measured numbers of the report (cases before -> after, findings before -> after) and the result of the owner's short check (AC5); `VERSION` and the README banner say 0.64.0. Then, on the owner's go and not before, the working branch is merged into main, the release is tagged and main and the tag are pushed.
- **Dev notes:** AC5 is the owner's short check of the cut (owner, 2026-12-02); the one full run the owner's prompt asks for under "Done" - `/proto` and `/build` showing the Motion choice, a `[feel]` gate and a contact sheet - moved to S67 with AC3, AC4 and AC6, because it needs the `/build` routing of S64. AC5 is marked so that nobody mistakes it for something an agent may tick. The story close itself is an ordinary close. The page of the short check may be the kit's own `site/index.html` (outside the design, not a kit feature); the run writes only under the gitignored `_tmp\motion-check\`, so what the kit keeps of it is the paragraph in the CHANGELOG. The tag name follows the kit's earlier release tags; this story does not choose one. The STOP points of the owner's prompt - the flag name, the threshold default, anything that would make existing projects fail closed - were decided on 2026-11-26 (docs/TASKS.md, Open questions, "0.64.0, motion and feel", a-g); the report lists a STOP decision only if the build raised a new one, and the open questions written in S61 and S63 are the two known candidates. No report file is written (CLAUDE.md "Working agreement": ONE status file; summaries go in chat).

### Story S66: `dad dashboard` - every close regenerates a self-contained, computed `_site/dash.html` and commits it with the close   (R59)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a person sees the state of a project in one offline page that is always as true as the last close: design status, done/total, the next unit, open stories, grades, blockers and human gates, recent closes and findings - every figure computed from the files, and git keeping the page's history.
- **Rescoped 2026-12-02 (owner):** ships in 0.64.1 or later, not in 0.64.0; its CHANGELOG paragraph goes under that patch release's `## <version> - in progress` heading, and S67, not S65, dates it.
- **Context:** R59 (docs/DESIGN.md:878, change status-dashboard-page, added 2026-11-30 by the owner) is the contract; this story does not restate or widen it. Today `docs/STATUS.md` is the dashboard: `close-unit.ps1` step "2c) keep the dashboard true" (around line 997) regenerates its Snapshot through `doc-stats -UpdateStatus`, never fatally (a WARN on failure). `doc-stats.ps1` already parses DESIGN `Status:`, STORIES, TASKS, `grades/` and prints the STATE FACTS and the `-Findings` lines. The owner (2026-11-30) puts this story in release 0.64.0 and builds it BEFORE S65, which dates the release.
- **Behavior:**
  - `dad dashboard [-ProjectDir <dir>]` (`dashboard.ps1` + `dashboard.cmd` at the kit root; PowerShell only) writes ONE file `_site/dash.html` under the project (default: the current directory), creating `_site/` when missing.
  - Sources, never authored by a model: the parsing of `doc-stats.ps1` reused (its STATE FACTS and `-Findings` output), not a second parser; `grades/<id>_GRADE.md` for the grade per graded story; `grades/gates-log.jsonl` and `git log` for the recent closes with their commit; the narrative sections of `docs/STATUS.md` shown verbatim under a label saying they are composed, not computed.
  - Content as R59 lists it: design status; stories and tasks done/total; the next unit; each open story with its task progress; grades; blockers and WAITS-FOR-HUMAN / `[human]` items; recent closes; current findings.
  - Presentation: inline CSS and at most a little inline script, no external URL of any kind; color carries done / in progress / blocked / waiting on the owner and every state also has a text label; a light and a dark palette; light CSS-only motion, off under `prefers-reduced-motion: reduce`. Non-ASCII glyphs are written as HTML entities.
  - Determinism: no wall-clock time - only dates and ids from the files and the last commit - so two runs on the same tree are byte-identical.
  - `close-unit` runs it on every close after the Snapshot step and stages `_site/dash.html` into the close's own commit; a failed render prints a WARN and the close goes on.
  - `_site/` is tracked: `new-project` and `upgrade-project` do not add it to `.gitignore`; the kit repo tracks its own `_site/dash.html`. `dad` with no arguments lists `dashboard`; the uninstall lists and the `.cmd`-wrapper rule cover the new script.
- **Data / interfaces:** new `dashboard.ps1`, `dashboard.cmd`; `close-unit.ps1` (the call after step 2c and the staging), `dad.cmd` (usage text + dispatch), `uninstall.ps1` lists, `new-project.ps1` / `upgrade-project.ps1` (only if they touch `.gitignore` for `_site/`), possibly `doc-stats.ps1` (expose its parsed facts to a caller without changing its output), `_site/dash.html` of the kit repo, `CHANGELOG.md` (this story's paragraph in `## 0.64.0 - in progress`), `test-kit.ps1`.
- **Dependencies:** none of S59-S65 in code. Built before S65 (S65 dates 0.64.0). Reuses `doc-stats.ps1` and close-unit's Snapshot step as they are.
- **Acceptance (testable):** fixture = a sandbox project built the way the existing doc-stats / close-unit cases build theirs (git repo, CLAUDE.md with a build command, DESIGN, STORIES, TASKS, one `grades/<id>_GRADE.md`, a `gates-log.jsonl`, a STATUS.md with a narrative section).
  - [ ] AC1 (self-contained): `dad dashboard -ProjectDir <fixture>` exits 0 and writes `_site/dash.html`; the file holds no `http://`, no `https://`, no `src=` or `href=` beginning `//`, and no `@import url`.
  - [ ] AC2 (ASCII): `dashboard.ps1`, `dashboard.cmd` and the written `dash.html` are ASCII-only (the existing ASCII-only case covers the scripts); a glyph on the page appears as an HTML entity.
  - [ ] AC3 (reduced motion): the page holds a `@media (prefers-reduced-motion: reduce)` block that turns the page's animations/transitions off.
  - [ ] AC4 (color is not the only carrier): each of the four states present on the fixture (done, in progress, blocked, waiting on the owner) appears with its text label beside its color class; the page holds both a light and a dark palette (a `prefers-color-scheme: dark` block or equivalent).
  - [ ] AC5 (computed figures): the design status, stories done/total, tasks done/total and the next unit on the page equal the STATE FACTS `dad doc-stats` prints on the same fixture; the fixture's grade, a `[human]` task and a `-Findings` line appear on the page; the STATUS.md narrative appears verbatim under the "composed" label.
  - [ ] AC6 (deterministic): two runs on the same tree give byte-identical files; the page holds no time of day that is not taken from the files or the last commit.
  - [ ] AC7 (in the close commit): `dad close-unit` of a task on the fixture leaves `_site/dash.html` in that close's commit (`git show --name-only HEAD` lists it) and `git status --porcelain` empty; a re-run of `dad dashboard` afterwards leaves `git status` clean.
  - [ ] AC8 (never fatal): with the render forced to fail (a seam or a broken `dashboard.ps1` in the sandbox), `close-unit` prints a WARN naming the dashboard, exits 0 and commits the close.
  - [ ] AC9 (tracked, not ignored): the `.gitignore` `new-project` writes, and one `upgrade-project` leaves after it runs, hold no `_site` line.
  - [ ] AC10 (inventory): `dad` with no arguments lists `dashboard`; the existing cases on uninstall lists, `.cmd` wrappers and ASCII-only text pass with the new files.
- **Dev notes:** every new Test-Case must be shown FAILING against a seeded defect (then restored) in the dev or qa report before the unit closes (CLAUDE.md, retro of 2026-11-28) - e.g. seed an `https://` font link, a `Get-Date` time stamp, a removed reduced-motion block, a missing `git add` of the page. Reuse doc-stats by calling it (or a function it exposes) rather than re-parsing the files; doc-stats' own output must stay byte-identical. The page's call in close-unit sits beside the Snapshot step and joins what that step's undo rolls back when a close is refused before the commit (the "bookkeeping ROLLED BACK" path), so a refused close leaves no new `dash.html` behind. DECIDED (owner, 2026-11-30): the dashboard has its OWN style, separate from any project's STYLE.md - the kit fixes its palette and its light CSS-only motion (off under `prefers-reduced-motion: reduce`); the page does not read a project's STYLE.md, and R53's choose-the-motion rule does not apply to it.

### Story S67: 0.64.x - the docs and the owner's verification for the feel routing, the remaining feel-gate work and the dashboard   (R53, R55, R56, R59)   <!-- Status: DONE closed:close-unit -->
- **Goal:** every patch release after the 0.64.0 cut (0.64.1, 0.64.2, ...) is documented and dated as its stories close, and once `/build` routes a `[feel]` unit the owner has SEEN the whole loop once in a scratch project - the Motion choice, a `[feel]` gate held at the console, a contact sheet.
- **Context:** the owner's cut of 2026-12-02 (S65 "Rescoped"): T63.3-T63.5 (the removed-tag refusal, the human-gate listing, the `[feel]` findings for closed tasks), S64 (taskmap tagging, `/build` routing of a `[feel]` unit) and S66 (`dad dashboard`) ship as 0.64.1 and later patch releases, each with its own docs. S65's criteria that depend on that work moved here; AC3, AC4 and AC6 keep the numbers they had in S65. The verification run needs a PERSON at a console BY DESIGN: the sign-off of S63 refuses any input that is not a console, so no suite case and no agent can perform it - that is the feature, not a gap in the tests.
- **Behavior:**
  - Each patch release: the first story that ships in it bumps `VERSION` and the README banner and opens `## <version> - in progress` at the top of `CHANGELOG.md`; every story close in it adds that story's paragraph with its measured numbers; it is dated when its stories close (CLAUDE.md "Working agreement"). Which work goes into which patch is the owner's call.
  - Documents, with the patch that ships each piece: `CHEATSHEET.md`, `docs/GUIDE.md` (and README where it lists what a release added) gain the `/build` routing of a `[feel]` unit (ui-agent, ux-agent on the frames, qa-agent with `dad motion-check`, playtest-agent in any project kind, then STOP with the sign-off line), taskmap-agent's `[feel]` tagging, the removed-tag refusal, `dad doc-stats -HumanGates` for open `[feel]` tasks, the `[feel]` findings for closed tasks with no recorded review and for a removed tag, that UNVERIFIED is never a pass, and `dad dashboard`.
  - The verification run, by the owner, in a scratch project outside the kit repository, in the patch that ships S64's routing: an animated background is built with `/proto`, then with `/build`; the run shows the STYLE.md Motion choice, a `[feel]` gate and a `dad motion-check` contact sheet.
  - The end report of each patch, in the conversation and not in a file (CLAUDE.md: summaries go in chat): what shipped; tests before -> after; findings before -> after; any open STOP decision. Its numbers go into that patch's CHANGELOG entry.
- **Data / interfaces:** `CHEATSHEET.md`, `docs/GUIDE.md`, `README.md`, `CHANGELOG.md`, `VERSION`, `test-kit.ps1` (the document cases). Nothing in `global/` and no script.
- **Dependencies:** S63 (the rest: T63.3-T63.5), S64 and S66; after S65 (0.64.0 released). Each document criterion needs only the story that ships its piece; AC3-AC6 need S64 and T63.4.
- **Acceptance (testable):** AC1-AC2 and AC7-AC8 are suite cases or checks on files, held at each patch; AC3-AC6 are FOR THE OWNER, at a console, in a scratch project - no suite case and no agent settles them, and the story is not closed on an agent's word that they were done.
  - [ ] AC1: once the pieces have shipped, README or GUIDE names `dad doc-stats -HumanGates`, `UNVERIFIED`, the `/build` routing of a `[feel]` unit with playtest-agent in any project kind, taskmap-agent's `[feel]` tagging, the removed-tag refusal and the `[feel]` finding for closed tasks with no recorded review; `CHEATSHEET.md` names `dad dashboard` (a case in the shape of T46.18, with its seeds; each name lands with the patch that ships it).
  - [ ] AC2: after each patch, every count of commands, agents and `dad` subcommands that a kit document states still equals what the kit holds (the existing count and inventory cases pass), and `dad` with no arguments lists `dad motion-check` and, from the patch that ships S66, `dashboard`.
  - [ ] AC3 (OWNER; was S65 AC3): in the scratch project `/proto` builds an animated background; before it ends it has recorded a DATED motion decision in `docs/STYLE.md` under `## Motion` with a `- Kind:` line that is the owner's pick, the design doc holds no motion decision, and `/proto` offered a `dad motion-check` look.
  - [ ] AC4 (OWNER; was S65 AC4): in the scratch project, with a design in which `/design` step 2c proposed two or three motion directions and WAITED for the pick, `/taskmap` tagged at least one task `[feel]`, and `/build` took that task through ui-agent, ux-agent, qa-agent and playtest-agent and then STOPPED with the protocol and the sign-off line; a `close-unit` for it from the agent's side was refused with the FEEL GATE line (or was not tried); `dad doc-stats -HumanGates` listed it; the owner looked, typed the sign-off in a terminal, the task was ticked and its commit carries `Feel-reviewed:` with the note as typed (this also settles S63 AC13).
  - [ ] AC5 (OWNER): a `contact-sheet.png` written by `dad motion-check` in that run exists under the scratch project's `_tmp\motion-check\`, shows the frames side by side with the reduced-motion ones marked, and the owner has looked at it; its `summary.json` says MOVING, the minimum in use and where it came from.
  - [ ] AC6 (OWNER; was S65 AC6): the owner says whether the motion built in that run is the kind chosen in STYLE.md - yes, or what is wrong, in the owner's words; either answer is recorded in the CHANGELOG entry of that patch, and on a "no" the report lists it as an open STOP decision for the owner (what it means for the release is the owner's to say).
  - [ ] AC7: before each patch is dated, the full suite, `test-kit.ps1` without `-SkipBuild`, prints `0 failed`; the report gives the number of cases before and after the patch, the number of SKIPs with their reasons - on the owner's machine no browser case of S59-S61 is among them - and the `doc-stats -Findings` output of the kit repository before and after.
  - [ ] AC8: each patch's heading in `CHANGELOG.md` is `## 0.64.<n> - <YYYY-MM-DD>` with no `in progress` once its stories have closed; the entry holds a paragraph for each story (or part of one) it shipped and the measured numbers of its report, and the patch that ships S64 holds the result of the owner's run (AC3-AC6); `VERSION` and the README banner say that version. The release is made as 0.64.0's was (S65 AC8) and is never automatic: on the owner's go for THAT patch and not before, it is merged into main, tagged and pushed.
- **Dev notes:** AC3-AC6 are the one run the owner's prompt of 2026-11-26 asks for under "Done", moved here from S65 on 2026-12-02 because it needs S64's routing; they are written as acceptance so that the story cannot be closed without them. Only the `[feel]` task INSIDE the scratch project needs the console sign-off; the story close itself is an ordinary close. The scratch project lives outside the kit repository and is not committed to it; what the kit keeps of the run is the paragraph in the CHANGELOG. The open questions written in S61 and S63 are the known STOP candidates. No report file is written (CLAUDE.md "Working agreement").

### Story S68: upgrade-project says what it discards - a refreshed kit-owned CLAUDE.md section that held project-local lines names them, and keeps a copy   (R15)   <!-- Status: DONE closed:close-unit -->
- **Goal:** an upgrade never silently deletes a line the project's owner wrote. Where the kit's refresh of a kit-owned `CLAUDE.md` section would drop project-local content, the owner is told which lines, and where to put them so they survive.
- **Context:** gdn1 (2026-12-03): the upgrade to 0.64.0 deleted a project-local note (run `keepalive.sh` before and `keepalive.sh --repair` after every story close) that sat inside a kit-owned section; the agent noticed only because the project is in git, and restored it with `git checkout CLAUDE.md`. By design `upgrade-project.ps1` (step 3, "CLAUDE.md section refresh", `$kitPrefixes` and the loop that calls `Add-Section $out $t[0] $t[1]`) replaces the WHOLE body of each kit-owned section (Modes, Design doc, Proven recipes, Secrets, Web / grounding, Hybrid, Working agreement) with the template's; that is R15 and stays. What is missing is any notice. The upgrade already prints what it adds (S50), so a deletion should be at least as loud.
- **Behavior:**
  - Before a kit-owned section is replaced, the upgrade compares the project's body with the template's body. A non-blank project line that is not in the template body (compared trimmed, ignoring line endings; a re-wording of a kit line counts as a changed line) is project-local content that the refresh will discard.
  - For each such section it prints a WARN naming the section header and listing the discarded lines (each line truncated to a readable width, at most a small fixed number shown, then "and N more"), and says in one sentence that kit sections are rewritten on every upgrade and that project rules belong under a heading the kit does not own (for example `## Project rules`).
  - It writes the full discarded text of every section to `_tmp\upgrade-discarded-<yyyymmdd-hhmmss>.md` (the scratch folder; the path is printed) before the replacement, so nothing is lost even in a project without git. A project with nothing to discard prints no WARN and writes no file.
  - The replacement itself is unchanged: the kit section still wins, the file's line endings and every other byte are preserved (S27), and a second run changes nothing and warns about nothing (the discarded lines are gone by then).
  - Not in scope: merging, keeping or relocating the lines automatically; a flag to preserve them. The owner moves them, informed by the WARN.
- **Data / interfaces:** `upgrade-project.ps1` (the section loop of step 3 and the end-of-run notes), `README.md` / `docs/GUIDE.md` (one sentence where the kit-owned sections are described: put project rules under your own heading), `CHANGELOG.md` (this story's paragraph), `test-kit.ps1`. DESIGN R15 describes the splice and says user sections are preserved; this story adds the notice and the copy, so R15 may need one amending clause through `/change` before the story is built (S50 got one at an unlock) - the owner decides.
- **Dependencies:** none in code (S27 line endings and S50's closing notes are already shipped).
- **Acceptance (testable):** fixture = a sandbox project built as the existing `upgrade-project` cases build theirs, whose `CLAUDE.md` has an extra non-template line inside `## Working agreement`.
  - [ ] AC1: upgrading the fixture prints a WARN that names `## Working agreement` and quotes the extra line; the section in the written file equals the template's (the line is gone, as before).
  - [ ] AC2: `_tmp\upgrade-discarded-*.md` exists after that run, holds the extra line verbatim under its section header, and its path is printed.
  - [ ] AC3: a project whose kit-owned sections already match the template (or differ only in line endings or trailing blank lines) prints no discard WARN and writes no `upgrade-discarded` file; a second run on the AC1 fixture warns about nothing.
  - [ ] AC4: an extra line inside a project-owned section (for example `## Stack`) is preserved byte-for-byte and is never reported.
  - [ ] AC5: an LF file stays LF and a CRLF file stays CRLF through a run that discards a line (S27 still holds); the discarded-copy file is ASCII.
  - [ ] AC6: README or GUIDE tells the owner that kit sections are rewritten on upgrade and project rules go under a heading of their own.
- **Dev notes:** every new Test-Case must be shown FAILING against a seeded defect (then restored) in the dev or qa report before the unit closes (CLAUDE.md, retro of 2026-11-28) - e.g. seed a diff that ignores the extra line, or a copy written after the replacement. Compare on trimmed lines so a CRLF project does not WARN on every line. Never fatal: a failure to write the copy prints a WARN and the upgrade goes on. The `_tmp` copy is swept at a story close (an hour old), which is acceptable - the WARN is the primary notice; say so in the message. Origin of the case: gdn1, 2026-12-03.

### Story S73: Versioning strategy and E0 / E1 - a scaffolded project records how it is versioned, and lays its epics out foundation-first with the architect   (R63)   <!-- Status: DONE closed:close-unit -->
- **Goal:** no project reaches stories without a versioning strategy and without an E0 (foundation) and E1 (first feature epic) behind it, so the first feature story lands on a project that can already build, test and release.
- **Context:** R63 (applied 2026-12-06 from the change `early-versioning-and-epics`; the decided details are in `docs/changes/archive/2026-12-06-early-versioning-and-epics/proposal.md`). Today `/design` step 4 has the main session write epics (`E1`, `E2`, ...) with no versioning section, and `/stories` expands any epic. This kit's own DESIGN has no `## Epics` section and is untouched. A story is tagged to an epic by `(Epic E<n>)` in its heading; `doc-stats` already parses `### E<n>: <title>` blocks of `## Epics` (the `Serves:` check).
- **Behavior:**
  - **Scaffold.** `new-project.ps1` (`/scaffold`) writes two stubs into a new project and no epic: `VERSION` holding `0.1.0` and a `CHANGELOG.md` with an `## Unreleased` heading. The scheme is not known at scaffold time (there is NO default scheme), so `0.1.0` is the starting value (the owner's choice, 2026-12-07), which `/design` replaces if the chosen scheme starts elsewhere.
  - **Design template.** `templates/_common/docs/DESIGN.md` gains a `## Versioning` section with four lines to fill: `- Scheme:`, `- Version file:`, `- A bump means:` (what a major, a minor and a patch are), `- Bumped when:` (when the version is bumped and the changelog entry opened). `## Epics` gains a comment that E0 is Foundation and E1 is the MVP.
  - **`/design` step 4 (the architect leads).** `global/commands/design.md` step 4 spawns `architect-agent` (Task tool) to propose the epic layout and E0, instead of the main session writing the epics. The agent proposes, the owner confirms each epic (the Goal check 4a and the pricing ask 4b still apply, unchanged), and the agent writes the confirmed epics. E0 is proposed per project from the design, not from a fixed list: the agent works from a checklist (repository and ignore rules, build and test commands, secrets by name and `.env.example`, configuration, logging and error baseline, the version file and changelog, and where the project has them CI, deployment, a UI shell, a data store); every checklist item it leaves out is named with its reason, and the owner approves each E0 story-to-be. E0 is `### E0: Foundation` with a `Serves:` clause like any epic; E1 is `### E1: MVP` - the smallest set of features that does the project's one job end to end; E2 onward come after E1.
  - **Versioning is drafted by the architect, chosen by the owner.** At the end of step 4, once E1 and the later epics exist, `architect-agent` drafts the four `## Versioning` lines from them (E1 is the first release the scheme must name; later epics are the release train), proposes semantic versioning or calendar versioning from the project kind, and the owner chooses; the agent never fixes a scheme on its own. A project with NO stories drafts the same section directly with `/design`. The version file's value is set to the scheme's starting value.
  - **`/stories` refuses.** `global/commands/stories.md` expands a feature epic only when `## Epics` has both `E0` and `E1`; otherwise it writes nothing and says which is missing and to run `/design`. The same applies to a handed-over ADDED id only if its epic is a feature epic.
  - **`doc-stats` WARNs** (a `[epics]` or `[design]` line each, in `-Findings`; none blocks `/build`, and `close-unit` is unchanged): a project with a STORIES.md and a `## Epics` section that lacks `E0` or `E1`; a story tagged to an epic that is not in `## Epics`; a story tagged `E1` or later that is DONE while a story tagged `E0` is not (E0 is built first); a design with no `## Versioning` section or with an unfilled line (a value still in angle brackets), when its Status is LOCKED or it is being locked.
  - **Existing projects, forward only.** A design that already has numbered epics is never renumbered. If it has no `E0`, the architect adds one for the foundation work still missing, and a line in `## Epics`, `- E1-equivalent: E<n>`, names its first feature epic; `doc-stats` accepts that line as satisfying the `E1` check. Nothing DONE is touched. This kit's own DESIGN (no `## Epics` section) is exempt: the checks run only when `## Epics` exists.
  - Not in scope: the deployment review (`R64`, S74, which adds a step 2d before the architect's step 4); deciding which E0 stories a given project gets (the architect and the owner, per project); a mechanical check that a story under E0 is foundation work and one under E1 onward is feature work - a story's kind is not a field, so the architect and `librarian-agent` review it and `doc-stats` does not claim to.
- **Data / interfaces:** `new-project.ps1`, `templates/_common/docs/DESIGN.md` (and `TEDD.md` for an experience project), `global/agents/architect-agent.md` (a second job: epic layout, E0 checklist, versioning draft; its Contracts job is unchanged), `global/commands/design.md` (step 4, a step 4c for the versioning draft), `global/commands/stories.md`, `doc-stats.ps1`, `README.md` / `docs/GUIDE.md` / `CHEATSHEET.md` (the E0 / E1 rule and the Versioning section), `CHANGELOG.md` (this story's paragraph), `test-kit.ps1`. After editing global files: re-run `install.cmd`.
- **Dependencies:** none in code. S74 (R64) adds the deployment review that E0's CI and release stories read; this story works without it and treats CI and deployment as checklist items the owner may decline.
- **Acceptance (testable):** fixtures = a scaffolded sandbox project (as the existing `new-project` cases build theirs) and DESIGN / STORIES text written into a sandbox for the `doc-stats` cases.
  - [ ] AC1: `/scaffold` of a sandbox project leaves `VERSION` = `0.1.0` and a `CHANGELOG.md` with `## Unreleased`, and creates no epic (`## Epics` still holds only the placeholder).
  - [ ] AC2: the DESIGN template has `## Versioning` with the four labelled lines; `doc-stats` on a LOCKED design with an unfilled or missing `## Versioning` prints a WARN naming the missing line; on a filled one it prints none.
  - [ ] AC3: `doc-stats` on a design with stories and `## Epics` lacking `E0` (or `E1`) prints a WARN naming which; with both present it prints none; with `- E1-equivalent: E3` and no `E1` it prints none for `E1`.
  - [ ] AC4: a DONE story tagged `(Epic E1)` beside a TODO story tagged `(Epic E0)` makes `doc-stats` WARN that E0 is not finished; the same backlog with every E0 story DONE, or with no E0 stories, prints none. A story tagged to an epic absent from `## Epics` WARNs.
  - [ ] AC5: a design with no `## Epics` section (this kit's own shape) prints none of the E0 / E1 / epic-tag WARNs.
  - [ ] AC6: `global/commands/design.md` step 4 spawns `architect-agent` through the Task tool and names the E0 checklist, the owner's per-epic confirmation and the Versioning draft; `global/commands/stories.md` states the refusal when E0 or E1 is missing; `architect-agent.md` carries the epic-layout job and the rule that an omitted checklist item is named with its reason. The existing frontmatter / Task-tool / agent-reference inventory cases still pass.
  - [ ] AC7: README, GUIDE and CHEATSHEET each state that a project has E0 (foundation) and E1 (MVP) before its other epics and records a `## Versioning` section; a project with numbered epics adopts the rule forward only.
- **Dev notes:** the first story of a release bumps `VERSION` and the README banner and opens `## <version> - in progress` in `CHANGELOG.md` (CLAUDE.md; the next release is 0.65.0, confirmed by the owner 2026-12-07); release 0.65.0 was opened by T46.44 (e27a793), so this story does NOT bump `VERSION` again - it adds its paragraph to the open `## 0.65.0 - in progress` entry. Every new Test-Case must be shown FAILING against a seeded defect (then restored) before the unit closes (CLAUDE.md, retro of 2026-11-28) - e.g. drop the E0 check, accept a missing E1-equivalent. Reuse the epic-block regex already in `doc-stats.ps1` (the `Serves:` check) rather than a second parser; keep every kit text ASCII. The `0.1.0` starting value is the owner's (2026-12-07). The kit's own LOCKED design has no `## Versioning` section, so the new WARN fires on this repository until a `/change` adds one - accepted by the owner (2026-12-07); do not exempt the kit.

### Story S74: `deploy-agent` and the release review - current CI/CD guidance pinned for the stack, a boilerplate list for E0, and a research list the owner approves   (R64)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a project's pipeline, release and deployment boilerplate is built from guidance that is current and cited, decided once in `/design`, instead of from a model's memory in the middle of a feature story.
- **Context:** R64 (applied 2026-12-06 from the change `early-versioning-and-epics`; the decided details are in `docs/changes/archive/2026-12-06-early-versioning-and-epics/proposal.md`). The pattern is `security-agent` (`global/agents/security-agent.md`, `/design` step 2b, the `Security review:` header, `## Security decisions`, `dad source-stats -StaleDays 180`). The agent roster is pinned in three places that must agree: `global/agents/` (18 files), `models.json` `agentModels` (18 keys) and `uninstall.ps1` `$agents`; the suite pins the count 18 in the S58 cases, and DESIGN R6 and R58 name the 18.
- **Behavior:**
  - **The agent.** A new `global/agents/deploy-agent.md`, built like `security-agent`: ONLINE (`web_search`, `ingest_url`, `search_datasheets`, `list_datasheets`, `index_datasheets`, plus Read / Write / Edit / Grep / Bash). Given the chosen stack and the owner's deployment target, it finds the CURRENT (under about six months old) conventions for the build and test pipeline, release and versioning automation, artifact and container handling, and environments - from the platform's own documentation first - and says what is no longer recommended. It writes no application code and no story.
  - **Three outputs.** (1) Each decision pinned in the design's `## Release decisions` with a dated `[Snnn]` citation in `docs/SOURCES.md`. (2) A BOILERPLATE LIST (the pipeline file, the release script, the ignore and environment files, ...) returned to the orchestrator for the `architect-agent`'s E0 proposal (S73). (3) A RESEARCH LIST - the questions and platform or library documents the corpus lacks for deployment, each phrased so `/research` can run it or `/corpus` can ingest it; nothing on it is fetched until the owner approves it.
  - **Ownership against `security-agent`.** `security-agent` owns every decision about a secret, a credential, a permission or the pinning of a third-party action or image, including how a pipeline receives them. `deploy-agent` owns the pipeline's shape and CITES the `## Security decisions` entry; where none exists it records a question for the owner and does not decide it. Secrets are referenced by NAME only.
  - **No search, no review.** If the `local-tools` server is not connected the agent says so plainly and stops; it never returns guidance written from memory. `/design` then gives the owner the same three routes as for security (fix the server, decide `NOT-REQUIRED (<why>)`, or proceed corpus-only and label it so).
  - **`/design` step 2d.** `global/commands/design.md` gains step 2d between 2c and 3: it SUGGESTS `REQUIRED` or `NOT-REQUIRED (<why>)` from the project kind (a local-only script or tool, a library published nowhere, a throwaway proof of concept -> NOT-REQUIRED; a web app or service, a published package, anything with an artifact someone else installs -> REQUIRED), WAITS for the owner's answer, asks the owner for the deployment target (the agent does not choose it), spawns `deploy-agent` through the Task tool when REQUIRED, relays its findings, and sets the header to `DONE <date>` only on the owner's approval. Then `dad source-stats -StaleDays 180`.
  - **The header and the section.** `templates/_common/docs/DESIGN.md` (and `TEDD.md`) gain the header line `Release review: REQUIRED` under `Security review:` and an empty `## Release decisions` section. Values: `REQUIRED | NOT-REQUIRED (<why>) | DONE <YYYY-MM-DD>`.
  - **`doc-stats` WARNs, and no gate.** `Release review: DONE` with no cited source in `## Release decisions` WARNs; `REQUIRED` and not done WARNs. Neither blocks: `/build` Gate behaviour is unchanged for this header (`global/commands/build.md` is not given a refusal), because deployment is often settled after the first features exist. A design with no `Release review:` line (an older project, and this kit's own) prints nothing.
  - **The roster.** `models.json` `agentModels` gains `"deploy-agent": "quality"`; `uninstall.ps1` `$agents` gains it; `install.ps1` copies and pins it like the others; `dad doctor` reports 19. The suite's count cases move from 18 to 19 in the same task.
  - Not in scope: choosing a CI platform or a deployment target for any project; writing pipeline files (that is E0 work in the project, by `dev-agent`); a `/build` gate on the header; the `upgrade-project` path for adding the header to an existing project's design (the header is optional there until its next `/design`).
- **Data / interfaces:** `global/agents/deploy-agent.md` (new), `global/commands/design.md` (step 2d), `templates/_common/docs/DESIGN.md` and `TEDD.md`, `doc-stats.ps1`, `models.json`, `uninstall.ps1`, `install.ps1` (only if its agent handling is not already table-driven), `dad-doctor.ps1` (only if it hard-codes a count), `README.md` / `docs/GUIDE.md` / `CHEATSHEET.md` (the agent, step 2d, the header), `CHANGELOG.md` (this story's paragraph), `test-kit.ps1`. After editing global files: re-run `install.cmd`.
- **Dependencies:** S73 (the architect's step 4 consumes the boilerplate list; this story can land first, the list is then relayed to the owner). **A `/change` is needed before the roster task closes:** DESIGN R6 lists the agents and R58 says the table names 18 (also "the 18 agents of R58" in C10) - adding a 19th contradicts the LOCKED text until a proposal with `MODIFIED R6` and `MODIFIED R58` (and the C10 sentence) is applied by the owner. That proposal is `docs/changes/roster-and-epic-checks/proposal.md` - APPLIED by the owner on 2026-12-07 (66ee20c; archived under `docs/changes/archive/2026-12-07-roster-and-epic-checks/`), so R6, R58 and C10 name 19 agents and the roster task closes normally.
- **Acceptance (testable):**
  - [ ] AC1: `global/agents/deploy-agent.md` exists with valid frontmatter (`name: deploy-agent`, a description, the online tool list); its body states the three outputs, the ownership rule against `security-agent`, secrets by name only, and the stop-when-it-cannot-search rule. The frontmatter and inventory cases pass with it.
  - [ ] AC2: `models.json` `agentModels` has 19 keys with `deploy-agent` = `quality`; `uninstall.ps1` lists it; an install into a sandbox profile in Cloud mode leaves 19 installed agent copies, `deploy-agent` pinned to the `quality` alias's cloud id; Local leaves it unpinned (the S58 cases, moved to 19).
  - [ ] AC3: `global/commands/design.md` has a step 2d that suggests by project kind, WAITS for the owner, asks for the target, spawns `deploy-agent` via the Task tool, and flips the header only on the owner's approval; it names `dad source-stats -StaleDays 180`. The "commands name the Task tool" and "agent referenced by a command exists" cases pass.
  - [ ] AC4: the DESIGN and TEDD templates carry `Release review: REQUIRED` and `## Release decisions`; a scaffolded sandbox project's design has both.
  - [ ] AC5: `doc-stats -Findings` WARNs on `Release review: DONE` with zero citations in `## Release decisions`, WARNs on `REQUIRED`, prints nothing for `NOT-REQUIRED (<why>)`, for `DONE` with a cited decision, and for a design with no `Release review:` line.
  - [ ] AC6: `global/commands/build.md` and `/build`'s gates are unchanged - a sandbox design with `Release review: REQUIRED` and security satisfied is not refused for the release header (pinned by a case that reads the gate text or runs the gate check).
  - [ ] AC7: README, GUIDE and CHEATSHEET name `deploy-agent`, step 2d and the `Release review:` header, and say the header warns and never blocks.
- **Dev notes:** copy the structure of `security-agent.md`, not its text; keep the recency rule and the dated-source rule. Every new Test-Case must be shown FAILING against a seeded defect (then restored) before the unit closes (CLAUDE.md, retro of 2026-11-28). The 18 -> 19 count is pinned in several S58 cases (`agentModels has ... keys`, repository agent files, installed copies): change them in the same task as the roster, and do not close that task before the R6 / R58 change is applied - a suite that says 19 against a contract that says 18 is the drift the librarian reports. Model ids never go into `global/agents/` (R58). ASCII only.

### Story S75: `/site` - a project generates its own what / why / how page from its documents, and `dad site-check` holds the page's invariants   (R62)   <!-- Status: DONE closed:close-unit -->
- **Goal:** any project the kit builds can have the one-page what / why / how site this kit has, written from that project's own documents, with the mechanical rules checked by a script and the look left to the owner.
- **Context:** R62 (applied 2026-12-06 from the change `site-page`). The kit's own page is `site/index.html`, hand-written and outside the suite; the prompt that produced it is `site/PROMPT.md` (tracked since d70705b), and `site/README.md` records how the page was verified. R62 left four decisions open; the owner took them on 2026-12-07 (recorded in R62 by the MODIFIED R62 of the change `roster-and-epic-checks`, applied 2026-12-07): (a) the command is the slash command `/site` (a global command - a model writes the page, so it is not a script); (b) the prompt is a TEMPLATE FILE copied to the project, which the command reads; (c) the page is regenerated on request and OFFERED at release, never automatically; (d) the invariants are checked by a new verb, `dad site-check`, that any project can run, and the kit's suite calls it on the kit's own page.
- **Behavior:**
  - **The prompt as a template.** `site/PROMPT.md` moves to `templates/_common/site/PROMPT.md` (the kit keeps no second copy; the kit's own `site/PROMPT.md` is then the copy a project gets). `new-project.ps1` copies it to a new project's `site/PROMPT.md`; `upgrade-project.ps1` adds it to a project that has none and never overwrites one the owner has edited (it is project-owned once copied).
  - **`/site`.** A new `global/commands/site.md`: read `site/PROMPT.md` (if it is missing, say so and name `dad upgrade` - do not improvise a prompt); read the documents it names (README, guide, CHANGELOG, CLAUDE.md, and DESIGN / STORIES / TASKS where they exist) and `docs/STYLE.md`, whose palette and `## Motion` section the page follows; write `site/index.html` and `site/README.md` in the PROJECT. The page states only what those documents state, and carries, in its opening HTML comment, the version it was written against (`Written against: <version>`) and the documents it read. Then run `dad site-check` and `dad motion-check site/index.html -ProjectDir .`, report both results and what no tool checked (whether it looks right), and STOP: the output is a DRAFT, the command does not commit it, and the owner reviews it first. An argument narrows the run (`/site check` runs only the two checks).
  - **`dad site-check [path]`.** A new `site-check.ps1` + `site-check.cmd` (PowerShell 5.1, no browser, no network; default path `site/index.html`). It reads the file and reports one line per rule, PASS or FAIL, exit 0 only when all pass, exit 2 when the file is missing: ASCII only; LF line endings; one file - no `<link rel="stylesheet">`, no `<script src>`, no `<img>`, `<iframe>`, `<video>`, `<audio>` or `<object>`; no resource that leaves the page - no `http://` or `https://` (or protocol-relative `//`) inside `src=`, `srcset=`, `url(...)`, `@import`, `fetch(`, `XMLHttpRequest`, `WebSocket`, `EventSource` or `sendBeacon` (a plain `<a href>` is allowed); a `prefers-reduced-motion` media query is present and every `animation` / `transition` declaration sits inside the `no-preference` block; the `motion-off` class and a MOTION control exist; a print stylesheet (`@media print`) exists; a `Written against:` line exists. It never scores the look or the motion: its last line says that `dad motion-check` checks motion and a person judges the look.
  - **Offered at release.** `doc-stats -Findings` prints one `[site]` line when `site/index.html` exists, has a `Written against:` version, and that version differs from the project's version file: "the site page was written against <v>, the project is at <w> - run /site". No page, or no version file, prints nothing. Nothing regenerates the page automatically, and `close-unit` is unchanged.
  - **The kit's own page.** `site/index.html` gains the `Written against:` line (0.64.3 today) and passes `dad site-check`; `site/README.md` drops "OUTSIDE the design contract" for a pointer to R62 and this story, and names `dad site-check`.
  - Not in scope: a width check at 360 / 390 / 768 / 1280 px and the scripts-off and print renders (they need a browser; `/site` runs them as the prompt's section 7 says and reports them, `site-check` does not); choosing the look; committing the page; a second prompt per project kind.
- **Data / interfaces:** `templates/_common/site/PROMPT.md` (moved from `site/PROMPT.md`), `global/commands/site.md` (new), `site-check.ps1` + `site-check.cmd` (new), the `dad` dispatcher's verb list, `new-project.ps1`, `upgrade-project.ps1`, `doc-stats.ps1` (the `[site]` line), `install.ps1` (the command echo) and `uninstall.ps1` (the command and script lists), `site/index.html`, `site/README.md`, `README.md` / `docs/GUIDE.md` / `CHEATSHEET.md`, `CHANGELOG.md` (this story's paragraph), `test-kit.ps1`. After editing global files: re-run `install.cmd`.
- **Dependencies:** none in code (`dad motion-check` is shipped, S60). Independent of S73 and S74.
- **Acceptance (testable):** fixtures = small HTML files written into a sandbox, one clean and one per broken rule.
  - [ ] AC1: `dad site-check` on the clean fixture exits 0 with every rule PASS; on a missing file it exits 2 and says so.
  - [ ] AC2: each broken fixture fails exactly its rule and exits non-zero - a non-ASCII byte; a CRLF line; a `<script src>`; an `https://` font in `url(...)`; a `fetch(` call; an `animation` outside the reduced-motion block; no `@media print`; no `Written against:` line. A plain `<a href="https://...">` does not fail.
  - [ ] AC3: `dad site-check site/index.html` on the kit's own page exits 0 (the suite case; it is in the full suite, and the page's `Written against:` line matches a released version).
  - [ ] AC4: a scaffolded sandbox project has `site/PROMPT.md` equal to the template; `upgrade-project` adds it to a project without one and leaves an edited one byte-for-byte unchanged.
  - [ ] AC5: `doc-stats -Findings` prints the `[site]` line when the page's `Written against:` version differs from the version file, and nothing when they match, when there is no page, or when there is no version file.
  - [ ] AC6: `global/commands/site.md` has description frontmatter, reads `site/PROMPT.md`, stops with a message when it is missing, runs `dad site-check` and `dad motion-check`, and states that the page is a draft it does not commit. The command inventory cases pass (uninstall lists, install's command echo, no clash with a built-in name, the `.cmd` wrapper for `site-check.ps1`).
  - [ ] AC7: README, GUIDE and CHEATSHEET name `/site` and `dad site-check`, and say the look is the owner's and no check scores it.
- **Dev notes:** `site/PROMPT.md` is tracked (d70705b): move it to the template path with `git mv` in one task, leaving no second copy. The fixture for "animation outside the block" needs a real parse of the media-query braces, not a line match: count braces from the `@media (prefers-reduced-motion: no-preference)` opener. Check `src=` and `url(` values, not the whole file, for `http` - the kit's page legitimately links out with `<a href>`. Every new Test-Case must be shown FAILING against a seeded defect (then restored) before the unit closes (CLAUDE.md, retro of 2026-11-28); AC2's broken fixtures are that proof for the script, and the kit-page case (AC3) is seeded by breaking a copy of the page, never the page. ASCII only; `.cmd` wrapper required; the script lists in `uninstall.ps1` are an inventory case.

### Story S76: `dad ux-run` and `/ftux` - a visible surface's human gate runs from a scripted FTUX scenario, and the run leaves evidence in `grades/ux/`   (R60, C11)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the person who signs off a `[feel]` or `[ui]` unit runs a replayable scenario, picks the steps they want, watches the surface in a visible browser, and leaves a folder a later reader can open - instead of following a prose protocol by hand with nothing recorded.
- **Context:** R60 and C11 (applied 2026-12-07 from the change `ux-gate-harness`; the full text is in `docs/DESIGN.md`, C11 at the heading `### C11: R60 dad ux-run`). Today the gates of a visible surface (`[feel]` R55, `[ui]`, the playtest of `/build` step 3b) run from prose that `playtest-agent` and `ux-agent` return; the T67.3 verification run had to be reassembled from pasted outputs, and its contact sheets were swept out of `_tmp\` at the next story close. The browser path already exists: `motion-check.ps1` (C8) holds the DevTools-protocol client, the browser start (Edge, then Chrome) and the frame scorer; `feel-lib.ps1` holds `Get-FeelHostLine` (C9). C11 pins the command line, the scenario grammar, the twelve verbs, the evidence folder and the exit codes - build to it, do not restate or vary it.
- **Behavior:**
  - **The runner.** `ux-run.ps1` + `ux-run.cmd` behind `dad ux-run <scenario> [-Unit] [-Steps] [-List] [-Headless] [-Out] [-ProjectDir] [-Browser]` (C11 "Command line"). It dot-sources the browser and capture functions of `motion-check.ps1` rather than copying them - one CDP client, one browser-start routine, one frame scorer in the kit; whatever must move into a shared file for that moves, and `dad motion-check` behaves as before. PowerShell 5.1, Windows-first; no Playwright, Node or Python path, no second server.
  - **The scenario file.** `docs/ux/<name>.ftux.md`: ASCII Markdown, optional `Unit:` and `Url:` first lines, steps `<n>. <verb> <arguments>` numbered from 1 without gaps, every other line prose shown before the step that follows it. A gap, a repeated number or an unknown verb is a parse error: exit 2, nothing started, no folder written. The verbs are exactly C11's twelve: `open`, `click`, `type`, `press`, `wait`, `resize`, `reduced-motion`, `expect`, `expect-not`, `shot`, `motion`, `ask`, with the arguments and results of C11's table.
  - **Selection and the browser.** `-List` prints the numbered steps and exits 0 without a browser. At a console without `-Steps` the runner prints the steps and asks for a list (`3,5-7`; `a` or Enter = all; `q` = quit) and the browser is headed, so the person watches the surface while the steps run; `-Headless` forces headless. With input that is not a console it runs every step headless and records each `ask` as `UNANSWERED`, which is never a pass. Selected steps run in ONE browser session in file order.
  - **The evidence folder.** Every run writes `grades\ux\<unit>\<yyyymmdd-hhmmss>\` (`-Out` overrides the parent; the unit is `-Unit`, else the scenario's `Unit:`, else `adhoc`): `run.jsonl`, one PNG per `shot`, a folder per `motion` step written by the C8 code (frames, `contact-sheet.png`, `summary.json`), `answers.md` with each question and the person's answer verbatim, and `summary.md` (scenario path and git blob id, unit, browser and version, steps selected, the step table, the `Ux-host:` line from `Get-FeelHostLine`, the complete sign-off line). Text is ASCII, LF, no BOM. The folder is tracked in git, is not under `_tmp\`, and `dad tidy` deletes nothing in it.
  - **What it judges, and what it never does.** Only the mechanical: a missing expected element is a FAIL, the run goes on and records every step, exit 1. `motion` reports MOVING / STATIC / UNVERIFIED as a step result and does not change the exit code. Exit codes are C11's `0`-`4`. No answer, flag or exit code of `ux-run` closes or waives a `[feel]` gate, `0` included: the run ends by PRINTING the complete `dad close-unit -Id <unit> -Title "<short title>" -FeelReviewed -FeelNote "<what I saw> (evidence: grades/ux/<unit>/<stamp>)"` line for the person to type at a console (R55, C9). No kit script answers an `ask`.
  - **`/ftux <unit id>`.** A new `global/commands/ftux.md`: draft or update the unit's scenario from STYLE.md `## Motion`, the task's Acceptance and the surface's routes; run `dad ux-run -List` to show it; hand the run to the person. It never answers an `ask` and never runs the sign-off.
  - **The agents and `/build`.** `playtest-agent` and `ux-agent` write their protocol for a `[feel]` or `[ui]` unit AS a scenario file (a new one, or new steps in the surface's existing one), not prose only; `/build` step 2b / 3b relays the `dad ux-run <scenario>` line with the protocol.
  - **Secrets.** A scenario holds no credential: a `type` step's text is literal and `scan-secrets.ps1` scans the file like any other; a login is the surface's own concern.
  - **`doc-stats`.** `-Findings` prints `[ux-evidence]` (WARN) for a closed `[feel]` task whose sign-off commit names no `grades/ux/` folder while the project has a scenario for that surface. `dad` with no arguments lists `ux-run`.
  - Not in scope: scoring the feel or the look; any change to how a `[feel]` gate closes (`close-unit -FeelReviewed` at a console, unchanged); browsers other than Edge and Chrome; a non-Windows path; logging in to a surface.
- **Data / interfaces:** `ux-run.ps1` + `ux-run.cmd` (new), `motion-check.ps1` (its browser and capture functions made dot-sourceable; behaviour unchanged), `feel-lib.ps1` (`Get-FeelHostLine`, read only), `global/commands/ftux.md` (new), `global/agents/playtest-agent.md`, `global/agents/ux-agent.md`, `global/commands/build.md` (steps 2b and 3b), `doc-stats.ps1` (`[ux-evidence]`), the `dad` dispatcher's usage line, `install.ps1` (the command echo) and `uninstall.ps1` (`$commands`), `tidy.ps1` only if it would touch `grades\ux\`, `README.md` / `docs/GUIDE.md` / `CHEATSHEET.md`, `CHANGELOG.md` (this story's paragraph under 0.65.0), `test-kit.ps1`. After editing global files: re-run `install.cmd`.
- **Dependencies:** shipped work only - `dad motion-check` (S60, C8), the feel gate and the host probe (S62-S64, C9). Independent of S73, S74 and S75 in code; it edits `test-kit.ps1` like they do, so its tasks never run beside theirs. `/ftux` adds a 19th or 20th slash command: the docs' command count moves with S75's `/site`, whichever lands first.
- **Acceptance (testable):** fixtures = scenario files and a small static HTML page written into a sandbox at run time; browser cases follow the existing `motion-check` cases (run where Edge or Chrome is found, `Skip-Case` otherwise).
  - [ ] AC1: `dad ux-run <scenario> -List` prints the numbered steps with their verbs and exits 0 without starting a browser; a scenario with a gap, a repeated number or an unknown verb exits 2 and writes no folder.
  - [ ] AC2: a run of C11's worked-example shape against the sandbox page, input not a console, exits 0, records the `ask` steps as `UNANSWERED`, and writes `grades\ux\<unit>\<stamp>\` with `run.jsonl` (one line per run step, the fields C11 names), the `shot` PNG, the `motion` folder with `contact-sheet.png` and `summary.json`, `answers.md` and `summary.md` - all text ASCII, LF, no BOM.
  - [ ] AC3: an `expect` on a selector the page does not have makes that step FAIL, the later steps still run and are recorded, and the exit code is 1; a `motion` step on a still page records STATIC and leaves the exit code 0.
  - [ ] AC4: `-Steps 2-3` runs only those steps, in file order, and `summary.md` names the selection; the unit is `-Unit`, else `Unit:`, else `adhoc`; `-Out` moves the folder.
  - [ ] AC5: the run prints the complete `dad close-unit ... -FeelReviewed -FeelNote "... (evidence: grades/ux/<unit>/<stamp>)"` line and does NOT run it; after a run with exit 0 the `[feel]` task is still open and `close-unit` without a console sign-off is refused as before.
  - [ ] AC6: `dad motion-check` gives the same result on the existing fixtures as before this story (the existing `motion-check` cases pass unchanged), and `ux-run.ps1` holds no second copy of the CDP client, the browser start or the frame scorer (pinned by a case that reads the script).
  - [ ] AC7: `summary.md` holds the `Ux-host: window=<w>; parent=<p>` line from `Get-FeelHostLine`, the scenario's git blob id and the browser version.
  - [ ] AC8: `doc-stats -Findings` prints `[ux-evidence]` for a closed `[feel]` task whose sign-off commit names no `grades/ux/` folder when a scenario exists for the surface, and nothing when the commit names one, when no scenario exists, or when the task is not `[feel]`.
  - [ ] AC9: `global/commands/ftux.md` has description frontmatter and states that it never answers an `ask` and never signs off; `playtest-agent.md` and `ux-agent.md` say the protocol is written as a scenario file; `build.md` steps 2b and 3b relay the `dad ux-run` line. The inventory cases pass (uninstall lists, install's command echo, no clash with a built-in name, the `.cmd` wrapper, `dad` usage lists `ux-run`).
  - [ ] AC10: `dad tidy` and a story close leave `grades\ux\` untouched; `scan-secrets.ps1` flags a credential typed into a scenario's `type` step.
  - [ ] AC11: README, GUIDE and CHEATSHEET name `dad ux-run`, `/ftux` and the scenario file, and say that no result of `ux-run` is a feel sign-off.
- **Dev notes:** the interactive half (the step prompt, a headed browser, an answered `ask`) cannot run in the suite - input there is not a console; test the selection parser and the answer recorder as functions, and leave the headed run to the owner's check, stated plainly in the report. Extract shared browser code by MOVING it, then run the `motion-check` cases before anything else. Every new Test-Case must be shown FAILING against a seeded defect (then restored) before the unit closes (CLAUDE.md, retro of 2026-11-28). The evidence folder is committed: keep PNGs small (the C8 sizes) and never write it under `_tmp\`. An agent never answers an `ask`, never writes `grades/feel-exempt.txt` and never removes a `[feel]` tag. ASCII only; `.cmd` wrapper required.

### Story S77: Release 0.66.0 opens and Phase 0 of the reach work closes - the sources are pinned, a reach story must cite, the measuring machine is named   (R65)   <!-- Status: DONE closed:close-unit -->
- **Goal:** 0.66.0 starts from a recorded end of Phase 0 and a gate that keeps the later reach stories (R66-R69) honest, instead of from a ledger a reader has to trust and stories that may state vendor claims as facts.
- **Context:** R65 (added 2026-12-12, change `runtime-and-harness-reach`) frames 0.66.0 as one measured session, then a contract (C12), then the wiring (reworked 2026-12-13 and 2026-12-14); this story closes Phase 0 (R65 (a)). The nine questions Q1-Q9 are in `docs/SOURCES.md` under `## Open questions`, "Topic of 2026-12-12"; sources S014 to S067 (50) are captured under `docs/sources/` with ledger rows, the owner tiered every one on 2026-12-13 with `dad source-tier`, and `dad source-stats` exits 0. What no source settled is listed under each question there. PRECONDITION: 0.65.0 has been released (its `CHANGELOG.md` heading carries a date, not `in progress`) before S77 starts; S77 never opens 0.66.0 on top of an entry that still reads `in progress`.
- **Behavior:**
  - **The release opens** (CLAUDE.md, "The CHANGELOG is written as the release is built"): `VERSION` becomes `0.66.0`, the README banner follows, and `## 0.66.0 - in progress` opens at the top of `CHANGELOG.md` with this story's paragraph.
  - **Phase 0 is pinned** (R65 (a)): a suite case reads the ledger of `docs/SOURCES.md` and holds that every row S014-S067 carries a tier and a `human <date>` stamp, and that `source-stats` exits 0 on the kit.
  - **A reach story must cite** (R65 (f)): `doc-stats -Findings` prints one WARN line tagged `[reach]` per story in `docs/STORIES.md` that names R66, R67, R68 or R69 and states no source id (`[Snnn]`) and no contract id in its text. Nothing for a story that cites; nothing for a project whose design has no R65.
  - **The measuring machine is named once** (R65 (h)): a short `## Measured on` section in `docs/SOURCES.md` - one NVIDIA RTX 5080 16 GB, 62 GB system memory, Windows 11; every measured figure names that machine. Later stories cite this section.
  - **The `source-tier` hint is typeable:** the line `dad source-tier -List` prints, today `dad source-tier <id[,id,S10-S20]> primary|secondary` (the owner typed the bracket notation literally on 2026-12-13 and got "no ledger row for '[S014-S029]'"), becomes a real example as the script's header has: `dad source-tier S012,S015,S020-S031 secondary`.
  - **The documents:** README, GUIDE and CHEATSHEET say in one short paragraph what 0.66.0 is for, in R65's own words: measured first and wired second, Basalt only by name, no default moves, a phase may end in a recorded "no" (R65 (g)). No promise that OpenCode works, or more about Basalt than the record of 2026-12-14 measured.
- **Data / interfaces:** `VERSION`, `README.md`, `CHANGELOG.md`, `docs/SOURCES.md` (`## Measured on`), `doc-stats.ps1` (`[reach]`), `source-tier.ps1` (the hint line), `docs/GUIDE.md`, `CHEATSHEET.md`, `test-kit.ps1`.
- **Dependencies:** 0.65.0 released (the precondition above). Phase 0's research and tiering are done; this story records them, it does not redo them.
- **Acceptance (testable):** fixtures = small STORIES / DESIGN / ledger files written into a sandbox at run time.
  - [ ] AC1: `VERSION` reads `0.66.0`, the README banner matches it, and the top `CHANGELOG.md` heading is `## 0.66.0 - in progress` with the dated `## 0.65.0` entry below it (the existing VERSION / banner cases pass).
  - [ ] AC2 (R65 (a)): a case on the kit holds that every ledger row S014-S067 in `docs/SOURCES.md` has a tier and a `human <date>` stamp and that `source-stats` exits 0; on a fixture ledger with one row untiered or without the stamp the case's check fails.
  - [ ] AC3 (R65 (f)): `doc-stats -Findings` prints exactly one `[reach]` WARN for a fixture story naming R67 with no `[Snnn]` and no contract id; nothing for a story naming R67 that cites `[S020]` or a contract id; nothing for a story naming no R66-R69; nothing when the fixture design has no R65.
  - [ ] AC4 (R65 (h)): `docs/SOURCES.md` has a `## Measured on` section naming the RTX 5080 16 GB, 62 GB system memory and Windows 11.
  - [ ] AC5: `dad source-tier -List` on a fixture ledger prints the hint `dad source-tier S012,S015,S020-S031 secondary` and no square brackets; running the printed example's id list form against a fixture tiers those rows.
  - [ ] AC6 (R65, R65 (g)): README, GUIDE and CHEATSHEET each hold the 0.66.0 paragraph - measured first and wired second, Basalt only by name, no default moves, a phase may end in "no" - and none of them states that OpenCode works, or more about Basalt than the record of 2026-12-14 measured.
- **Dev notes:** first story of 0.66.0: check the precondition before the first task and stop with a question if `## 0.65.0` still reads `in progress`. A contract id in the `[reach]` check means the design's contract form (`C<n>`); read DESIGN's `## Contracts` for the exact shape before writing the regex. Every new Test-Case must be shown FAILING against a seeded defect (then restored) before the unit closes (CLAUDE.md, retro of 2026-11-28). ASCII only, LF.
- **Out of scope:** everything in R66-R69 (their own stories); any change to a default (R65); writing a contract (each measurement's contract goes through its own `/change`, R65 (f)); re-running the research of Phase 0.

### Story S78: Hybrid on Basalt - the servers manifest, the readiness check, `install.ps1 -Hybrid -Server Basalt`, and `local_generate` answered by Basalt   (R67, R65)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the owner can name Basalt for Hybrid at install and have `local_generate` answered by it, through the manifest, readiness check and generated config that C12 pins - the first wiring story of 0.66.0, Hybrid first.
- **Context:** the measurement of R65 (b) was done by hand on 2026-12-14 (`docs/measurements/basalt-20261214.md`, verdict WORKS) and pinned as C12 (R65 (c)); every literal below is C12's. Basalt is never chosen automatically (R65 (d), C12); the agent loop stays Cloud in Hybrid; Ollama keeps embeddings and vision (R67 (d), C12). Measured only on v0.7.3 and the RTX 5080 16 GB (C12 Evidence, R65 (h)). C12 lists `local_generate` against Basalt as UNMEASURED and makes it an acceptance item of this story.
- **Behavior:**
  - **The manifest (R67 (b)).** `models.json` gains C12's `_serversComment` and `servers` section (Ollama + Basalt) as in C12's worked example. An install with no server named and none recorded behaves byte-identically to today.
  - **The readiness check (C12, install-time).** ONE shared function, reused by S79: the five checks in C12's order, the first failure is the reason; `--version` must print `v<major>.<minor>.<patch>` >= `minVersion` 0.7.3, a failure naming cuBLAS 13 on `PATH`; newer than `measuredVersion` passes with C12's `INFO:` line.
  - **The install (R67 (c), (e), (g)).** `install.ps1 -Hybrid -Server Basalt -BasaltDir <folder> [-BasaltPack <file>]` writes the generated config at `%USERPROFILE%\.claude\drdad\basalt_config.json` (C12's bytes, UTF-8 no BOM) FIRST, then the env values `LOCALTOOLS_DRAFT_URL` = `<baseUrl>/v1/chat/completions`, `LOCALTOOLS_DRAFT_MODEL`, `DRDAD_LOCAL_SERVER`, `DRDAD_BASALT_DIR` (`DRDAD_BASALT_PACK` only with `-BasaltPack`), and prints C12's `mode: Hybrid (Basalt) ...` line. A named Basalt that fails the check is REFUSED with C12's line: non-zero exit, nothing written, no fallback. `-Server` with `-Cloud` is a usage error; a re-install keeps the recorded server; `-Server Ollama` switches back; a second identical run changes no byte (C12).
  - **`local-tools` (R67 (g), C12).** `LOCALTOOLS_DRAFT_URL` set -> `local_generate` POSTs the OpenAI-style request with `reasoning_effort: "none"` to it; absent -> today's `OLLAMA_HOST` + `/api/chat` unchanged. R34 (c)'s fence unchanged: registered only in Hybrid, output prefixed `[LOCAL DRAFT from <model> - verify before use]`.
  - **`dad doctor` (C12 I1, I2, I4).** The mode line `Hybrid (Basalt)` / `Hybrid (Ollama)`; with Basalt recorded, the run-time `/health` check (5 s, `loaded`, `model`, `max_context`), and C12's `WARNING: Basalt not answering ...` line with the start command when it does not answer - a warning, not a failure.
  - **Teardown (R67 (f)).** `uninstall.ps1` removes every env value this story writes and the generated config (or only the fallback `<dir>\drdad_basalt_config.json`); never the Basalt folder, `.venv` or a pack.
  - **The documents.** CHANGELOG `## 0.66.0 - in progress` gets this story's paragraph with the measured numbers; README, GUIDE and CHEATSHEET say the owner starts Basalt (C12 start command), it holds about 12 GiB of the card while loaded and idle (record: `cuda0=12.0GiB`), and the draft is still a draft; C12's UNMEASURED items are stated as such.
- **Data / interfaces:** `models.json`, `install.ps1`, `uninstall.ps1`, `dad-doctor.ps1`, `local-tools\` (`local_generate`), `README.md`, `docs/GUIDE.md`, `CHEATSHEET.md`, `CHANGELOG.md`, `docs/measurements/` (new dated record), `test-kit.ps1`.
- **Dependencies:** S77 (0.66.0 open); C12.
- **Acceptance (testable):** fixtures = a sandbox profile and a sandbox Basalt folder with a stub `basalt.exe`, stub `.venv\Scripts\python.exe` and stub pack; a local stub HTTP endpoint. No suite case runs a real Basalt, a GPU or a model.
  - [ ] AC1 (R67 (b) / C12): `models.json` is valid JSON, no BOM, holds C12's `servers` section; the existing manifest cases pass; a sandbox `-Hybrid` install with no server writes no `DRDAD_*` value and a `settings.json` byte-identical to the pre-change install.
  - [ ] AC2 (C12): the readiness function, with each of the five checks broken in turn on the stub folder, returns that check as the reason; a stub printing `v0.7.2` fails, `v0.7.3` passes, `v0.7.4` passes with C12's `INFO:` line exactly.
  - [ ] AC3 (R67 (e) / C12): a sandbox `-Hybrid -Server Basalt -BasaltDir <stub>` writes the generated config byte-equal to C12's worked-example bytes (pack path under the stub folder), the env values above (no `DRDAD_BASALT_PACK` without `-BasaltPack`), prints C12's Hybrid (Basalt) line, exits 0.
  - [ ] AC4 (R67 (e) / C12): with a failing stub, the refusal line, a non-zero exit, and `settings.json` and the generated config hash-equal to before; `-Server Basalt -Cloud` is a non-zero usage error that changes nothing.
  - [ ] AC5 (C12): a second identical run changes no byte (hash compare); a re-install with plain `-Hybrid` keeps Basalt; `-Server Ollama` gives `Hybrid (Ollama)`; an env write forced to fail leaves the config written and a re-run repairs the install.
  - [ ] AC6 (R67 (g) / C12): against the stub HTTP endpoint, with `LOCALTOOLS_DRAFT_URL` set the request body carries the model and `reasoning_effort: "none"` and the reply is prefixed `[LOCAL DRAFT from <model> - verify before use]`; unset, the request goes to `/api/chat` as today; outside Hybrid the tool is not listed. `dotnet build` passes.
  - [ ] AC7 (C12 I1, I4): sandbox `dad doctor` prints `Hybrid (Basalt)` / `Hybrid (Ollama)`; stub `/health` silent -> C12's WARNING with the start command and the check not failed; stub answering `loaded` true with the served name -> no warning.
  - [ ] AC8 (R67 (f) / C12): sandbox `uninstall.ps1` removes every env value and the generated config; the stub Basalt folder, `.venv` and pack are hash-equal after.
  - [ ] AC9: the CHANGELOG paragraph and the README / GUIDE / CHEATSHEET lines above exist; the inventory and ASCII cases pass.
  - [ ] AC10 [human] (C12 UNMEASURED): on the owner's machine with Basalt running, `local_generate` returns a draft; its tokens per second is recorded.
  - [ ] AC11 [human] (C12 UNMEASURED): recorded on the owner's machine - whether the config-file `fit-max-tokens` alone gives the `output cap` log line; whether Basalt accepts the generated config outside its folder with an absolute pack path (if not, C12's fallback `<dir>\drdad_basalt_config.json` is used and the install line says so); the exact `/health` JSON. Results go to a dated record under `docs/measurements/`; C12's UNMEASURED list is updated through `/design` or `/change`, not by the dev.
- **Dev notes:** cite C12 for every literal; nothing about Basalt from memory. Names C12 does not pin (the refusal exit code, where Hybrid writes its env today, `LOCALTOOLS_HYBRID` beside the new values) are confirmed in the first task by reading `install.ps1`, not guessed. Stub `/health` uses the record's reading until AC11 pins it. Every new Test-Case is shown FAILING against a seeded defect, then restored (CLAUDE.md, retro of 2026-11-28). Filtered run: `.\test-kit.ps1 -Only "S78\b|T78\."` (drop `-SkipBuild`: the C# server changes); re-run `install.cmd` after the build. ASCII only, LF.
- **Out of scope:** `-LocalBasalt` / `-Local -Server Basalt`, `use-model` on Basalt, the Local doctor invariants (S79); listing Qwen4 on Ollama (a later story); OpenCode (R65 (e)); the kit installing or starting Basalt (R67 (e), (h)).

### Story S79: Local on Basalt - `install.ps1 -LocalBasalt` (= `-Local -Server Basalt`), `use-model` on the recorded server, the Local doctor invariants, teardown   (R67, R66, R65)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the owner can name Basalt for the Local agent loop at install and have Claude Code, `use-model` and `dad doctor` work against it as C12 pins - the second wiring story of 0.66.0, built on S78's manifest, readiness check and generated config.
- **Context:** the record `docs/measurements/basalt-20261214.md` (verdict WORKS) is pinned as C12; every literal below is C12's. Basalt is never chosen automatically (R65 (d)); `-LocalBasalt` is NOT a fourth mode - C6 still reads the mode back as Local. Ollama keeps embeddings and vision (R67 (d); `/v1/embeddings` on Basalt: HTTP 501). Measured only on Basalt v0.7.3, the RTX 5080 16 GB, 62 GB, Windows 11 (R65 (h)). The record shows Claude Code assumes 1M for `qwen4` against the server's 65536; a long session near 65536 is UNMEASURED (C12).
- **Behavior:**
  - **The install (R67 (c), C12).** `install.ps1 -Local -Server Basalt -BasaltDir <folder> [-BasaltPack <file>]` and `install.ps1 -LocalBasalt ...` are exactly equal. Through S78's readiness function and generated config (config FIRST, env values last), it writes `ANTHROPIC_BASE_URL` = Basalt's `baseUrl`; the conversation model (where Local writes it today) AND `ANTHROPIC_SMALL_FAST_MODEL` = the served name of the server's `defaultModel` (`qwen4`; today Local points the small-fast model at an Ollama model Basalt does not serve); the same dummy auth token Local writes today; `DRDAD_LOCAL_SERVER`, `DRDAD_BASALT_DIR` (`DRDAD_BASALT_PACK` only with `-BasaltPack`). No agent pins (C10 unchanged). Prints C12's `mode: Local (Basalt) - ...` line with the start command and the context sentence.
  - **Selection rules (C12 "No server named").** `-BasaltDir` is required the first time Basalt is named. No server named: the recorded server, else Ollama; a machine where Basalt was never named gets Ollama, prints `mode: Local (Ollama) - model devstral-cc [dev].` and writes no `DRDAD_*` value. `-Local` after an earlier `-LocalBasalt` stays on Basalt and the line says so; `-Server Ollama` switches back to today's Ollama values. A Cloud install leaves the recorded server alone. Usage errors (non-zero exit, nothing changed): `-LocalBasalt` with `-Cloud`, with `-Hybrid`, or with `-Server Ollama`.
  - **Refusal (R67 (e), C12).** A named or recorded Basalt failing the install-time check: C12's one `install refused: ...` line, non-zero exit, nothing written, no fallback.
  - **`use-model` (R67 (c), C12 "The same aliases on every server").** A model keeps ONE alias on every server (`quality`, `rebel` are the same keys on Ollama and Basalt). No argument: prints the recorded server, one line per alias it serves - `<alias> -> <served name>  <what it is>`, the default marked - then `not served here (<other server> only): <aliases>`. `use-model <alias>` switches among the models the RECORDED server serves, writing served names only (on Basalt where Local writes the model today; Basalt swaps on the next request [S035] - no second server, no re-install) and names the server; an alias that server does not serve is an error naming the aliases it does serve; takes no `-Server`. A Basalt entry whose pack file is absent is left out of the generated config and listed as `not downloaded`. With Basalt recorded it runs the run-time `/health` check and prints C12's start command when Basalt is not answering.
  - **The second Basalt model `rebel` (C12, R65 (f)).** NOT listed in Basalt's `models` until a pack is MEASURED on the owner's machine. Sources: the published abliterated Qwen4 packs are NVFP4 of about 32 GiB or more whose experts partly stay in system RAM on a 16 GB card; none is reported on v0.7.3 with Windows and an RTX 5080 [S068-S072]; pack A's STQ method is not a published converter [S073]. Which pack is the owner's choice; the owner downloads it (the kit never does). Only after the dated record (AC13) does a task add the `rebel` entry, its role text as the Ollama `rebel` entry's today: a third-party upload with refusal behaviour reduced, opt-in, never a default, no agent mapped to it.
  - **`dad doctor` (C12 I1-I5).** Mode line `Local (Basalt)` / `Local (Ollama)`; I2 (Local part): `ANTHROPIC_BASE_URL` equals `baseUrl` and both model values are served names of that server; I3: the generated config exists and regenerating it gives the same bytes; I4 as S78 (C12's WARNING with the start command, not a failure); I5: Ollama's embedding and vision models checked as before.
  - **Teardown (R67 (f), C12).** `uninstall.ps1` removes every value this story writes and the generated config; never the Basalt folder, `.venv`, a pack or CUDA.
  - **The documents.** README, GUIDE, CHEATSHEET: `-LocalBasalt` is "Local on Basalt" and plain `-Local` is Ollama; the owner starts Basalt (C12 start command); C12's context statement (65536; Claude Code assumes 1M and will not compact before it); the thinking level through Claude Code is the server's default and the kit sets none (R66 (c), UNMEASURED); R34 (b)'s statement that Local is the weakest backend still stands (R66 (f)); the measured warm speed - Basalt 328-367 t/s against Ollama 68-74 t/s on the fixed prompt, RTX 5080 16 GB, Basalt pack `Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt` against Ollama `qwen4:35b-a3b-q4_K_M` (record) - and that quality between them was NOT measured; nothing claims quality. A short "standard and unlocked model" passage: the two aliases `quality` and `rebel`, how to switch (`use-model`), that `rebel` is a third-party abliterated upload with reduced refusals and no quality claim, opt-in, and its purpose in the owner's words - "offline work on the owner's own lab hardware - old PCs and drives whose passwords are lost" - and nothing more about what it is for. CHANGELOG `## 0.66.0 - in progress` gets this story's paragraph.
- **Data / interfaces:** `install.ps1` (and `install-mode.ps1` if the switch is parsed there), `use-model.ps1`, `dad-doctor.ps1`, `uninstall.ps1`, `README.md`, `docs/GUIDE.md`, `CHEATSHEET.md`, `CHANGELOG.md`, `docs/measurements/` (new dated record, human ACs), `test-kit.ps1`.
- **Dependencies:** S78 (the `servers` section, the readiness function, the generated config, `-Server`, the run-time check); S77 (0.66.0 open); C12.
- **Acceptance (testable):** fixtures = S78's sandbox profile, sandbox Basalt folder with stub `basalt.exe` / `.venv\Scripts\python.exe` / pack, and stub HTTP `/health`. No suite case runs a real Basalt, a GPU or a model.
  - [ ] AC1 (R67 (c) / C12): sandbox `-LocalBasalt -BasaltDir <stub>` and `-Local -Server Basalt -BasaltDir <stub>` give `settings.json` files equal to each other (settings diff); the env holds the values above with both model values `qwen4`, no agent pin, no `DRDAD_BASALT_PACK`; the generated config is byte-equal to S78's; C12's `mode: Local (Basalt) ...` line printed exactly; exit 0; C6's read-back gives Local.
  - [ ] AC2 (C12): `-LocalBasalt` with `-Cloud`, with `-Hybrid`, and with `-Server Ollama` each exit non-zero with `settings.json` hash-equal to before; `-LocalBasalt` without `-BasaltDir` on a sandbox where Basalt was never named is refused the same way.
  - [ ] AC3 (C12): on a fresh sandbox `-Local` prints `mode: Local (Ollama) - model devstral-cc [dev].` and writes no `DRDAD_*` value (settings byte-identical to the pre-change install); after `-LocalBasalt`, plain `-Local` and a no-flag run stay `Local (Basalt)`; `-Cloud` then `-Local` is back on Basalt; `-Local -Server Ollama` restores today's Ollama base URL and model values.
  - [ ] AC4 (R67 (e) / C12): with a stub `basalt.exe` failing `--version`, C12's refusal line exactly, non-zero exit, `settings.json` and the generated config hash-equal to before.
  - [ ] AC5 (C12): a second identical `-LocalBasalt` run changes no byte (hash compare); an env write forced to fail leaves the config written and a re-run repairs the install.
  - [ ] AC6 (R67 (c) / C12): sandbox `use-model quality` on Basalt names Basalt and writes served names only; `use-model <ollama-only alias>` errors naming `quality`; a `-Server` argument to `use-model` is rejected; stub `/health` silent -> C12's start command printed; on Ollama `use-model` switching behaves as today (its cases pass). `use-model` with no argument prints the exact expected lines (server, one `<alias> -> <served name>  <what it is>` line per alias, default marked, the `not served here (...)` line) on a Basalt-recorded AND an Ollama-recorded sandbox.
  - [ ] AC7 (C12 I1-I5): sandbox `dad doctor` prints `Local (Basalt)` / `Local (Ollama)`; a `ANTHROPIC_SMALL_FAST_MODEL` edited to a name Basalt does not serve fails I2; a generated config edited by one byte fails I3; stub `/health` silent -> C12's WARNING, not failed; the embedding and vision checks still run.
  - [ ] AC8 (R67 (f) / C12): sandbox `uninstall.ps1` after `-LocalBasalt` removes every value this story wrote and the generated config; the stub Basalt folder, `.venv` and pack are hash-equal after.
  - [ ] AC9: the README / GUIDE / CHEATSHEET statements and the CHANGELOG paragraph above exist; the inventory and ASCII cases pass.
  - [ ] AC10 [human] (C12 UNMEASURED, to measure): on the owner's machine, a real `-LocalBasalt` install, then a Claude Code session in which a tool call round-trips and a kit sub-agent (unpinned, as Local installs them) completes one unit on Basalt; recorded with the versions.
  - [ ] AC11 [human] (C12 UNMEASURED, to measure): a session driven toward 65536 tokens - whether Claude Code compacts, what Basalt answers - observed and recorded; any Claude Code context setting is researched through `/research` first, not guessed. AC10/AC11 results go to a dated record under `docs/measurements/`; C12's UNMEASURED list is updated through `/design` or `/change`, not by the dev.
  - [ ] AC12 (C12): a manifest Basalt entry whose stub pack is absent is left out of the generated config and `use-model` lists it as `not downloaded`. The existing case "models lineup 2026-12-13: ... rebel is opt-in and unmapped ..." is EXTENDED (not duplicated): no agent maps to `rebel` on any server, and `rebel` is no server's `default` / `defaultModel`.
  - [ ] AC13 [human] (C12, R65 (f), to measure): the owner downloads an abliterated Qwen4 pack of their choice; a dated record under `docs/measurements/` names the pack, its publisher, its size, its speed on the fixed prompt beside pack A's, a tool round trip through Claude Code, the swap time between `quality` and `rebel`, and whether the other model can stay parked on Windows. Only then may a task add Basalt's `rebel` entry.
- **Dev notes:** cite C12 for every literal; nothing about Basalt from memory. QUESTIONS (C12 does not pin them): the exact default marker and `<what it is>` text of a listing line; what the `not served here` line prints when the list is empty or Basalt was never named. Names C12 does not pin (where Local writes the conversation model today, the dummy token, the refusal exit code - S78's first task settles it) are read from `install.ps1`, not guessed. QUESTIONS for the owner before the task that needs them (C12 does not pin them): on `-Server Ollama`, whether `DRDAD_BASALT_DIR` and the generated config are kept or removed; whether `use-model` still writes the switch when `/health` is silent. Every new Test-Case is shown FAILING against a seeded defect, then restored (CLAUDE.md, retro of 2026-11-28). Filtered run: `.\test-kit.ps1 -SkipBuild -Only "S79\b|T79\."` (no C# change); re-run `install.cmd` after. ASCII only, LF.
- **Out of scope:** anything S78 owns (the manifest, the readiness function, the generated config writer, `-Hybrid -Server Basalt`, `local_generate`, the Hybrid doctor line); listing Qwen4 as an Ollama manifest model (a later story); OpenCode (R65 (e)); the kit installing or starting Basalt (R67 (e), (h)); the kit downloading or converting a pack; a `rebel` entry on Basalt before its record exists; any automatic choice of Basalt (R65 (d)).

### Story S80: Phase 3 is measured - R37's marker test is run against OpenCode in a scratch project on the named machine, recorded with a verdict, and the result goes to the owner as a `/change`   (R68, R65)   <!-- Status: DONE closed:close-unit -->
- **Goal:** one repeatable, written marker test settles whether OpenCode is admitted as a harness (R37 (d), R68 (b)), against a named version of the real binary - before any kit file is wired to it ("nothing is wired on the strength of its documentation", R68).
- **Context:** DEFERRED out of 0.66.0 by R65 (e) (the owner, 2026-12-13): not built in this release. R68 is Phase 3 of R65 (change `runtime-and-harness-reach`); it does not depend on R66 or R67 (R65 (f)). What the sources say: OpenCode is MIT [S062, S064], repository github.com/anomalyco/opencode [S064], latest 2.5.1 of 2026-12-09, 58 stable 2.x releases since 2.0.0 of 2026-09-11, breaking notes in minor and patch releases [S063, S064]; `opencode.json(c)` is read from `~/.config/opencode`, the project root and `.opencode/`, plus a Windows system location `%ProgramData%\opencode` and an HKLM policy key [S044, S049]; a directory without `AGENTS.md` has its `CLAUDE.md` read, and with no global `AGENTS.md` `~/.claude/CLAUDE.md` is read [S045]; commands and agents are Markdown files in the global and `.opencode/` folders [S046, S047]; a stdio MCP server goes under `mcp.servers`, its tools named `<server>_<tool>` [S048]; a primary hands work to a named sub-agent with the `subagent` tool, a background child session, default depth one [S051]; permission rules are last-match-wins [S050] under hard-deny `policies` [S053]; server plugins are TS/JS ES modules found in `.opencode/plugins/` [S058, S059], with tool `execute.before` / `execute.after` hooks and a permission `evaluate` hook that may set `deny` [S056]; refusing by a throw in `execute.before` is shown in an example only, and `session.idle` is an observe-only event [S057]; `opencode run` takes `--standalone` (private server), `--format json` and `--auto` [S060]; `XDG_CONFIG_HOME` replaces `~/.config` when set [S066] (for Windows only a third party on V1 says so [S067]). NOT settled by any source (SOURCES.md Q6-Q9) - what S80 measures: whether a tool hook fires for a SUB-AGENT's tool calls (the question R37 (d) exists to answer); whether any hook can block at the end of a turn (the stop guard has no documented equivalent); the fields of the `execute.before` payload (session id, working directory) and what a throw does to the call; the plugin runtime (Bun or Node) and whether it can start `powershell.exe`; the Windows config path. The machine is SOURCES.md `## Measured on` (R65 (h)).
- **Behavior:**
  - **The fixture (R68 (a), (b)).** A throwaway test config kept in the kit (proposed `harness-tests\opencode-marker\`, a proposal): a scratch `opencode.json` declaring `local-tools` under `mcp.servers` [S048]; one NAMED custom sub-agent file (not a built-in agent, R37 (d)) told to make one tool call carrying a per-run unique marker; a test plugin that appends every `execute.before`, `execute.after` and `evaluate` payload [S056] and every subscribed event incl. `session.idle` [S057] as one JSON line to a marker log, refuses one designated second call (a throw in `execute.before` [S057], `deny` in `evaluate` [S056]), logs the runtime it runs under, and tries to start `powershell.exe`; a scratch `CLAUDE.md` with a sentinel line and a scratch global `AGENTS.md`, so the `~/.claude/CLAUDE.md` fallback [S045] is never taken. ASCII, LF, no credential.
  - **The procedure (R68 (a), (b), (c)).** Written and repeatable (proposed `docs/measurements/opencode-marker.md`; commands that worked go to RECIPES.md): copy the fixture into a SCRATCH project and a SCRATCH config directory (via `XDG_CONFIG_HOME` [S066]; the record states which directory OpenCode actually read) - never the owner's profile or real OpenCode config; run `opencode run --standalone --format json --auto` [S060] with a prompt that has the primary hand the unit to the named sub-agent [S051]; keep the marker log and the JSON output. The model is one served by Ollama on this machine (R68 (c)); which one, and any other provider, the owner chooses and the record names; keys by NAME only. Installing OpenCode and signing in to a provider are the OWNER's acts; an agent does neither. The suite never runs OpenCode.
  - **The checker (R68 (b), R65 (g)).** A script in the fixture folder (proposed `check-marker.ps1`) reads the marker log, the run output and owner-given parameters (OpenCode version, model, provider) and writes the record. Marker seen in a refusing hook's payload from the child session and the designated call refused -> `ADMITTED`; the same with a listed point missing (no turn-end block, no `powershell.exe`, no working directory or session id, no Ollama route) -> `ADMITTED-WITH-LIMITS <limits>`; marker absent from every refusing-hook payload, or seen only in lifecycle events -> `NOT ADMITTED - <reason>`.
  - **The record (R68 (a), R65 (g), (h)).** `docs/measurements/opencode-<yyyymmdd>.md` in S78's conventions: ASCII, LF, the machine from `## Measured on`, OpenCode version, date, model and provider, the marker, config / command / agent folders read, `CLAUDE.md` read yes/no, MCP tool names seen, sub-agent launched and depth, each NOT-settled point above answered with what was observed (`NOT-RUN` if not observed), and the `Verdict:` line. A `NOT ADMITTED` record is a complete result, and R69 is then not started (R65 (g)).
  - **The hand-off (R65 (f), (g)).** `/change` drafts one proposal under `docs/changes/<name>/`: a contract pinning the record's facts, the version and the marker used (R37 (c), (d)) - or, on `NOT ADMITTED`, the finding for `## Out of scope` with the record as evidence. The owner applies it with `dad change-apply`; nothing here edits `docs/DESIGN.md`.
- **Data / interfaces:** `harness-tests\opencode-marker\` (fixture + checker, new), `docs/measurements/` (procedure + record), `docs/RECIPES.md`, `docs/changes/<name>/` (drafted), `CHANGELOG.md` (0.66.0 paragraph), `test-kit.ps1`.
- **Dependencies:** S77 (0.66.0 open, `## Measured on`); S78 (the `docs/measurements/` conventions). The live run needs OpenCode installed by the owner and an Ollama model pulled.
- **Acceptance (testable):** fixtures = recorded marker logs and run output in a sandbox; no suite case runs OpenCode or a model.
  - [ ] AC1 (R68 (b), R37 (d)): a fixture log with the marker in an `execute.before` or `evaluate` payload of the child session and the designated call refused gives `Verdict: ADMITTED`; the marker only in lifecycle events, or absent, gives `Verdict: NOT ADMITTED - <reason>`; each writes a complete record.
  - [ ] AC2 (R68 (a)): a passing marker with no turn-end block, no `powershell.exe` start, or no working directory / session id in the payload gives `ADMITTED-WITH-LIMITS` naming each missing point; a point with no observation reads `NOT-RUN`.
  - [ ] AC3 (R65 (h)): the record is ASCII, LF, no BOM, names the machine, the OpenCode version, the model and provider and the marker; the secret scan passes on the fixture folder and the record.
  - [ ] AC4 (R68 (a)-(c), owner-run): `docs/measurements/opencode-<date>.md` exists with every field filled, names the machine and the OpenCode version, answers each listed open point with what was observed, and carries a `Verdict:` line; the procedure file exists beside it.
  - [ ] AC5 (R65 (f), (g)): a proposal under `docs/changes/<name>/` cites that record and `dad change-impact` exits 0 on it; it is not applied by this story.
  - [ ] AC6 (R65, R68 (d), (e)): `global\`, `install.ps1`, `uninstall.ps1`, `dad-guard.ps1`, `dad-loopguard.ps1`, the hooks files, `models.json`, `harness-versions.ps1` and `dad-doctor.ps1` are unchanged by this story (git diff).
- **Dev notes:** no source gives the `execute.before` payload fields or the event type list: pin the checker's parser on the log captured on the measuring machine, stored as a fixture. `--standalone` keeps the run off the shared per-user background server that owns configuration [S060]. If OpenCode reads the owner's real config folder despite `XDG_CONFIG_HOME`, stop the run and record that; a system config in `%ProgramData%\opencode` or the HKLM policy key [S044] applies machine-wide - the record says whether one exists, the procedure does not touch it. Keep the checker where the inventory cases (`.cmd` wrapper, uninstall lists) do not reach; if it cannot be, ask before touching `uninstall.ps1`. Names and paths are proposals - confirm in the first task. Every new Test-Case must be shown FAILING against a seeded defect (then restored) before the unit closes. ASCII only, LF.
- **Out of scope (waits for the contract, R65 (f)):** R68 (d) the `install.ps1` OpenCode switch, the thin adapter in OpenCode's plugin format for `dad-guard.ps1` and `dad-loopguard.ps1`, `dad gates-smoke` under OpenCode and the per-fact `test-kit.ps1` cases; R68 (e) the `harnesses.json` manifest and the scripts and R40 report reading it; teardown in `uninstall.ps1` (R37 (e)); Basalt under OpenCode (R68 (c), after R67 ships); any default or recommendation (R65); R69.

### Story S81: Web grounding reaches the source directly - `ingest_url` answers a known link without a search, `web_search` no longer rests on scraping DuckDuckGo's HTML, and captured pages land in ONE folder with provenance   (R61, C13)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a question whose answer lives at a known source is answered by fetching that link, and a search, when one is needed, runs through the provider the owner chose - instead of a DuckDuckGo HTML scrape on every request and two capture folders (`docs/web`, `docs/sources`) with no stated rule.
- **Context:** R61 (added 2026-12-06, change `web-search-rework`). `web_search` and `ingest_url` are the `local-tools` server's only online tools; the built-in WebSearch / WebFetch stay unused (CLAUDE.md, "Web / grounding"). R61 leaves four decisions OPEN "to be decided in `/design` before any build": (a) the provider, or none; (b) the capture folder, `docs/web` or `docs/sources`; (c) committed or ignored; (d) what a direct-link answer cache looks like, if any. The same change settles the two items deferred from T46.7 (the two folders; committed or ignored). A provider that needs a credential holds it by NAME only, and the kit works offline without it, as today. This story implements the decisions; it does not take them.
- **Behavior:**
  - **Gate first (C13):** before the first task, read DESIGN's `## Contracts` C13, which pins (a)-(d) (met 2026-12-15). When it is ever missing, stop with a question: run `/design` (architect-agent, human-approved options) to pin them, then resume. No code is written on a guess.
  - **Direct link (R61):** `ingest_url` fetches a given link and persists it into the ONE capture folder (b) with provenance - source URL and fetch date in the file's header; a question that cites a known source is answered from that link with no search call.
  - **Search without scraping (R61, (a)):** `web_search` uses the chosen provider; with provider "none", it returns an explicit "no search provider configured - give a link to `ingest_url`" answer rather than scraping. Any credential is read from a named environment variable; the name appears in the docs, never a value.
  - **Offline stays (R61):** with no network, or no credential, every other tool, the build and the suite behave as today; the online tools say so and exit cleanly.
  - **One folder (R61, (b), (c)):** captured pages land only in the chosen folder; `.gitignore` and the commit rule follow decision (c); the other folder is no longer a capture target. A direct-link answer cache exists only if (d) says so, in the shape (d) pins.
  - **The documents:** CLAUDE.md template text, README, GUIDE and CHEATSHEET say how to ground: link first, search when needed, where captures go, which variable holds a key.
- **Data / interfaces:** `local-tools\` (the `web_search` / `ingest_url` tools and their advertised tool list), the capture folder and `.gitignore`, `docs/SOURCES.md` conventions if (b) is `docs/sources`, `templates\` CLAUDE.md text, `README.md` / `docs/GUIDE.md` / `CHEATSHEET.md`, `CHANGELOG.md` (0.66.0 paragraph), `test-kit.ps1`.
- **Dependencies:** contract C13 (applied 2026-12-15 by change `web-search-rework-contract`; it pins decisions (a)-(d), the gate above is met). S77 only for the 0.66.0 CHANGELOG entry being open.
- **Acceptance (testable):** fixtures = a local stub HTTP server and a sandbox project; no suite case reaches the real web.
  - [ ] AC1 (R61): `ingest_url` on the stub link writes ONE file into the chosen capture folder whose header carries the source URL and the fetch date; no search request reaches the stub.
  - [ ] AC2 (R61): `web_search` makes no request to a DuckDuckGo HTML endpoint (a case reading the server source finds none); with provider "none" it returns the "no search provider configured" answer; with the stub provider and the credential variable set it returns the stub's results.
  - [ ] AC3 (R61): with the credential variable unset, `web_search` answers without the provider and without error text that contains a value; the secret scan passes on the repository and the docs (`scan-secrets.ps1`).
  - [ ] AC4 (R61, (b), (c)): no tool writes into the folder not chosen; the chosen folder is committed or ignored exactly as decision (c) says (a `.gitignore` case).
  - [ ] AC5 (R61): the MCP server's advertised tool list still names `web_search` and `ingest_url` and no built-in web tool; `--reindex` still passes.
  - [ ] AC6: README, GUIDE and CHEATSHEET each state link-first grounding, the capture folder and the credential variable NAME.
- **Dev notes:** the contract id and the exact folder come from the `/design` decision - do not hard-code either before it lands. A C# change needs `dotnet build` and a re-run of `install.cmd`; run the filtered cases by name (`web`, `ingest`, `advertised tool list`) per task. Every new Test-Case must be shown FAILING against a seeded defect (then restored) before the unit closes (CLAUDE.md, retro of 2026-11-28). ASCII only, LF.
- **Out of scope:** choosing the provider, the folder, committed-or-ignored or the cache shape (`/design`); changing the rule that web tools are the `local-tools` ones; any change to R65-R69 or the research agents' flow beyond naming the new capture folder.

### Story S82: Phase 4 - OpenCode parity is GENERATED - the kit's commands and agents, the per-project MCP entry and the two gates run under OpenCode from the Claude-side single source, and what OpenCode cannot do is stated   (R69, R68, R65, C15)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a person who installs the OpenCode switch gets the DrDad loop under OpenCode, produced from `global\commands\*.md` and `global\agents\*.md` at install time - never a second hand-kept copy - and a README that says exactly where parity stops.
- **Context:** DEFERRED out of 0.66.0 by R65 (e) (the owner, 2026-12-13): not built in this release. R69 is Phase 4 of R65 (change `runtime-and-harness-reach`). It starts ONLY when S80's record carries `Verdict: ADMITTED` or `ADMITTED-WITH-LIMITS` and the owner has applied the `/change` that pins that record as a contract (R65 (f), (g)); on `NOT ADMITTED` this story is not started and is closed as "not started - R68 said no". R39's rules for Copilot CLI parity hold here word for word: measure first, no fork, explicit and additive and reversible, an honest boundary. What the sources say: commands and agents are Markdown files in the global and `.opencode/` folders [S046, S047]; a primary hands work to a named sub-agent with the `subagent` tool [S051]; a stdio MCP server goes under `mcp.servers`, its tools named `<server>_<tool>` [S048]; plugins are TS/JS modules in `.opencode/plugins/` with `execute.before` / `execute.after` hooks and a permission `evaluate` hook [S056, S058, S059]; permission rules are last-match-wins [S050]. The facts it builds on (tool names, the sub-agent launch form, the payload fields, whether a turn-end block exists) are the ones S80 measured and the contract pins: read that contract's id before the first task.
- **Behavior:**
  - **Gate first:** before the first task, check that DESIGN holds the contract from S80's `/change` - it is C15 (applied 2026-12-23, change `opencode-harness-contract`) - and that S80's record (`docs/measurements/opencode-20261223.md`, verdict `ADMITTED-WITH-LIMITS`) is not `NOT ADMITTED`. When either is missing, stop with a question; no file is generated on documentation alone.
  - **Commands and agents generated (R69 (a)):** the OpenCode install step writes OpenCode's command and agent files FROM `global\commands\*.md` and `global\agents\*.md`: frontmatter translated (description, mode, the R58 model pin, the tool list as permission rules), the argument placeholder mapped, tool names rewritten to the measured ones. Each generated file says in its first lines that it is generated and from which file. `global\` stays the only hand-edited source.
  - **Task-tool wording translated (R69 (b)):** the generator maps "launch the `*-agent` with the Task tool by exact name" to OpenCode's measured way of launching a named sub-agent; agent names do not change.
  - **`local-tools` per project (R69 (c)):** `new-project.ps1` and `upgrade-project.ps1` write the project's OpenCode MCP entry from the same placeholder the `.mcp.json` template uses; no machine path in a committed file; the dev-path placeholder rule and its move-safety case still hold.
  - **Gates travel (R69 (d)):** the Stop guard, the loop guard, the gate log and `dad gates-smoke` work under OpenCode from the same scripts, through a thin adapter in OpenCode's plugin format; `close-unit`, `doc-stats` and the other `dad` verbs are not changed. A `[feel]` sign-off stays typed by a person at a console (R55).
  - **Honest boundary (R69 (e)):** whatever S80 showed OpenCode cannot do (for example a gate that cannot refuse a turn ending) is recorded in DESIGN's `## Out of scope` through the contract, and the README's harness table states it; partial parity that says so beats claimed parity that fails silently.
  - **Teardown and documents (R69 (f)):** `uninstall.ps1` removes every generated file and the plugin; README, GUIDE and CHEATSHEET name the OpenCode switch, the OpenCode version the contract was measured against, and what is and is not at parity. Nothing becomes a default (R65).
- **Data / interfaces:** the OpenCode generator script and its `.cmd` wrapper (new), `install.ps1` (the switch, explicit and additive), `uninstall.ps1`, `new-project.ps1`, `upgrade-project.ps1`, the plugin adapter for `dad-guard.ps1` / `dad-loopguard.ps1`, `harnesses.json` if the contract creates it, `README.md` / `docs/GUIDE.md` / `CHEATSHEET.md`, `CHANGELOG.md` (0.66.0 paragraph), `test-kit.ps1`.
- **Dependencies:** S80 (ADMITTED record) and the applied `/change` that pins it - contract C15 (change `opencode-harness-contract`, applied 2026-12-23); S77 (0.66.0 open). Independent of S78 and S79 (R65 (f)).
- **Acceptance (testable):** fixtures = a sandbox profile and sandbox projects; no suite case runs OpenCode or a model.
  - [ ] AC1 (R69 (a)): regenerating into a sandbox yields one OpenCode file for every file of `global\commands` and `global\agents`; a case fails when one is missing, when a generated file names a tool or agent that does not exist under OpenCode, or when its first lines lack the "generated from <file>" note.
  - [ ] AC2 (R69 (a), (b)): a generated command that tells the orchestrator to launch an agent contains OpenCode's measured launch form and the unchanged agent name, and contains no "Task tool" wording.
  - [ ] AC3 (R69 (c)): after `new-project` and `upgrade-project` on fixtures, the OpenCode MCP entry points at `local-tools` through the placeholder-derived path and the move-safety case passes; no machine-specific path is in a committed file.
  - [ ] AC4 (R69 (d)): `dad gates-smoke` under the OpenCode adapter on recorded hook payloads blocks the same cases the Claude-side run blocks and writes the gate log line; a case shows the adapter FAILING on a seeded defect.
  - [ ] AC5 (R69 (e)): each limit named by S80's record appears in the README harness table and in the contract's out-of-scope entry.
  - [ ] AC6 (R69 (f)): `uninstall.ps1` on a sandbox removes every generated file and the plugin and nothing else; the inventory cases pass; README, GUIDE and CHEATSHEET name the switch, the measured version and the parity boundary.
  - [ ] AC7 (R65): without the OpenCode switch, `install.ps1` output for the Claude side is byte-identical to before (git diff of the install result on a sandbox).
- **Dev notes:** the generator works from S80's measured tool names and payload fields stored as fixtures; if a field is `NOT-RUN` in the record, that part is out of scope, not guessed. Names and paths are proposals - confirm in the first task. Every new Test-Case must be shown FAILING against a seeded defect (then restored) before the unit closes (CLAUDE.md, retro of 2026-11-28). ASCII only, LF.
- **Out of scope:** any default or recommendation (R65); Basalt under OpenCode beyond what R67 ships; any change to `close-unit`, `doc-stats` or the `dad` verbs; R66-R68 (their own stories).
- **Contract C15 (added 2026-12-23, change opencode-harness-contract):** C15 pins, measured against OpenCode v2.6.7 on Windows 11: the files read from the start folder (`opencode.json`, `.opencode\agents\<name>.md`, `.opencode\plugins\<file>.js`, `CLAUDE.md`), the `local-tools` entry under `mcp.servers` with tools named `<server>_<tool>`, the `subagent` launch tool (`agent`, `description`, `prompt`; one level), the plugin hooks `execute.before` / `execute.after` / `evaluate` with their payload fields, and a refusal by `throw` in `execute.before` - the per-tool-call hook the loop guard needs. C15 (i) lists as UNMEASURED, so by this story's Dev-notes rule each is out of scope until measured and pinned by a change to C15: (a) a hook or refusal when a turn ENDS - so the Stop guard half of "Gates travel" and of AC4 cannot be built on C15 alone; (b) where an adapter gets the working directory - C15 (g): hook payloads carry `sessionID` but no directory, and the story that builds the adapter measures that first; (c) a command folder and the command file format, which "Commands and agents generated" and AC1 / AC2 depend on for commands; (d) config precedence (user vs project, `AGENTS.md` vs `CLAUDE.md`), sub-agents that launch sub-agents, and a refusal by `effect = "deny"` in `evaluate` alone. Each is a QUESTION for the owner in T82.1, not a decision made here.

### Story S83: Qwen4-35B-A3B is listed as an Ollama manifest model, honestly - one manifest entry for the measured tag, the minimum Ollama version as a doctor WARNING, and the measured speed and offload in the listing   (R66, R65)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the Ollama listing of Qwen4-35B-A3B rests on the measured record, not on an earlier upload: one `models.json` entry for the tag that was measured, a generated Modelfile, an optional minimum-Ollama-version field that `dad doctor` reads, and documents that state the offload and speed with the machine named and claim nothing about quality.
- **Context:** the record `docs/measurements/basalt-20261214.md` (Ollama half; R66 (a), verdict WORKS) measured the official tag `qwen4:35b-a3b-q4_K_M` (36 GB) on Ollama 0.40.22: `num_ctx` 65536 in the request, `ollama ps` 36 GB at 65%/35% CPU/GPU, context 65536; warm 67.7-73.8 t/s (71.4 / 67.7 / 73.8 over three runs, `think: false`, 512 tokens max), cold load 12.9 s. Through Claude Code (a throwaway `qwen4-spike-cc` = `FROM qwen4:35b-a3b-q4_K_M` + `PARAMETER num_ctx 65536`, made by hand outside the kit): tool round trip PASS 32 s; a kit sub-agent with NO pin PASS 25 s (the Cloud-pinned copy got HTTP 404 `model_not_found` - the install's pin, not the model); later turns 1 s and 9 s. Machine: RTX 5080 16,303 MiB, 62 GB, Windows 11 (R65 (h)). Sources: the tag is 37GB, 1M context, Text and Image input [S015], with tools, vision and thinking badges and four thinking levels xhigh / high (default) / low / off [S014]; no minimum Ollama version is printed [S014]; v0.40.21 is the first release that announces the model [S016] (the minimum is INFERRED from that, SOURCES.md Q1); v0.40.22 makes `ollama run` offer Qwen4's thinking levels [S017]. What `models.json` holds TODAY: alias `quality` = `qwen4-35b-a3b-cc` FROM `qwen4:35b-a3b-q4_K_M`, `approxVramGb` 37, `autoPull` false, `default` false, role text saying "needs Ollama 0.40.21 or newer" and "measured on the robit upload of the same Q4_K_M build" (2026-12-13), and "The Local recommendation for /build"; alias `rebel` = `qwen4-35b-a3b-rebel-cc` FROM `robit/qwen4-35b-a3b-obliterated` (a third-party upload, opt-in); the retired list holds `qwen3-coder-next-cc`. The default is `dev` (`devstral-cc`). README (Local section) carries matching prose ("65 to 78 tokens/s ... robit upload"); the Local model table is in `CHEATSHEET.md`.
- **Behavior:**
  - **One entry (R66 (b)).** Exactly ONE manifest entry names `qwen4:35b-a3b-q4_K_M` (alias, `-cc` name, base tag, role, memory figure); `sync-models.ps1` generates its Modelfile (`FROM` + `PARAMETER num_ctx` from `numCtx`); no `.ps1` gains a model name or tag. Whether this is the existing `quality` entry re-grounded on the record or a change to it is the first task's QUESTION (below); `rebel` is not changed by this story.
  - **Minimum Ollama version (R66 (b)).** A new OPTIONAL per-model manifest field (name proposed in the first task, e.g. `minOllamaVersion`) on this entry; entries without it behave as today. `dad-doctor.ps1`, when the model is present and the installed Ollama is older, prints a WARNING naming the model, the installed version and the minimum - never a failure; equal or newer prints nothing new. `install.ps1` never updates Ollama (R40). The documents state the value's basis: v0.40.21 is the first release announcing the model [S016], no minimum is printed [S014], the measurement ran on 0.40.22 (record).
  - **Honest listing (R66 (d), R65 (h)).** The entry's memory figure and role, the README Local paragraph and the CHEATSHEET Local model table say: does NOT fit a 16 GB card; 36 GB loaded, 65% CPU / 35% GPU; 67.7-73.8 t/s warm on the fixed prompt with thinking off; measured 2026-12-14 on an RTX 5080 16 GB, 62 GB, Ollama 0.40.22 (record). The robit-upload figures are no longer the basis. Nothing claims quality; the Ollama-vs-Basalt quality comparison is stated as NOT measured (record).
  - **Thinking level (R66 (c)), as recorded.** The raw-speed runs used `think: false`; the Claude Code run used a Modelfile with no thinking setting, i.e. the server's default. The kit sets no thinking level for this model on Ollama (no Modelfile parameter, no request field); the documents state both facts.
  - **Default unchanged (R66 (e)).** The manifest's `default: true` stays on the entry that carries it today (`dev`); `autoPull` for this entry is not turned on.
  - **Gates unchanged (R66 (f)).** The documents keep R34 (b)'s statement that Local is the weakest backend and do not claim a full `/design -> /build -> close` on this model.
  - **CHANGELOG.** `## 0.66.0 - in progress` gets this story's paragraph with the measured numbers above and the record path.
- **Data / interfaces:** `models.json`, `sync-models.ps1` (only if the new field must be tolerated), `dad-doctor.ps1`, `README.md`, `CHEATSHEET.md`, `docs/GUIDE.md` (if it names the model), `CHANGELOG.md`, `test-kit.ps1`.
- **Dependencies:** S77 (0.66.0 open). Independent of S78 and S79: Basalt serves its own pack and its own served name (C12).
- **Acceptance (testable):** fixtures = a sandbox profile, a copy of `models.json`, a stub `ollama` that prints a chosen version. No suite case runs a model, pulls a model or needs a GPU.
  - [ ] AC1 (R66 (b)): a manifest case finds exactly ONE entry whose base tag is `qwen4:35b-a3b-q4_K_M`, with alias, `-cc` name, role and memory figure; `models.json` is valid JSON with no BOM; the Fast test cases `models\.json is valid|Modelfiles remain|default model matches the manifest` pass.
  - [ ] AC2 (R66 (b)): `sync-models.ps1` against a sandbox output generates this entry's Modelfile as `FROM qwen4:35b-a3b-q4_K_M` plus `PARAMETER num_ctx` equal to the manifest's `numCtx`, with no thinking parameter; a case fails when any `.ps1` other than test fixtures contains `qwen4` or the tag.
  - [ ] AC3 (R66 (b)): sandbox `dad doctor` with the stub `ollama` reporting 0.40.20 prints the WARNING naming the model, `0.40.20` and the manifest minimum, and the doctor's exit status is unchanged; with 0.40.22 no such line; a manifest entry without the field produces no line.
  - [ ] AC4 (R66 (b) / R40): a case shows `install.ps1` contains no Ollama download, upgrade or installer call introduced by this story (diff of the install's command list on a sandbox run is unchanged).
  - [ ] AC5 (R66 (d), R65 (h)): a README / CHEATSHEET case finds, for this model, "does not fit" a 16 GB card, `65%` / `35%`, the measured t/s range, the date 2026-12-14 and the machine; the case fails when the row is missing or still cites the robit upload as the basis.
  - [ ] AC6 (R66 (e)): a manifest case shows the entry with `default: true` is the same alias as before this story (`dev`) and this entry has `default` false and `autoPull` false.
  - [ ] AC7 (R66 (c), (f)): the README states the thinking level as recorded (raw speed `think: false`; Claude Code the server's default; the kit sets none) and keeps the Local-is-weakest statement; no line claims quality or a full loop on this model (string case).
  - [ ] AC8: the CHANGELOG `## 0.66.0 - in progress` paragraph for S83 exists with the record path; the inventory and ASCII cases pass.
- **Dev notes:** cite `docs/measurements/basalt-20261214.md` for every number and [S014]-[S017] for every statement about the tag; nothing from memory. QUESTIONS for the owner in the first task: (1) S83 re-grounds the existing `quality` entry (same tag) rather than adding a second entry for the same tag - confirm, since R66 (b) says one entry; (2) the minimum value: 0.40.21 (first release announcing the model [S016], inferred) or 0.40.22 (the version measured); (3) the memory figure: `approxVramGb` 37 [S015] or the measured 36 GB (`ollama ps`); (4) whether the role's "The Local recommendation for /build" stays - it reads as a quality claim R66 (d) does not support. Every new Test-Case is shown FAILING against a seeded defect, then restored (CLAUDE.md, retro of 2026-11-28). Filtered run: `.\test-kit.ps1 -SkipBuild -Only "S83\b|T83\."` (no C# change); re-run `install.cmd` after. ASCII only, LF.
- **Out of scope:** anything about Basalt (S78, S79, C12); changing the Ollama default model; turning on `autoPull`; any quality claim; the `rebel` entry; `dad model-probe` (dropped - the measurement was done by hand); OpenCode (R65 (e)).

### Story S84: `dad change-view <name>` prints a change proposal to the console, read-only - the proposal and, for each MODIFIED or REMOVED item, the design text it replaces   (R51)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the owner reads a proposal in the terminal before deciding to run `dad change-apply`, without opening an editor and without the `[y/N]` prompt (owner request 2026-12-15; BACKLOG - after S81).
- **Behavior:**
  - `dad change-view <name>` prints `docs/changes/<name>/proposal.md` to the console, then for each MODIFIED or REMOVED item the CURRENT design text (`now:`) beside the proposed text, reusing `change-lib.ps1`, which `dad change-apply` already uses to print them.
  - It is READ-ONLY: it writes no file, stages nothing, asks nothing, edits no design text, and never applies. Exit 0 when it printed; a name that is not `lowercase kebab-case`, or a missing proposal, exits 1 with one line.
  - `dad change-apply` is unchanged and remains the only writer; `dad.cmd` usage lists the new verb.
- **Data / interfaces:** `change-view.ps1` (new), `change-lib.ps1` (reused, not changed), `dad.cmd`, `README.md` / `docs/GUIDE.md` / `CHEATSHEET.md` (one line), `CHANGELOG.md`, `test-kit.ps1`.
- **Dependencies:** none.
- **Acceptance (testable):** fixtures = a sandbox project with a LOCKED design and a proposal with one ADDED, one MODIFIED and one REMOVED item.
  - [ ] AC1 (R51): `dad change-view` prints the proposal text and the `now:` text of the MODIFIED and REMOVED items, and the file hashes of `docs/DESIGN.md` and `docs/changes/` are identical before and after.
  - [ ] AC2: a bad name and a missing proposal each exit 1 with one line and print no design text.
  - [ ] AC3: the usage in `dad.cmd` names `change-view`, and a case finds no write call in `change-view.ps1`.
- **Dev notes:** every new Test-Case is shown FAILING against a seeded defect (e.g. make the script write the design), then restored (CLAUDE.md, retro of 2026-11-28). ASCII only, LF. Filtered run `.\test-kit.ps1 -SkipBuild -Only "S84\b|T84\."`.
- **Out of scope:** applying, editing or archiving a proposal; changing `change-apply`'s prompt or output; any paging.

### Story S85: The spend journal - raw token lines in `_tmp/spend/`, a committed per-unit and per-story summary with an estimated cost in `grades/spend-summary.jsonl`, and a price file the owner fills   (R38, C14)   <!-- Status: DONE closed:close-unit -->
- **Goal:** at the end of a project the owner can total tokens by model, backend (cloud, Basalt, Ollama) and task, and see an estimated dollar cost and what the local model took off the cloud budget - trends, not exact values (owner request 2026-12-15; amended by change `spend-log-tmp-summary`). The report itself is a LATER story.
- **Behavior:**
  - **Gate first:** read DESIGN C14 as amended 2026-12-15 (changes `spend-log-journal` and `spend-log-tmp-summary`); every file, line shape, field and writer comes from it, and each **[P]** choice was approved when it was applied.
  - **Measure first (C14 evidence):** whether a Claude Code transcript names the subagent that made a message, and whether Basalt's and Ollama's answers carry token usage. Until measured, `agent` is `main` or `unknown` and local `in`/`out` are `null`; never a guess.
  - **Raw lines (C14 a, b):** `dad spend-log` appends one `cloud` line per not-yet-logged message to `_tmp/spend/spend-raw.jsonl` (idempotent by `msg`, C4a's per-`message.id` MAX rule); a missing transcript, a non-Claude-Code harness or a project with no `_tmp` appends nothing and says why, exit 0.
  - **`local_generate` (C14 c.2):** appends one `local` line to the same raw journal, only when the project's `_tmp` folder already exists (never creating it); a failed append never changes the draft returned.
  - **Summary at every close (C14 c.3, d):** `close-unit` calls `dad spend-log`, rolls up the raw lines since the previous summary line and appends ONE unit line to `grades/spend-summary.jsonl` BEFORE its commit (so the tree is clean after a close); at a story-level close it also appends the story line and writes one `Spend (estimate ...)` line into `grades/<story>_EVIDENCE.md` (C14 f). Any failure is a WARN and never fails the close; a unit whose raw lines were swept is `"partial":true`.
  - **Prices (C14 e):** `grades/spend-prices.json` ships with every price `null`; the cost fields are `null` and name the models missing a price until the owner fills the table; a filled table gives the pinned arithmetic; local compute counts as $0.
  - **Counts only:** no prompt, reply, command line or credential value in any of the three files; ASCII, LF, no BOM.
- **Data / interfaces:** `spend-log.ps1` (+ `.cmd`, `dad.cmd` usage), `close-unit.ps1`, `local-tools\Rag.cs` (`LocalGenerateAsync`), `grades/spend-prices.json` (new, shipped by the kit and by `new-project.ps1` / `upgrade-project.ps1`), `docs/measurements/` (the first task's record), `README.md` / `docs/GUIDE.md` / `CHEATSHEET.md`, `CHANGELOG.md`, `test-kit.ps1`.
- **Dependencies:** none. (A C# change: the story closes with `close-unit -Full`, retro of 2026-12-15.)
- **Acceptance (testable):** fixtures = a sandbox project with a `_tmp` folder, a recorded transcript file, a stub local server answering with and without `usage`.
  - [ ] AC1 (C14 b, c.1): `dad spend-log` over the fixture transcript appends one `cloud` line per deduped message to `_tmp/spend/spend-raw.jsonl` with the right token numbers, equal to what `dad run-summary` prints for the same window; a second run appends nothing.
  - [ ] AC2 (C14 c.2): `local_generate` against the stub appends one `local` line (`in`/`out` as reported, `null` when absent, `ms`, `server`); with no `_tmp` folder it appends nothing, creates no folder and still returns the draft.
  - [ ] AC3 (C14 a, c.3, d): `close-unit` appends ONE unit line to `grades/spend-summary.jsonl` per close, before its commit (clean tree after), attributing the raw lines since the previous summary line; a story-level close adds the story line and the EVIDENCE `Spend` line; a swept raw journal gives `"partial":true`; and `close-unit` still closes when `spend-log.ps1` is missing or throws.
  - [ ] AC4 (C14 e): with every price `null` the `usd` entry is `null` and names the missing models; a filled fixture table gives the pinned arithmetic including `local_would_have_cost_est`.
  - [ ] AC5 (C14 a): no line in any of the three files contains the prompt or reply text (seeded: a prompt string, then search all three); every file is ASCII, LF, no BOM; a failed append changes neither `local_generate`'s answer nor a close's exit code; `dad-guard` does not count `_tmp\spend\` or the summary as unverified work.
  - [ ] AC6: README, GUIDE and CHEATSHEET name the three files and the single writer verb; the secret scan and the inventory cases pass.
- **Dev notes:** every new Test-Case is shown FAILING against a seeded defect, then restored (CLAUDE.md, retro of 2026-11-28). A `local-tools` change needs `dotnet build` and `install.cmd` afterwards. The existing `local_generate` test helper must run in a sandbox so a test never writes into the kit's own `_tmp\spend\`.
- **Out of scope:** the report / query verb; reading any of the three files in a gate, finding or grade; changing `dad run-summary`; estimating tokens from text length; an electricity cost for local compute (a later `/change` once a power draw is measured); any price the owner has not entered.

### Story S86: `dad run-summary` counts SUBAGENT tokens - it reads the main transcript plus every `agent-*.jsonl` of the session, dedupes by `message.id`, and prints a by-source line   (R38 (c), C4e)   <!-- Status: DONE closed:close-unit -->
- **Goal:** the token total `dad run-summary` prints at the end of a `/build` run includes dev, qa, grade and hygiene subagents, not only the main session, and says which part came from where (change `run-summary-subagent-tokens`, applied 2026-12-15).
- **Behavior:**
  - **Gate first:** read DESIGN C4e (it extends C4a; C4b and C4c are unchanged); every file, rule, printed line and string comes from it.
  - **Files read:** the main transcript M plus `<M dir>\<M name>\subagents\agent-*.jsonl`, no recursion, never a `.meta.json`; a missing folder is not an error; a missing M reads no subagent file.
  - **Counting:** C4a's per-field MAX per `message.id` across ALL files; the window applies to every entry's own timestamp; the skip rules apply per entry in every file.
  - **Printed:** the C4a line with the source text `+ N subagent file(s)` (or the `no subagents folder: main transcript only` note), and the `tokens by source:` line only when a subagent entry was counted; an unreadable subagent file is counted, not fatal.
  - **Consistency:** `spend-log.ps1` (C14) already reads the same file set; for one window its cloud totals equal this script's total.
- **Data / interfaces:** `dad-run-summary.ps1`, `test-kit.ps1`, `CHANGELOG.md`, `docs/GUIDE.md` (the run-summary paragraph).
- **Dependencies:** S85 (the shared file set and the fixture helpers).
- **Acceptance (testable):** fixtures = a counts-only transcript with a `subagents` folder (C4e worked example).
  - [ ] AC1 (C4e worked example): the fixture prints the 3,900 / 800 / 150,000 line and the by-source line exactly as pinned; an id in two files counts once; a sum-instead-of-MAX seed fails.
  - [ ] AC2: no subagents folder prints the note and the C4a numbers; a missing main file prints C4a's line and reads no subagent file; reading only the main file fails the by-source case.
  - [ ] AC3: an unreadable subagent file is counted not fatal; a subagent entry older than the window start is excluded; the two existing C4a drift cases pass unchanged.
  - [ ] AC4: for one window the cloud totals of `spend-log.ps1`'s raw lines equal `dad run-summary`'s total on the same fixture.
- **Dev notes:** every new Test-Case is shown FAILING against a seeded defect, then restored (CLAUDE.md retro of 2026-11-28). No C# change, so the Story test suffices at close.
- **Out of scope:** a per-agent breakdown in run-summary (it belongs to the spend journal); an older Claude Code layout; a subagent that launches a subagent.

### Story S87: `use-model <alias>` on Basalt refuses an alias whose pack file is missing, naming the pack, and writes nothing   (R67 (b), (c), C12)   <!-- Status: DONE closed:close-unit -->
- **Goal:** a Basalt alias that is `[not downloaded]` can no longer be selected, so the next session never starts on a served name the running Basalt does not serve (grades/S79_GRADE.md, Suggestion 2).
- **Context:** `use-model.ps1` (around :82-89, S79) accepts any alias in Basalt's `models` list, including one whose pack is absent. `use-model rebel` without its pack writes `qwen4-rebel`, which the generated config leaves out (C12: "lists every Basalt entry whose pack file exists"), so the next session fails. `Get-BasaltEntryPacks` (already called around :48 for the listing) returns each entry's `Exists`.
- **Behavior:**
  - **Gate first:** read DESIGN C12 ("The same aliases on every server", "Agent model pins", and the `use-model` bullet under the selection decision); every string and rule comes from it.
  - On the recorded server Basalt, `use-model <alias>` where the alias's entry has `Exists` false is REFUSED: one line naming the alias and the missing pack file, a non-zero exit, nothing written (C12: an alias the server does not serve is an error naming the aliases it does serve; every model name the kit writes for a Basalt selection is a name the server serves).
  - An alias whose pack exists behaves exactly as today; `use-model` with no argument (the listing, `[not downloaded]`) is unchanged; Ollama is unchanged.
- **Data / interfaces:** `use-model.ps1`, `test-kit.ps1`, `CHANGELOG.md` (the open release's paragraph).
- **Dependencies:** S79 (DONE).
- **Acceptance (testable):** fixtures = a sandbox profile recorded on Basalt, a fixture `models.json` with two Basalt entries, one pack file present and one absent. No case starts Basalt.
  - [ ] AC1 (C12): `use-model <alias>` for the absent-pack entry exits non-zero, prints one line naming the alias and the missing pack file, and the installed `settings.json` hash is unchanged; the case is shown FAILING against the current `use-model.ps1` first.
  - [ ] AC2 (C12): `use-model <alias>` for the present-pack entry writes its served name as today; the existing T79 use-model cases pass unchanged.
  - [ ] AC3: the no-argument listing still prints ` [not downloaded]` for the absent entry; the Fast test cases pass.
- **Dev notes:** use `Get-BasaltEntryPacks`' `Exists`; do not re-test the file path separately. Every new Test-Case is shown FAILING against the current behaviour (the seeded defect is the shipped code), then passes (CLAUDE.md, retro of 2026-11-28). No C# change; Story test at close. Filtered run `.\test-kit.ps1 -SkipBuild -Only "S87\b|T87\.|T79\."`. ASCII only, LF.
- **Open question:** C12 says `use-model` NAMES an absent pack as `not downloaded` in the listing but does not say, for `use-model <alias>`, whether to REFUSE or only WARN. This story writes REFUSE (from C12's "not served = error" and "Agent model pins" rules); the owner confirms, or a `/change` to C12 pins WARN.
- **Out of scope:** downloading a pack; listing changes; `-BasaltPack` overrides beyond what `Get-BasaltEntryPacks` already resolves; the start-command dedupe (S79 Suggestion 4); Ollama aliases.
