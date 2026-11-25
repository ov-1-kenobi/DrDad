# Archived tasks - story S10
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T10.5 - dad-guard's Stop hook records the session pointer to .claude\.dad-session.json (C4b)   (Story S10)
- **Goal:** `dad-guard.ps1`'s Stop hook writes `{session_id, transcript_path, first_seen_utc}` ONCE per
  session to `.claude\.dad-session.json`, so any later plain subprocess (`dad-run-summary.ps1`,
  `publish-run.ps1`) can find both the session clock and the transcript.
- **Touches:** `dad-guard.ps1`
- **Do:**
  1. In hook mode (where `$hook = $raw | ConvertFrom-Json` already parses the payload, ~line 68), write
     `.claude\.dad-session.json` under the resolved `$proj` the FIRST time this session is seen, with
     exactly three keys: `session_id`, `transcript_path`, `first_seen_utc` (UTC, millisecond precision,
     matching C3b's `yyyy-MM-ddTHH:mm:ss.fffZ` so C4's windowing is consistent). Do not rewrite the file on
     later Stops of the same session - `first_seen_utc` must stay the FIRST sighting.
  2. This is ONE EXTRA WRITE of data already in hand, not a new discovery mechanism: `dad-guard.ps1:63`
     already documents that the Stop payload carries `transcript_path`, and `dad-guard.ps1:76-77` already
     opens that file (`Test-Path` + `Get-Item ... CreationTimeUtc`) to derive session start.
  3. Write it as no-BOM UTF-8 JSON, and keep the write best-effort: a failure here must never change the
     Stop hook's own verdict or exit code (the same fail-open discipline the rest of the script follows).
  4. Confirm `.claude\` is gitignored in this project and in the templates - this file is EPHEMERAL RUNTIME
     STATE and must NOT be committed. It is a pointer to a machine-local transcript, valid only on the
     machine that wrote it; committing it would put a dead absolute path into every clone. Add a
     `.gitignore` entry only if one is missing; do not move the file into `grades/`.
- **Acceptance:** running `dad-guard.ps1` in real hook mode against a fixture, with a stdin payload carrying
  `session_id` and `transcript_path`, creates `<fixture>\.claude\.dad-session.json` whose content parses as
  JSON with exactly those three keys, in C4b's worked shape:
  `{"session_id":"abc123","transcript_path":"C:\\Users\\me\\.claude\\projects\\D--projects-DrDad\\abc123.jsonl","first_seen_utc":"2026-09-29T13:38:07.412Z"}`.
  A SECOND Stop in the same session leaves `first_seen_utc` unchanged. The file is NOT tracked by git.
- **Depends on:** none
- **Refs:** `docs/DESIGN.md` C4b (the decision, the three fields, the worked example, and why scanning
  `~/.claude/projects/` for the newest JSONL was REJECTED - it guesses the session by mtime and picks the
  wrong one whenever two sessions share a project); C4c (which consumes `first_seen_utc` as the labelled
  fallback window); R22 (the Stop hook this extends).
- **Context:** READ `docs/DESIGN.md` C4b directly. Its load-bearing sentence: the Stop hook is the ONLY
  place in the kit that ever sees `transcript_path`. Note the deliberate SPLIT from C3a: the gate log is
  EVIDENCE and is committed to `grades/`; this file is STATE and lives in gitignored `.claude\`. Getting
  that backwards is the mistake this Context exists to prevent.

### [x] T10.1 - Ship dad-run-summary.ps1 implementing contract C4 (wall-clock/files-touched/findings/gate-interventions/tokens)   [research]   (Story S10)
- **Goal:** Ship one script, `dad-run-summary.ps1`, that computes S10's figures from the sources PINNED in
  `docs/DESIGN.md` C4 - every printed figure NAMING ITS PROVENANCE - so T10.2/T10.3 each make one call
  instead of improvising their own sourcing.
- **Touches:** `dad-run-summary.ps1` (new), `dad-run-summary.cmd` (new), `dad.cmd`
- **Do:**
  1. **Parameters (per C4b/C4c):**
     `[CmdletBinding()] param([string]$ProjectDir=".", [string]$SinceCommit, [datetime]$StartTime, [string]$TranscriptPath)`.
     `-SinceCommit`, `-StartTime` and `-TranscriptPath` are OPTIONAL OVERRIDES that always win - they are
     explicitly NOT `[Parameter(Mandatory)]`, because a mandatory parameter makes C4c's fallback
     unreachable. `$ErrorActionPreference = "Stop"`. Resolve `-ProjectDir` and exit 2 loudly if it does not
     exist (the convention every other kit script follows).
  2. **Scope boundary (per C4c):** `-StartTime`/`-SinceCommit` supplied -> use them, and every figure's
     provenance reads `caller-supplied`. Either absent -> fall back to `.claude\.dad-session.json`'s
     `first_seen_utc` (T10.5 writes it), and to the git HEAD as of that time for the commit range;
     provenance reads `session start`. A forgotten `-StartTime` therefore yields a LABELLED DEFAULT window,
     not a silently wrong one.
  3. **C4 INVARIANT - EVERY PRINTED FIGURE NAMES ITS PROVENANCE.** One of `source: caller-supplied`,
     `source: session start`, `source: git range`, `source: gate log`, `source: transcript`,
     `source: doc-stats -Findings`. A number without a source is a DEFECT, not a formatting preference:
     this is R23's provenance thesis applied to run cost, and it is what makes C4c's prose scope boundary
     acceptable at all.
  4. **files touched (per C4d):** the union, DEDUPLICATED BY PATH, of `git diff --name-only <since>..HEAD`
     (committed), `git diff --name-only <since>` (tracked but uncommitted) and
     `git ls-files --others --exclude-standard` (untracked) - printed SPLIT, e.g.
     `files touched: 14 (11 committed, 3 uncommitted)`. NO extension filter and NO directory filter: the
     summary is descriptive, not a gate. A committed-range-only count reports the WRONG number for exactly
     the run this kit exists to catch - R22's motivating failure (106 file edits, zero shell calls, never
     committed, 47 dirty files) would print `files touched: 0`.
  5. **findings count:** run `doc-stats.ps1 -ProjectDir <target> -Findings` and count output lines that
     start with a `[tag]` marker (the same generated-finding lines `[design]`/`[scribe]`/`[taskmap]`/
     `[ratchet]`/etc. already use) - reuse that existing output, do not add a second findings mechanism.
     Provenance: `source: doc-stats -Findings`.
  6. **gate interventions (per C3b + C4c):** call `dad-gates-log.ps1 -ProjectDir <target> -Query` (T9.1's
     helper) and window on `ts` inside `[<window start>, now]`. Report BLOCKS AND ARMED LINES SEPARATELY,
     e.g. `gate interventions: 1 block, 2 armed`. A bare count of returned lines OVER-COUNTS, because C3b
     puts `allow` heartbeats in the same file. Provenance: `source: gate log, grades/gates-log.jsonl`.
  7. **tokens (per C4a):** the figure is MEASURED-OR-NAMED, stamped per harness and per version. Until
     T10.6's measurement returns, print the FALLBACK LINE NAMING ITS REASON - never a bare "not available",
     and never a fabricated number. C4a's three worked forms:
     ```
     [run-summary] tokens: 412,300 in / 38,914 out / 1,204,880 cache read
                   (source: transcript abc123.jsonl, 214 assistant entries, Claude Code <measured version>)
     [run-summary] tokens: not available (harness=copilot-cli: no session transcript is exposed to project tooling)
     [run-summary] tokens: not available (transcript path recorded but file missing: .claude\.dad-session.json -> C:\...\abc123.jsonl)
     ```
     Do NOT print the old T10.1 line `tokens used: not available (Claude Code does not expose this to
     project tooling)` - C4a supersedes it and refutes its evidence by name.
  8. **Output shape (C4c's worked example, both boundary paths):**
     ```
     [run-summary] wall-clock: 42m 11s                              (source: caller-supplied -StartTime 2026-09-29T14:02:00Z)
     [run-summary] files touched: 14 (11 committed, 3 uncommitted)  (source: git range 77bf021..HEAD + working tree)
     [run-summary] findings: 2                                      (source: doc-stats -Findings)
     [run-summary] gate interventions: 1 block, 2 armed             (source: gate log, grades/gates-log.jsonl)
     [run-summary] tokens: not available (harness=copilot-cli: no session transcript is exposed to project tooling)
     ```
     With the baseline forgotten, exactly two things change - the window and the label, never the silence:
     ```
     [run-summary] wall-clock: 1h 06m 04s                           (source: session start, .claude\.dad-session.json first_seen_utc 2026-09-29T13:38:07Z)
     [run-summary] files touched: 19 (16 committed, 3 uncommitted)  (source: git range 4a1c9f2..HEAD + working tree, HEAD at session start)
     ```
  9. The script is READ-ONLY (C4 invariant iii): it computes and prints, writes no project state, takes no
     action, and NEVER blocks anything (invariant iv).
  10. Create `dad-run-summary.cmd` as a one-line wrapper mirroring every other kit script's `.cmd` (see
      `dad-gates-log.cmd`): `powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0dad-run-summary.ps1" %*`.
  11. Add a `dad run-summary` line to `dad.cmd`'s `:usage` block (4-space-indented, same style as the
      existing entries) - `dad.cmd`'s `:resolve` logic already auto-aliases `run-summary` to
      `run-summary.cmd` or `dad-run-summary.cmd`, so no other `dad.cmd` change is needed.
- **Acceptance:** against a fresh git-initialized sandbox fixture with a baseline commit, further commits
  touching 11 distinct files after that baseline, 3 further files left UNCOMMITTED (a mix of
  tracked-modified and untracked), a `grades\gates-log.jsonl` seeded via `dad-gates-log.ps1`'s append mode
  with 1 `block` line and 2 `allow` lines timestamped inside the window, and a `doc-stats.ps1 -Findings`
  run printing 2 finding lines: running
  `dad-run-summary.ps1 -ProjectDir <fixture> -SinceCommit <baseline> -StartTime <baseline timestamp>`
  prints `files touched: 14 (11 committed, 3 uncommitted)`, `findings: 2`,
  `gate interventions: 1 block, 2 armed`, a tokens line that NAMES ITS REASON, and a
  `(source: ...)` label on EVERY figure. Re-running with `-SinceCommit`/`-StartTime` OMITTED does not error:
  it windows from `.claude\.dad-session.json`'s `first_seen_utc` and relabels those figures
  `source: session start`.
- **Depends on:** T9.1, T10.5
- **Refs:** `docs/DESIGN.md` C4a (tokens - conditional pin, fallback names its reason), C4b (session
  discovery via `.claude\.dad-session.json`), C4c (scope boundary, optional overrides, and the
  every-figure-names-its-provenance INVARIANT plus both worked output blocks), C4d (files touched:
  committed + uncommitted, reported split); C3b (why gate interventions must separate `block` from
  `allow`); C3e (the `-Query` contract this calls); S10 (AC1: tokens/wall-clock/files-touched/findings
  computed, not narrated; AC2: gate-interventions figure pulled from S9's log).
- **Context:** READ `docs/DESIGN.md` `### C4` DIRECTLY (C4a-C4d) before writing this script and do NOT
  re-derive any of it. An earlier draft of this task pinned its own sourcing in its own body - a mandatory
  `-SinceCommit`/`-StartTime`, a committed-range-only files-touched definition, a bare count of gate-log
  lines, and a verbatim "Claude Code does not expose this to project tooling" tokens line - and C4
  SUPERSEDES all three of those pins by name. In particular, that tokens line justified itself by grepping
  this kit's own `.ps1` files, which proves THE KIT does not read token data, a different claim from THE
  DATA IS ABSENT; `dad-guard.ps1:63` documents that the Stop payload carries `transcript_path` and
  `dad-guard.ps1:76-77` already OPENS it. `publish-run.ps1` remains the mechanism for a committed run
  receipt; this script is console output only (C4's Out of scope).

### [x] T10.2 - Wire dad-run-summary.ps1 into /build's end-of-scope   [research]   (Story S10)
- **Goal:** `global\commands\build.md`'s "## End of scope" step actually captures a scope-start baseline
  and calls T10.1's `dad-run-summary.ps1`, relaying its output, instead of a `/build` run ending with no
  computed summary at all.
- **Touches:** `global\commands\build.md`
- **Do:**
  1. Near `build.md`'s existing "Gate 3 - PROVE THE SHELL WORKS" step (where the orchestrator first
     confirms the shell works via `dad doc-stats`), add a short instruction for the orchestrator to record
     this scope's baseline BEFORE any unit work starts: the current git ref (`git rev-parse HEAD` inside
     the target project) and the current time, held for the rest of the scope as `$sinceCommit`/
     `$startTime`. This is prose instruction text (the orchestrator IS the one running shell commands in
     this loop), not a script change.
  2. In the existing "## End of scope" section, AFTER "Run CLAUDE.md's build command once more and report
     the result" and BEFORE "spawn librarian-agent (AUDIT)", add a step instructing the orchestrator to run
     `dad run-summary -ProjectDir <project> -SinceCommit <the baseline captured in step 1> -StartTime <the
     baseline time captured in step 1>` and relay its 5-line output verbatim as part of the end-of-scope
     report.
  3. Small, targeted insertion into the existing step text, not a rewrite of `build.md`.
- **Acceptance:** `global\commands\build.md` instructs capturing a git-ref + timestamp baseline at scope
  start, and its "## End of scope" section instructs running `dad run-summary` with that baseline and
  relaying its output, positioned between the build re-run and the librarian-agent spawn (S10 AC1, AC3 -
  the summary is generated without a human having to watch and tally anything by hand).
- **Depends on:** T10.1
- **Refs:** `docs/DESIGN.md` C4c - which reviewed this exact prose path and APPROVED it unchanged: "The
  orchestrator prose of T10.2 (`/build` captures a git ref + timestamp baseline at Gate 3) and T10.3
  (`/audit` captures one at audit start) stands as drafted." What makes the prose path safe is its
  composition with C4b: if the orchestrator forgets the baseline, T10.1 falls back to
  `.claude\.dad-session.json`'s `first_seen_utc` and LABELS the window `source: session start`, so a
  forgotten baseline is a labelled default, not a silently wrong number. S10 (AC1: "at the end of a
  `/build` scope ... a summary is generated"); S9 (indirectly, via T10.1's use of the gate log).
- **Context:** `build.md`'s current "## End of scope" text (read directly) is: "Run CLAUDE.md's build
  command once more and report the result, then spawn **librarian-agent** (AUDIT) and route approved fixes
  to their owners." - this task inserts the `dad run-summary` step into that existing sequence, it does not
  restructure the rest of `/build`'s loop.

### [x] T10.3 - Wire dad-run-summary.ps1 into /audit's full-audit run   [research]   (Story S10)
- **Goal:** `global\commands\audit.md`'s full-audit path actually captures a baseline and calls T10.1's
  `dad-run-summary.ps1`, relaying its output, so a full `/audit` also produces the computed summary S10
  requires, not just a `/build` scope.
- **Touches:** `global\commands\audit.md`
- **Do:**
  1. Near `audit.md`'s existing first step ("FIRST, before spawning anything ... `dad doc-stats
     -Findings`"), add an instruction for the orchestrator to capture this audit's own baseline: the
     current git ref (`git rev-parse HEAD` inside the target project) and current time, held as
     `$sinceCommit`/`$startTime` for the rest of the run. Note explicitly that unlike `/build`'s single
     scope, a full `/audit` has no natural "start of work" commit range, so the baseline here is simply
     "now" at audit-start - the resulting files-touched/gate-interventions figures reflect only whatever
     happens DURING this audit run (routing fixes to owner agents), not prior history, and the summary
     should say so.
  2. AFTER the existing "THEN update the dashboard: `dad doc-stats -UpdateStatus`" step, add a step
     instructing the orchestrator to run `dad run-summary -ProjectDir <project> -SinceCommit <the baseline
     captured in step 1> -StartTime <the baseline time captured in step 1>` and relay its 5-line output
     verbatim as part of the audit's findings report.
  3. Small, targeted insertion into the existing step text, not a rewrite of `audit.md`.
- **Acceptance:** `global\commands\audit.md` instructs capturing a git-ref + timestamp baseline at
  audit-start, and instructs running `dad run-summary` with that baseline (right after the
  `doc-stats -UpdateStatus` step) and relaying its output (S10 AC1, AC3).
- **Depends on:** T10.1
- **Refs:** `docs/DESIGN.md` C4c - which reviewed this exact prose path and APPROVED it unchanged ("NO
  marker file and NO `-Start` mode ... `/audit` captures one at audit start - stands as drafted"), made
  safe by composition with C4b's `.claude\.dad-session.json` fallback and C4c's provenance labelling.
  S10 (AC1: "... or a full `/audit`, a summary is generated"); S9 (indirectly, via T10.1's use of the gate
  log).
- **Context:** `audit.md`'s current early steps (read directly) run `dad doc-stats -Findings` first, then
  later `dad doc-stats -UpdateStatus` to refresh `docs/STATUS.md`'s Snapshot block - this task's baseline
  capture goes at the very start (before either), and the `dad run-summary` call goes right after the
  `-UpdateStatus` step, before the librarian-agent spawn.

### [x] T10.4 - test-kit.ps1 Test-Case: dad-run-summary.ps1 computes correctly + build.md/audit.md reference it   (Story S10)
- **Goal:** The full validation gate mechanically proves T10.1's script computes its four real figures
  correctly against a fixture, and that both `build.md` and `audit.md` actually reference it (not merely
  that the file exists), covering S10's AC1-AC3 end to end.
- **Touches:** `test-kit.ps1`
- **Do:**
  1. Build a small git-initialized sandbox fixture (never a real project, per the R35 sandboxing
     convention already followed by this file's other fixture tests): a baseline commit, then further
     commits touching a known number of distinct files, PLUS a known number of files left UNCOMMITTED (a
     mix of tracked-modified and untracked - C4d counts all three sets); a `grades\gates-log.jsonl` seeded
     via `dad-gates-log.ps1`'s own append mode with a known number of `block` lines AND a known number of
     `allow` lines timestamped inside the test's `-StartTime`..now window; and a
     `docs/STORIES.md`/`docs/TASKS.md` pair that produces a known, non-zero `doc-stats.ps1 -Findings` line
     count.
  2. Run `dad-run-summary.ps1 -ProjectDir <fixture> -SinceCommit <baseline> -StartTime <baseline
     timestamp>` and assert: `files touched` equals the DEDUPLICATED UNION of the committed and uncommitted
     sets and is printed SPLIT as `N (C committed, U uncommitted)` (C4d); `gate interventions` reports the
     block and allow counts SEPARATELY (C3b puts `allow` heartbeats in the same file, so a single total
     over-counts); `findings` equals the known findings count; the tokens line NAMES ITS REASON rather than
     being a bare "not available" (C4a); and EVERY printed figure carries a `(source: ...)` label drawn
     from C4c's fixed set (`caller-supplied` / `session start` / `git range` / `gate log` / `transcript` /
     `doc-stats -Findings`) - C4's invariant (i).
  3. Add a second run of the same fixture with `-SinceCommit`/`-StartTime` OMITTED and a seeded
     `.claude\.dad-session.json` (T10.5's format), asserting the script does NOT error, windows from
     `first_seen_utc`, and relabels those figures `source: session start` (C4b/C4c). This is the case that
     would fail outright if either parameter were still `[Parameter(Mandatory)]`.
  4. Add C4d's regression case explicitly: a fixture with files changed but NOTHING committed since the
     baseline must print `files touched: N (0 committed, N uncommitted)`, never `files touched: 0`. This is
     R22's motivating failure - 106 edits, zero commits, 47 dirty files - and a committed-range-only
     definition reports the worst possible answer for it.
  5. Add a static presence check (grep, not behavioral) that `global\commands\build.md` contains
     `run-summary` in its "## End of scope" section and `global\commands\audit.md` contains `run-summary`
     near its dashboard-update step - confirming T10.2/T10.3's wiring text actually landed, the same
     presence-check pattern T7.3 already uses for prompt-text insertions.
- **Acceptance:** `test-kit.ps1` contains this new `Test-Case`; running the full validation gate
  (`test-kit.ps1`) prints `0 failed`, with this case's fixture assertions (including the split
  files-touched figure, the split block/allow gate figure, the provenance label on every line, and the
  no-baseline fallback run) and both grep checks passing.
- **Depends on:** T10.1, T10.2, T10.3
- **Refs:** `docs/DESIGN.md` C4d (files touched: committed + uncommitted, reported split, and the R22
  worked example this task's step 4 turns into a regression case), C4c (the provenance invariant and the
  labelled session-start fallback), C4a (the tokens line must name its reason), C3b (why the gate figure
  splits block from allow); S10 (AC1, AC2, AC3).
- **Context:** READ `docs/DESIGN.md` C4c and C4d directly for the exact output shapes asserted here. An
  earlier draft of this task asserted `files touched` "equals the known distinct-file count" against a
  committed-range-only definition, seeded `.claude\dad-gates-log.jsonl`, and required T10.1's superseded
  verbatim tokens line - all three drifted with C4 and are corrected above. `test-kit.ps1`'s existing
  `[integrity]`/`[scribe]`/`[ratchet]` fixture `Test-Case`s and T9.4's own gate-log coverage are the
  structural pattern to mirror (sandbox fixture -> run the script -> assert on output) - reuse that shape
  rather than inventing a new fixture style.

### [x] T10.6 - MEASURE token usage in the session transcript, both backends, and stamp the version (C4a)   [research]   (Story S10)
- **Goal:** Resolve C4a's CONDITIONAL pin by MEASUREMENT: determine whether a Claude Code session
  transcript actually carries usable input / output / cache token counts, on BOTH backends, and either wire
  the measured figure into `dad-run-summary.ps1` with its source and version stamp, or record the named
  reason the fallback line is permanent.
- **Touches:** `dad-run-summary.ps1`, `test-kit.ps1`
- **Do:**
  1. Measure against BOTH backends and do not generalise one from the other (C4a fact ii): **R1 (local
     Ollama)** and **R34(b) (cloud)**. Whether an Ollama-proxied response populates a usage field at all is
     itself unmeasured.
  2. Record, for each backend: the EXACT transcript path measured (the one
     `.claude\.dad-session.json`'s `transcript_path` points at - T10.5 writes it, and `dad-guard.ps1:63`
     documents that the Stop payload carries it), the FIELD NAMES actually found in the JSONL entries, and
     a `claude --version` stamp. Record it in C2b's measured-table style.
  3. If tokens ARE present: implement the measured branch in `dad-run-summary.ps1` - stream the transcript,
     sum input / output / cache tokens over entries at or after the window start, and print the number WITH
     its source and the version it was measured against, per C4a's first worked form:
     `[run-summary] tokens: 412,300 in / 38,914 out / 1,204,880 cache read (source: transcript abc123.jsonl, 214 assistant entries, Claude Code <measured version>)`.
     Hold the measured version in ONE named constant in the script.
  4. If tokens are NOT present, or the transcript is missing, or the harness is not Claude Code: keep the
     fallback line and make it NAME THE REASON (C4a's second and third worked forms). Copilot CLI (R37) has
     no Claude Code session transcript at all, so on that harness the fallback is the CORRECT and PERMANENT
     answer, not a gap.
  5. Add a `test-kit.ps1` assertion tying the script's stamped version constant to the version recorded in
     `docs/DESIGN.md` C4a - the same doc-and-code-cannot-drift device C2f already pinned for the harness
     version. If the measurement changes the contract text, that is a `/design` edit, not a silent code
     change.
- **Acceptance:** a measured table exists covering both backends (R1 local, R34b cloud) with the exact
  transcript path, the field names found, and a `claude --version` stamp; `dad-run-summary.ps1` prints
  either a measured tokens figure naming its source and version, or a fallback line naming its reason -
  never a bare "not available" and never a fabricated number; and `test-kit.ps1` contains a case that FAILS
  if the script's stamped version constant and the version recorded in C4a diverge. The full validation
  gate prints `0 failed`.
- **Depends on:** T10.1, T10.5
- **Refs:** `docs/DESIGN.md` C4a (the conditional pin, both worked branches, the two facts the pin carries
  regardless of outcome, and "The measurement task carries: both backends, the exact transcript path
  measured, the field names found, and a `test-kit.ps1` assertion tying the stamped version constant in the
  script to the version recorded in this contract" - this task IS that sentence); C4b (where the transcript
  path comes from); C2f (the doc-and-code-cannot-drift device being reused); R1 / R34(b) (the two
  backends); R37 (why Copilot CLI's fallback is permanent).
- **Context:** READ `docs/DESIGN.md` C4a directly. Its central point, which this task must not undo: an
  earlier draft pinned "not available (Claude Code does not expose this to project tooling)" on the
  strength of grepping this kit's own `.ps1` files - evidence that THE KIT does not read token data, which
  is a different claim from THE DATA IS ABSENT. Direct evidence points the other way: `dad-guard.ps1:63`
  documents `transcript_path` on the Stop payload and `dad-guard.ps1:76-77` already OPENS that file. R24
  forbids accepting an assertion a script can settle - so settle it.

