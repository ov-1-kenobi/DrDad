# Technical Design Document - DrDad (Design Research Document, Agentic Development)

Status: LOCKED
Security review: NOT-REQUIRED (FOUNDATIONAL and permanent, not a per-release waiver - the kit handles NO security: it authenticates no one and stores, reads or brokers no credential; at most it passes a harness's or tool's own auth through untouched. See ## Out of scope "Handling security". A dev CLI that runs on the user's own machine in every mode; no user data stored, no exposed service; the kit stores and reads no credentials - a harness's login is its own, including R34's cloud/hybrid Anthropic key, and the Local path (R1; R37's BYOK to local Ollama) needs no account at all, so the kit itself never asks for one. Re-confirmed 2026-09-29 against doc-stats' auth-keyword WARN: the hits are LLM token counts - R38c/C4a, harness session ids - C3b/C4b, the harness's own login and dummy local-Ollama auth token, and the secret scanner's detection patterns; none is this kit authenticating anyone)
Security waiver confirmed: 2026-12-18 (human; auth-keyword hits: 200)
<!-- This describes the kit AS IT SHOULD WORK; implement/maintain it via /spec or /build.
     Flip to DRAFT (and use /design or /proto) only to change the design itself. -->

## Goal
A working implementation of the loop-engineering shape - a spec before code, a verifier that checks real
correctness, and context that persists across sessions - enforced by DETERMINISTIC gates the model cannot skip.
The thesis is "never accept an assertion a script can settle". It runs the real Claude Code agentic loop on
Windows, with a single C# MCP server for document RAG, per-project corpora, a design/proto/spec/build mode
system, and one-command model switching. **Cloud is the DEFAULT backend** (R34); **Local** (Ollama on the user's
own NVIDIA GPU, no network) is kept as a RESILIENCE mode for one real case - a disconnected afternoon where
output is still wanted, e.g. feeding datasheets to the local corpus RAG for a simple SoC/IC wiring plan, or a
small Unity3D prototype from a one-page game design document; **Hybrid** is the cloud loop plus the GPU as a
drudge co-processor. Every command, agent, and gate is identical across all three. Local-only was the naive
starting point and is not a pursuit. *(Reworded 2026-10-06, Story S28: this section used to say the loop runs
"fully offline" and that offline is "the DEFAULT and the thesis".)*

## Requirements
- [x] R1: (**Local mode**, the resilience backend - R34b; Cloud is the default, R34a, amended 2026-10-06.)
      Point Claude Code at local Ollama via `settings.json` `env` (`ANTHROPIC_BASE_URL=http://localhost:11434`,
      dummy `ANTHROPIC_AUTH_TOKEN`, `ANTHROPIC_MODEL`) to skip the login screen, plus offline flags
      (telemetry/autoupdater off). apiKeyHelper is deliberately NOT set - having both caused a per-session
      Claude Code auth warning; the token alone suffices (apikey.cmd kept only as a fallback).
      Amended 2026-10-01 from S16 / T16.1 (Claude Code 2.1.285, measured 2026-09-30): an unknown `-cc` model
      id is a WARNING (`[claude-code:unrecognized_model]`), not a rejection - local runs succeed. Precedence:
      the USER `settings.json` `env.ANTHROPIC_MODEL` OVERRIDES a process-level `ANTHROPIC_MODEL` (and a project
      `.claude/settings.json` env beats the user one), so a kit probe that must reach a specific local model
      passes `--model <-cc name>` and never relies on the process env var. Detail and the probe rule: C4a.
- [x] R34: **Three backend modes, one loop - and the GPU is never idle.** Amended 2026-10-06 (Stories S28/S29,
      human decision): **Cloud is the DEFAULT**, and the modes are ordered Cloud, Local, Hybrid. They share every
      command, agent, and gate - only where the AGENT LOOP runs changes. The installer's mode rules (which flag
      selects which mode, what a no-flag run does, what a re-run keeps) are pinned in contract C6; C6 is
      DECIDED and IMPLEMENTED (Story S29, v0.59.0: `install-mode.ps1` resolves the mode, a no-flag install is
      Cloud on a machine with nothing to keep, and the end-to-end install test runs in a sandbox).
      (a) **Cloud** (`install.ps1 -Cloud`, and no flag per C6): the `ANTHROPIC_BASE_URL` redirect is DROPPED, so
          Claude Code uses its normal Anthropic auth; aliases resolve to each model's `cloud` id in `models.json`
          (dev/coder/oss/gemma -> Sonnet, fast -> Haiku, quality -> Opus). The ABSENCE of the base-URL is the
          mode tell - `use-model` and `dad-doctor` read it back; no marker file. **The GPU is NOT idle in cloud
          mode:** `local-tools` reaches Ollama independent of the agent loop, so semantic RAG and
          `describe_image` still run on it - and cloud install VERIFIES the embed/vision models are pulled, so a
          literal-scan degrade is LOUD, not silent.
      (b) **Local** (`install.ps1 -Local` per C6): R1 - Claude Code -> Ollama; the whole
          loop on the GPU, no network. A RESILIENCE mode, not the goal: it exists for a disconnected afternoon
          where output is still wanted (datasheets in, a simple SoC/IC wiring plan out; a small Unity3D
          prototype from a one-page design doc), and it is the weakest backend - a full `/design -> /build ->
          close` has not completed on a local model without human repair.
      (c) **Hybrid** (`install.ps1 -Hybrid`): the cloud agent loop of (a) PLUS the GPU offered to the cloud
          model as a drudge co-processor. `install` sets `LOCALTOOLS_HYBRID=1` in `settings.json` env (the
          single mode tell; cleared on a cloud/local re-install), which registers ONE extra MCP tool,
          `local_generate`: the cloud model delegates BOUNDED, low-stakes generation to the local model (an
          implementation guess it will review, synthetic test data, boilerplate). Its output is a DRAFT the
          cloud model verifies, prefixed `[LOCAL DRAFT - verify before use]`; never banked or shipped raw, and
          never used for reasoning that must be right or anything a test cannot check.
      Division of labor: **cloud = the brain; the local GPU = senses (embeddings, vision) and drudge-work.**
      The fence is DETERMINISTIC, not prose (the R-thesis): `local_generate` is a SEPARATE tool type
      (`HybridTools`) registered ONLY when `Rag.HybridEnabled` is true - `Program.cs` uses explicit
      `WithTools<T>()`, not assembly scanning - so in local/cloud mode the tool does not exist in the advertised
      list at all, and a model cannot be handed a job the mode exists to keep on the cloud brain.
      `dad-doctor` reports the mode, and in hybrid it sets the flag and PROBES the running server to confirm
      `local_generate` is actually exposed (not merely that the marker is set), warning if it leaks into a
      non-hybrid install. Draft model defaults to `models.json`'s default (`devstral`); override with
      `LOCALTOOLS_DRAFT_MODEL`. Which local model server answers the Local loop and `local_generate` -
      Ollama, as described here, or Basalt - is R67's choice (R67 (c), (g)); Ollama wherever none is selected.
- [x] R2: One C# MCP server (`local-tools`, stdio, `net8.0` + `RollForward=LatestMajor`) exposing
      `index_datasheets`, `search_datasheets`, `list_datasheets`, `ingest_url`, `web_search`,
      `describe_image` (local vision model via Ollama, default `gemma3:4b`, override `LOCALTOOLS_VISION_MODEL`),
      `detect_objects` (ONNX detector, `LOCALTOOLS_DETECT_MODEL`), `transcribe_audio` (Whisper via uv). Embeddings via
      Ollama `nomic-embed-text`; vectors in `<docs>\.index\chunks.json`; brute-force cosine; `.index` excluded from the corpus.
- [x] R3: Per-project corpora - each project's `.mcp.json` sets `LOCALTOOLS_DOCS_DIR` to its own `docs\`.
- [x] R4: Staleness handling - opt-in `LOCALTOOLS_AUTO_REINDEX=1` (re-index at search when docs changed) and a
      `--reindex <docsDir>` CLI mode (+ `reindex.cmd`) for one-offs/scheduling.
- [x] R5: Modes as global slash commands: `/design` (design-first, no code), `/proto` (build-as-you-go; amended 2026-11-24 (human), S49: before a pass that changed code finishes it runs one build-test-commit check through `dad proto-check`, and when the thing prototyped has a command line its options step asks about the conventions - `--help`, exit codes, stdout/stderr, argument style),
      `/spec` (implement a LOCKED doc), `/build` (orchestrate the agent team), `/assets` (Unity art list),
      `/scaffold` (stack-agnostic init), `/stories` (manage STORIES.md), `/taskmap` (shard STORIES.md into
      a task map), `/tidy` (code hygiene + project/dependency integrity), `/diagram` (Mermaid architecture
      view of DESIGN.md -> docs/ARCHITECTURE.md), `/audit` (cross-doc audit + routed fixes; `recover
      <file>` = git triage for a mangled file), `/document` (brownfield reverse-engineer into a DRAFT design,
      R26), `/research` (build the cited evidence corpus before design, ONLINE, R23), `/retro` (propose
      convention changes from grade trends, R27), `/assess` (grounded existing-codebase assessment ->
      `docs/ASSESSMENT.md`, `codebase-analyst`), `/corpus` (build/refresh one persistent cited knowledge
      corpus from its `CORPUS.md` directive, `corpus-agent`), `/grade` (backfill one unit's grade card,
      `grade-agent`).
- [x] R6: Agent team installed globally: `requirements-agent`, `architect-agent`, `taskmap-agent`, `dev-agent`,
      `grade-agent`, `qa-agent`, `doc-researcher`, `hygiene-agent`, `scribe-agent`, `librarian-agent` (read-only cross-doc
      auditor: schema/traceability/state-consistency/grade-card presence; findings tagged by owner and
      routed by the orchestrator; git RECOVER triage), `research-agent` (evidence corpus with provenance,
      ONLINE, R23), `ui-agent` (implements a visible surface, gated on behaviour/accessibility not looks,
      R25), `survey-agent` (read-only brownfield reverse-engineer, R26), `security-agent` (pins current
      framework/security guidance into the design doc, ONLINE, R31), `deploy-agent` (pins current
      CI/CD, release and deployment guidance for the chosen stack into the design doc's `## Release decisions`,
      ONLINE, via `/design` step 2d, R64), `codebase-analyst` (grounded
      architecture/security/implementation assessment of an EXISTING codebase -> `docs/ASSESSMENT.md`,
      every finding cited `file:line`; via `/assess`), `corpus-agent` (builds/refreshes one persistent
      knowledge corpus from its `CORPUS.md` directive, cited sources only; via `/corpus`), `playtest-agent`
      (for an EXPERIENCE project, turns a just-built interactive unit into a concrete playtest protocol -
      cannot score fun, hands the verdict to the human; amended 2026-11-26 (human), R55 and C9: it also
      serves a `[feel]` unit in ANY project kind, general or experience), `ux-agent` (reviews a
      just-built visible surface for usability against `docs/STYLE.md`, returns prioritized fixes for `ui-agent` - does not edit, hands
      taste to the human). `scribe-agent` manages STORIES.md (expand
      epics into stories, normalize, migrate); `taskmap-agent` shards STORIES.md into `docs/TASKS.md` (a
      dependency-ordered map of bite-sized tasks, reindexed) for tight-context runs; `grade-agent` grades each story's implementation into a running
      report card (`grades/<id>_GRADE.md`) and emits tagged suggestions; `hygiene-agent` applies the
      `[mechanical]` ones (standards/lint + project-file & dependency integrity). `/build` order: per TASK
      dev -> qa -> `close-unit.ps1`; per STORY grade -> hygiene (see R18).
      Amended 2026-12-07 (human), change roster-and-epic-checks.
- [x] R7: **Layered docs + stack-agnostic scaffold + EARLY architecture.** `/scaffold <general|experience>`
      (`new-project.ps1`) lays down CLAUDE.md + .mcp.json + `docs/` AND creates the design doc - `DESIGN.md`
      (general) or `TEDD.md` (experience) - as `Status: DRAFT` (NO stack chosen). The design is split by
      lifecycle: **DESIGN.md/TEDD.md** (contract: requirements, epics, stack - owned by `/design`, the only
      lockable doc), **STORIES.md** (story backlog - `/stories`), **TASKS.md** (task map - `/taskmap`).
      `/design` decides the stack FIRST (crib from `templates/<stack>`: dotnet/avalonia/python/embedded/unity/
      generic). `/design` and `/proto` flip DESIGN `Status:` DRAFT<->LOCKED on confirmation; STORIES/TASKS stay
      editable while LOCKED; `/spec` and `/build` gate on DESIGN LOCKED.
      **Architecture is decided FIRST, not late** (reversed 2026-08-13). The original rule deferred the
      stack to keep options open; three graded runs showed it only deferred the blockers. CLAUDE.md has no
      Build/test command until a stack exists, so `/build` Gate 1 refuses and `close-unit` can verify
      nothing; the contracts are stack-flavoured anyway (they name real library types); and library API
      docs cannot be ingested before the libraries are known - which is how one project shipped 16 compile
      errors from guessed Magick.NET calls. `/scaffold` stays stack-agnostic (it is deterministic and
      model-free); `/design` step 2 picks the stack, fills CLAUDE.md from the profile fragment, and ingests
      the library docs BEFORE requirements, epics and contracts are written.
- [x] R23: **RESEARCH mode - build the evidence corpus first, with provenance** (`/research` +
      `research-agent`, ONLINE; everything downstream stays offline). Research runs BEFORE `/design`: a
      deliverable is deliberately NOT required yet, because the contracts layer is deliverable-agnostic -
      pin the DATA contracts from what you found and whatever gets built on top (site, report, form) comes
      later. The problem this has to solve is not finding things, it is PROVENANCE: a corpus without it is
      the same failure as code without a build, where six weeks later the design doc says "the market grew
      14%" and nobody can tell a statistics office from a content farm. So: captured sources live in
      `docs/sources/` named `S<nnn>-<slug>`, every one gets a row in `docs/SOURCES.md` (id, tier, fetched,
      title, url) plus a line saying which question it answers, and design-doc claims cite `[Snnn]`.
      **`source-stats.ps1` is the gate** - FAILs on a citation with no ledger row or a row whose file is
      missing; WARNs on untiered, uncited, unrecorded or stale sources. It verifies TRACEABILITY, NOT
      TRUTH: a perfectly-cited wrong number is still wrong. **Tiering is the human's call** (primary /
      secondary / unknown) - `research-agent` must always write `unknown`, because source quality is the
      one judgement nothing downstream can recover from if a model gets it wrong. One writer per doc holds:
      research-agent owns `docs/sources/` + `SOURCES.md` and never touches the design doc; `doc-researcher`
      stays OFFLINE and reads the corpus rather than building it. Sources are committed and indexed as
      PLAINTEXT, so capturing credentials or personal data is prohibited. The corpus supports **MULTIPLE
      ROOTS** - `LOCALTOOLS_DOCS_DIR` takes a `;`-separated list, the first root owns `.index\`, nested
      roots collapse so nothing is indexed twice, and a missing root degrades the corpus instead of
      breaking the server (`local-tools --corpus` shows what would be indexed, per root, with no Ollama
      needed). Unsettled questions stay under `## Open questions` in SOURCES.md - "we could not establish
      X" is a finding; guessing X is a defect.
- [x] R8: One-command installer (`install.ps1` / `install.cmd`) that detects its own location, builds the model
      `-cc` variants + the C# server, installs commands/agents/`settings.json` with paths auto-fixed
      (JSON parse/serialize, idempotent, move-safe), and tunes Ollama.
      Amended 2026-11-24 (human), S52: the product is named DrDad in everything a user sees - banners, gate
      messages, the commit identity `DrDad <drdad@local>`, the managed `~/.bashrc` block, the pre-commit hook
      header and the dev-path placeholder `C:\Projects\Claude\MCP\DrDad`. Markers and placeholders written
      under the old name are recognised and replaced, never stacked or refused. The command stays `dad`.
- [x] R9: Model switching (`use-model.ps1`/`.cmd`, `use-fast`/`use-quality.cmd`) editing `ANTHROPIC_MODEL`; aliases
      `oss`=gpt-oss-20b-cc, `dev`=devstral-cc (default), `fast`=qwen3-14b-cc, `quality`=qwen3-coder-next-cc.
      Amended 2026-11-24 (human), S51: `coder`=qwen3.8-27b-cc (Qwen3.8 27B; it replaces Qwen3-Coder 30B, which
      the manifest records as retired so it can still be removed), and `quality` is the local recommendation
      for `/build`. In Cloud and Hybrid the aliases resolve to `fast`=claude-haiku-5-5, `dev` and
      `gemma`=claude-sonnet-5-5, `coder`, `oss` and `quality`=claude-opus-5-5 (amended 2026-11-27 (human):
      `quality` was claude-fable-5-2; the owner moved it to Opus 5.5 because of Fable's usage limits). The manifest
      (`models.json`, R21) is the source of truth for both lists; this line records the decision.
- [x] R10: Ollama GPU tuning (flash attention, KV-cache quant, keep-alive) via `ollama-tuning.ps1`.
- [x] R11: Optional voice loop (`voice.py` + `voice.cmd`, Python managed by uv - a standalone utility, NOT an
      MCP server): push-to-talk mic -> faster-whisper STT (GPU) -> headless `claude -p --continue` (direct
      child-process stdio; no window handles/TUI scraping) -> Windows SAPI TTS. Run from the project folder.
- [x] R12: Per-project proven-commands log: `/scaffold` creates `docs/RECIPES.md` (indexed). All sessions +
      the shell-running agents (dev/qa/hygiene) CONSULT it via `search_datasheets` before unfamiliar shell
      ops and APPEND on new successes (Command / Does / When / Gotcha / Verified), then reindex - so future
      agents look up syntax that actually worked on this machine instead of re-guessing per model. No secrets.
- [x] R13: Git safety net: `/scaffold` runs `git init` + `.gitignore` + an initial commit (with `-c`
      user fallbacks; graceful skip if git absent). `/build` and `/spec` COMMIT after every unit that
      passes qa (each passing unit = a restore point). A mangled file is RESTORED from git (librarian
      RECOVER triage -> `git checkout`), never hand-reconstructed. `/build` gates on the grade card
      existing on disk and runs an /audit pass at end of scope.
- [x] R14: Status dashboard: `/scaffold` creates `docs/STATUS.md` (indexed) - done / next ready / dated
      blockers / notes for the next session. DERIVED working memory, with two writers by section (amended 2026-11-24,
      S48): `close-unit` writes its `## Snapshot` through `doc-stats -UpdateStatus` on every close; the
      librarian-agent COMPOSES the narrative sections from TASKS/STORIES/grades (sources win on conflict)
      and the orchestrator applies them - on `/audit status`, at every AUDIT, and when `/build` stops on a
      blocker. Nobody hand-edits the Snapshot. Sessions read it first to orient.
      ONE status file: ad-hoc root STATUS/BUILD_SUMMARY/NOTES files are prohibited (CLAUDE.md + /build)
      and flagged by the librarian audit.
- [x] R24: **State findings are COMPUTED, not observed.** R14 made `docs/STATUS.md` derived; this extends
      the same rule to the audit itself. An `/audit` on a healthy project reported "DESIGN.md Status: LOCKED
      header missing" (line 5), "STORIES.md missing `<!-- Status -->` markers for S2-S6" (all 14 had them)
      and "TASKS.md has 0 tasks with `[x]`" (10 were ticked) - immediately after running `doc-stats`, which
      had printed the real numbers. Approving those "fixes" would have rewritten a correct header and
      re-ticked ticked tasks. So `doc-stats.ps1 -Findings` now GENERATES that whole category - design status,
      story Status markers and their vocabulary, roll-up disagreement in both directions, missing/stub grade
      cards, done units with no commit naming them, orphan test projects - and prints a `STATE FACTS` line
      the orchestrator passes to the librarian as ground truth it may not contradict. The librarian-agent is
      explicitly forbidden to author state findings; its remit is what no script can settle - scope
      contamination, traceability judgement, corpus health. Paired with `-Contract <Cn>`, which refutes a
      claimed-missing contract by grep (the same run called C2PA signing absent when it is that project's contract 10-b). The
      general rule, now applied three times: **never accept an assertion a script can settle** - not for
      counts (R14), not for a contract, not for document state.
- [x] R25: **UI units are gated on behaviour and accessibility, never on looks** (`ui-agent`,
      `templates/web/PROFILE.md`). There is no exit code for taste, so the parts that CAN be verified are
      the ones the agent is accountable for: the build with type errors fatal, tests that drive the thing
      like a user ("renders without crashing" passes on a blank page), an axe/pa11y run treated exactly
      like a failing unit test, and the 360px viewport. Visual judgement goes back to the human, once,
      with a specific thing to open and expect - the agent may never call a visual surface "done" on its
      own authority. Loading/empty/error states are acceptance, not polish. `/build` routes a unit with a
      visible surface here instead of dev-agent.
- [x] R26: **Brownfield adoption** (`/document` + `survey-agent`). The kit assumed greenfield; most work
      is not. `/document` reverse-engineers an EXISTING codebase into a DRAFT design doc plus a backlog of
      what REMAINS, one area per survey. The rule is DESCRIBE, NEVER INVENT: every claim cites `file:line`,
      anything taken from a name rather than logic is marked `(inferred)`, and "cannot determine X" is a
      finding rather than a gap to fill plausibly - a brownfield doc describing an idealised version of the
      code is worse than none, because every agent downstream implements against the fiction. Contracts are
      derived from `.claude\API-SURFACE.md` (real signatures out of the compiled assemblies; a build product:
      git-ignored, not indexed, test projects skipped - amended 2026-11-24, CHANGELOG 0.60.0 issue 10), which is why
      this works here at all. `survey-agent` is READ-ONLY and counts tests rather than assuming coverage
      from a csproj.
- [x] R27: **The retro loop** (`/retro` + `grade-trends.ps1`). Grade cards were per-unit islands: each
      said how ONE story went, and nothing asked what kept going wrong ACROSS units, so the same defect was
      found, written down, and found again three stories later. `grade-trends.ps1` computes the half a
      script can - grade direction (chronologically, by the dates in each card's history table, NOT by
      filename), units that needed rework, stub cards, and recurring themes; a theme in 40%+ of cards is a
      convention problem rather than bad luck. `/retro` then proposes at most THREE changes, each naming
      what it would have prevented, routed to CLAUDE.md (a convention), RECIPES.md (a proven command),
      `/design` (a missing contract) or - when no prose will stop a recurring defect - escalated as a
      request for a GATE in the kit. The human approves. Grades are read from where a card STATES them
      (`**Current grade: X**` / the history table), never by scanning prose for a capital letter: a first
      version matched "A worked example" and reported the wrong direction on a real project.
- [x] R28: **The verification surface may not SHRINK silently** (`ratchet.ps1`, enforced by `close-unit`).
      Every gate up to here asked "is X OK right now?" - and a gate of that shape is satisfied by DELETING
      X. Measured: a run set out to fix the IIIF tests, rewrote the test file to introduce a fixture, and
      15 of 16 tests did not survive the rewrite (including that project's contract-9 worked example, the level-2 conformance
      check and the byte-identical guarantee). The report read "8 passed, 3 failed" and EVERY gate went
      green - build passed, tests RAN (11 > 0), tests PASSED (8), tree clean - because none of them
      compared against what had been there before. The model was not cheating: it was asked to make the
      tests pass, deleting a red test does that, nothing forbade it, and the scoreboard applauded.
      `ratchet.ps1` records counts on each clean close and refuses the next close if any fell. It covers
      the five surfaces where the same trap was open: **tests** (delete a red test; a PowerShell suite counts too - lines that start with `Test-Case "..."` in a
      `.ps1`, and Pester's `It "..."` in `*.Tests.ps1`, outside `_tmp\`; a suite file that cannot be read is
      named and not compared for that run, never counted as zero - amended 2026-11-24, S47), **stories/tasks
      totals** (delete an undone unit and 6/14 becomes 6/9), **contracts/requirements** (nothing left to
      violate is not conformance), **sources** (deleting the ledger row silences source-stats), and
      **CLAUDE.md's `Build:` line** (without it close-unit prints "closing WITHOUT verification" and
      proceeds). Grade-card total BYTES too, so a real assessment cannot be replaced by a passing stub.
      A drop is not always wrong - an obsolete story removed on purpose is fine - so `-AcceptShrink -Reason "<who
      approved it, when, why>"` records the smaller number deliberately; a bare `-AcceptShrink`, or a reason
      shorter than ten characters, is refused, and the reason lands in the commit (`Shrink-accepted:`) and in
      the gate log (amended 2026-11-24, CHANGELOG 0.60.0 issue 3). What it must never be is silent. The ratchet FAILS OPEN on
      its own errors, for the same reason dad-guard does: a gate that fails closed on its own bugs stops
      real work and gets switched off. (The first version failed closed and broke three passing tests -
      which is exactly the evidence for the rule.)
- [x] R29: **Recovery works at the level of NAMED UNITS, not whole files** (`recover-lost.ps1`). R28
      detects a shrink; this is how you undo one. The generic shape to recognise: *a change removed far
      more than it added, the result still compiles, and nothing looks broken.* The worked example is the
      one that motivated both: a test file was rewritten to introduce a fixture and 12 of 16 tests
      vanished, while the suite went green.
      **A whole-file revert is the wrong answer** - the same change also added a working test fixture, a
      JSON-LD `@context` fix and a .NET 10 PipeWriter fix, and `git checkout` would have re-broken all
      three. So this diffs the NAMED UNITS (methods, tests, functions, types, markdown headings - by
      pattern, so it is language-agnostic) between the working tree and the ratchet's baseline commit, and
      restores only what disappeared.
      **"And sensible" is the load-bearing half.** A unit that still exists ELSEWHERE in the tree moved or
      was renamed - it is not lost, and restoring it would duplicate it. On the very first real case 3 of
      the 15 apparently-deleted tests had been relocated to another file, including that project's contract-9 worked example
      and the level-2 conformance check; a blind restore would have created duplicate `[Fact]` methods.
      Recovered content is written back COMMENTED, under a marker, with the diff command - it is a
      starting point for reconciliation, not a merge, because restored code routinely needs a using, a
      fixture or a helper that also changed. Nothing is ever restored without `-Restore`: deletion is
      sometimes correct, and a tool that silently undoes deliberate work is worse than the problem.
- [x] R30: **S1 is a WALKING skeleton, not a build skeleton.** Measured: a project reached 183 passing unit
      tests across 12 building projects with a TWENTY-LINE host and zero integration tests, having never
      once served a request. Every part worked; the thing did not exist. Its S1 was "create solution
      skeleton with warnings as errors" - build configuration - so every later story added to a pile nobody
      had assembled. The first story must now prove the system END TO END, however trivially: one request
      in, one response out, through the real layers, with an integration test against a real store. That
      makes every later story an extension of something that RUNS, and it makes `close-unit`'s test gate
      mean INTEGRATION from the first close instead of mocks. Written into the STORIES template, `/stories`,
      `scribe-agent` and `/taskmap`.
- [x] R31: **The security review is a gated header, settled before contracts and stories**
      (`security-agent`, `Security review:` in the design doc). Auth, input handling and secret management
      are the areas where a passing test suite tells you LEAST - tests go green over a subtly unsafe
      implementation - and retrofitting them after a dozen stories is how the insecure version ships. So
      the design doc carries `Security review: REQUIRED | NOT-REQUIRED (<why>) | DONE <date>` alongside
      `Status:`, computed by `doc-stats -Findings`, and **`/build` Gate 2b refuses to start while it says
      REQUIRED** (absent = WARN, so older projects are not blocked). `/design` decides it once the STACK is
      known (which is why R7 was reversed to choose the stack first) and ASKS: REQUIRED by default,
      NOT-REQUIRED with a stated reason for a POC or a local-only tool.
      **`security-agent` exists because recency is checkable and a model's memory is not.** It goes ONLINE
      for guidance under ~6 months old, records the publication date of every source, prefers the
      originating authority, and searches deprecation and advisories SEPARATELY from "how do I do X" - a
      pattern correct two years ago may now name a deprecated API or a library that has since had a CVE.
      It pins one cited line per decision into `## Security decisions`, writes no code, and may NOT flip
      the header itself - the human approves. `/design` gates the citations with
      `source-stats -StaleDays 180` rather than the default year. The most valuable thing it can return is
      "use the framework's built-in and do not build this yourself", which is the common case for auth.
- [x] R32: **A SUBAGENT IS AN UNGUARDED, UNOBSERVABLE REGION - iterative document generation stays in the
      main loop.** Three consecutive runs died inside a subagent and nowhere else: `taskmap-agent` made 920
      identical `dir ... 2>nul` calls; `scribe-agent` made 947 calls and never wrote STORIES.md; then
      `scribe-agent` made **1023 identical `Search **/STORIES.md` calls** and burned hours. Eleven graded
      runs in the main loop produced zero loops. The cause is not model quality, it is that NOTHING inside a
      subagent is governed:
      (a) the `PreToolUse` hook does not fire for a subagent's tool calls - the 1023-call run was the ideal
          case for the loop guard (identical, consecutive, non-shell, matcher set to EVERY tool) and not one
          call was blocked, which settles a question two releases had left open;
      (b) the `tools:` frontmatter does not restrain it either - it looped on `Glob`, which `scribe-agent`
          does not list, and an earlier run had it invoking `Bash`, which it also does not list;
      (c) the subagent transcript cannot reliably be exported, so the run cannot even be reviewed.
      The first fix for this was too blunt - it banned delegation from `/stories` and `/taskmap` outright.
      The data refutes that: bounded spawns SUCCEED. `taskmap-agent(S1.2-S1.5)` finished in **5** calls and
      `(S2.1-S2.8)` in **9**. What fails is ONE agent asked to manage the WHOLE job. So the rule is
      **one agent per unit** - one epic, one story - each with a clean context, with the orchestrator
      regaining control and running `doc-stats -Findings` between them, plus a RETRY LIMIT of one so an
      orchestrator that re-spawns forever cannot become the same loop one level up.
      Since nothing can interrupt a spawn, the remaining win is DETECTION, not prevention: `dad watch`
      (R33) makes the silence loud in minutes instead of hours, because a spiral writes nothing.
      The rule generalises: **a step that needs a gate cannot run where the gates do not reach - so keep
      each delegated step small enough that its failure is cheap, and verify the moment it returns.**
- [ ] R15: Project upgrade path: `upgrade-project.ps1`/`.cmd` retrofits an EXISTING project to the current
      kit deterministically - adds missing `docs/STATUS.md`/`RECIPES.md`, git safety net if absent, and
      refreshes CLAUDE.md's kit-owned sections (Modes/Design doc/Proven recipes/Secrets/Web / grounding/
      Hybrid/Working agreement) by header-prefix splice while preserving user sections (Stack/Build/test/
      Placeholder/Human-in-loop). Run after kit updates; a stale project CLAUDE.md makes local models improvise.
      Amended 2026-11-24 (human), S50: when the project's CLAUDE.md has no `Human-gate WIP limit` line the
      upgrade adds `- Human-gate WIP limit: 10` (R46a); a line that is already there - a number, or `off` to
      decline - is never changed.
      A refresh never discards a line SILENTLY (S68): before a kit-owned section is replaced, every
      non-blank line of the project's section that is not in the template's section (compared trimmed,
      line endings ignored) is project-local content. The upgrade prints a WARN per such section naming
      it and quoting those lines, says that project rules belong under a heading the kit does not own,
      and writes the full discarded text to `_tmp\upgrade-discarded-<yyyymmdd-hhmmss>.md` (path printed)
      BEFORE the replacement. The replacement itself is unchanged - the kit section wins; nothing is
      merged or kept in place. A project with nothing to discard gets no WARN and no file; a failure to
      write the copy is a WARN, never fatal.
      Amended 2026-12-03 (human), change upgrade-discard-notice.
      A file the upgrade creates fresh follows the project's `.gitattributes` `eol` (S27), read in a small
      subset: the patterns `*`, the exact file name and `*.<ext>`; `eol=lf` and `eol=crlf` only; the last
      line that applies wins; directory patterns, negation and macros are ignored; no such line means LF.
      Recorded 2026-12-05 (human), as built (T27.1).
- [x] R21: **Model manifest + doctor** (closing the install / model-management gaps versus other local dev
      frameworks). `models.json` is the SINGLE SOURCE OF TRUTH - alias, `-cc` variant name, base tag, role,
      approx VRAM, autoPull, default, plus `numCtx` and the embed/vision/smallFast support models.
      `sync-models.ps1` GENERATES each Modelfile and builds the variants (`-Report` / `-All` / `-Only`),
      replacing six hand-written `.Modelfile` files and six copy-pasted install blocks; `use-model.ps1`,
      `install.ps1` and `uninstall.ps1 -Full` all read the manifest, so adding a model is one JSON entry.
      `dad-doctor.ps1` is a read-only readiness check (prereqs, GPU, Ollama server + every declared model,
      tuning env vars, the built server's live MCP tool list, the global install's settings/commands/agents,
      and with `-ProjectDir` a project's CLAUDE.md sections / .mcp.json wiring / index / git / hook) that
      prints the fix command for every non-OK line and exits non-zero only on FAILs. Named `dad-doctor`
      rather than `/doctor` because Claude Code already owns that command.
- [x] R19: **The kit tests itself.** `test-kit.ps1` (+ `.cmd`, + `.github/workflows/kit-ci.yml` on
      windows-latest) is THE validation gate, replacing the hand-run checklist in CLAUDE.md. Runs with no
      Ollama/GPU/network. Beyond build/JSON/PS-parse/ASCII it asserts the drift classes that actually bit
      us: uninstall lists vs real command/agent files (both directions), agent frontmatter `name` ==
      filename, every `*-agent` referenced by a command exists, every agent-spawning command names the
      **Task tool**, plus fixture tests for `new-project` (both kinds), `upgrade-project` (refresh +
      preserve + idempotent), and `close-unit` (tick, roll-up timing, idempotency, commit, loud failure).
      Convention: fix a bug here -> add a `Test-Case` for it.
- [x] R20: **Secret hygiene.** `scan-secrets.ps1` (patterns for AWS/GitHub/Slack/Google/Anthropic/OpenAI
      keys, Azure storage + client secrets, PEM keys, JWTs, and password/token literals, with
      placeholder suppression and an `DAD-ALLOW-SECRET` escape) reports **file:line + pattern + a SHA
      fingerprint and NEVER the value**. `install-hooks.ps1` wires it as each project's `pre-commit` hook
      (scaffold + upgrade do this automatically), because keeping a credential out of git history is the
      control that matters. `.gitignore` covers `.env*`, `*.pem/pfx/key`, `secrets/`,
      `appsettings.*.local.json`. A kit-owned `## Secrets` section in the project CLAUDE.md (propagates via
      `upgrade-project`) forbids credentials in `docs/` - everything there becomes PLAINTEXT in
      `.index/chunks.json` - requires referencing secrets BY NAME, points at platform-native auth (AWS SSO
      profiles/IAM roles, `az login` + DefaultAzureCredential/Managed Identity, Credential Manager/DPAPI),
      and tells the agent to STOP and report rather than echo anything that looks real.
- [x] R22: **A gate the model cannot skip** (`dad-guard.ps1`, wired by `install.ps1` as a Claude Code
      **Stop hook** in `settings.json`). Measured failure: a 7,115-line `/build` made 106 file edits and
      ZERO shell calls - no build, no test, no `close-unit`, no commit - then reasoned in prose about
      whether its own tests would pass, and left 47 dirty files. Every gate up to R21 was MODEL-INVOKED,
      and a gate the model chooses to invoke is prose with a filename. The harness runs a Stop hook at end
      of turn regardless of what the model decided, so the check lives there: uncommitted files with CODE
      extensions (docs/, grades/, .claude/, bin/obj excluded) and no `.claude/.dad-verified` stamp newer
      than the newest edit -> the stop is BLOCKED with the three ways out (run `close-unit`, run the real
      build/test, or `dad-guard.cmd -Ack`). `close-unit.ps1` writes the stamp on a clean close, so a
      properly closed unit clears it automatically. Deliberately a NAG WITH TEETH, not a wall: the harness
      sets `stop_hook_active` on the retry and the guard allows that pass, so it can never deadlock a
      session - what it guarantees is that the failure is LOUD instead of discovered in a transcript days
      later. FAILS OPEN on anything unexpected (not a DrDad project, no git, docs-only edits, its own
      errors); a guard that blocks on its own bugs is worse than the problem. Supporting gates from the
      same run: `/build` STOPS on a DRAFT design instead of silently degrading to PROTO (R7 always said it
      gates on LOCKED) and proves the shell works by running `doc-stats.ps1` before its first edit;
      `dad-doctor` checks the hook is wired, that `dotnet`/`git` are permitted, and flags a project whose
      `.claude/settings.local.json` has accreted one-off `Bash(...)` approvals (the fingerprint of a
      session that spent its time answering permission prompts and then stopped using the shell);
      `grade-agent` has a ~25-call search budget and may not repeat a query, after one invocation burned
      1015+ identical searches.
- [x] R18: **Loop cost discipline** (measured: 5-8 subagent spawns and 20-40+ min per task made the gates
      get skipped). Three cuts: (a) mechanical close-out is a SCRIPT - `close-unit.ps1` ticks the task, rolls
      the parent story up only when ALL its tasks are `[x]`, reindexes, commits, and VERIFIES, exiting
      non-zero if any step did not happen (deterministic beats a prose checklist); (b) when `docs/TASKS.md`
      exists the orchestrator reads the next ready task ITSELF - no requirements-agent spawn, since the
      planner already sharded it (requirements-agent now serves only the no-map and PROTO paths);
      (c) grade + hygiene run at the STORY boundary, not per task - cheaper AND more likely to actually
      happen, and `grades/` collapses from one card per task to one per story. Net: 2 spawns per task.
- [x] R17: **Sensor layer** (non-text input -> text, so it flows through the normal RAG/context path; the
      chat model stays resident while sensors are ephemeral and small):
      (a) multimodal corpus - images in `docs/` are captioned (`LOCALTOOLS_CAPTION_IMAGES`, default on) and
      audio transcribed (`LOCALTOOLS_TRANSCRIBE_AUDIO`, default off) at index time, with derived text cached
      in `.index/derived/` keyed by mtime+size so each file is processed once; failures are never cached and
      never abort the index;
      (b) `detect_objects` - ONNX Runtime (CPU) + SkiaSharp letterbox preprocessing + per-class NMS,
      model-agnostic via `LOCALTOOLS_DETECT_MODEL` (YOLOv8/v11 `[1,4+nc,anchors]` and YOLOv5 `[1,anchors,5+nc]`
      layouts), returning labels + confidence + source-pixel boxes; inert with a helpful message when unset;
      (c) `transcribe_audio` - Whisper via a `uv`-run `transcribe.py` helper (a subprocess utility, NOT an
      MCP server - the one-C#-server rule holds).
- [x] R16: Contract layer (the anti-improvisation altitude between epics and stories): `architect-agent`
      (via `/design` step 4, retrofit `/design contracts`) hunts UNDERSPECIFIED contracts ("two devs would
      implement it differently"), forces human-approved decisions, and pins each - Decision / Format /
      Invariants / WORKED EXAMPLE - into DESIGN's `## Contracts`. Gates: /design won't offer LOCK with
      unpinned load-bearing contracts; taskmap-agent refuses to shard tasks needing an unpinned contract;
      dev-agent STOPs instead of inventing formats/semantics; qa-agent turns each contract's worked example
      into the first unit test; grade-agent treats contract divergence as [dev]-critical; librarian audits
      contract coverage. Run this one step on the strongest model (Next/cloud); build offline after.
- [x] R35: **Self-verification is SANDBOXED against real machine state; irreversible actions wait for
      explicit consent.** A dogfood `/audit` + `/design` run on this kit's own S1 (`uninstall.ps1`) chose to
      verify an unticked acceptance box for real instead of trusting the hand-tick, and ran the script
      against a fake `~/.claude` via `-ClaudeDir` - which surfaced a real bug: the PATH/DAD_HOME/`~/.bashrc`
      cleanup was NOT scoped by `-ClaudeDir` at all, so every "sandboxed" run (including the existing
      `test-kit.ps1` suite) was silently mutating the REAL machine's environment. Separately, the same run
      declined to execute `-Full` live (`ollama rm` on real installed models, unsetting real env vars)
      without asking first, substituting a code-review-only verification. Two rules generalize from this,
      binding on `dev-agent`/`qa-agent`/`close-unit` and any command/agent that scripts
      install/uninstall/teardown/state-mutating behavior:
      (a) verifying an acceptance criterion that WOULD touch real installed state (registry/env vars/PATH,
      `~/.claude`, installed models, files outside the project) runs against an isolated, parameterized
      target - a temp dir, a `-ClaudeDir`-style override - never the live system, and that isolation is
      checked to actually cover every code path the real run touches, not just the happy-path ones a test
      exercises;
      (b) an action that is IRREVERSIBLE or reaches outside the project (deleting installed models,
      unsetting real env vars, removing real files, force-pushing, etc.) requires the human's EXPLICIT
      confirmation before it runs live - code-review-only verification is an acceptable substitute for the
      live run when the human declines, and the story/grade card records which one happened and why.
- [x] R36: **Planning cost is priced and ratcheted, not unlimited.** Measured (ModelTest bake-off,
      `docs/ASSESSMENT.md` Failure B): Opus spent its ENTIRE session budget growing scope from 0 to 28
      stories / 35 tasks sharded (5 of 28 stories reached `/taskmap`, each `taskmap-agent` spawn burning
      78k-110k tokens) before writing a single line of code - 1 commit (the scaffold), 0 `.cs` files, 0
      tasks done. The scope growth WAS human-approved (Opus's own `DESIGN.md` recorded "the v1 scope then
      grew by four features") - the failure is that the COST of saying yes was invisible at the moment of
      the ask. R30's walking-skeleton rule (the first STORY must run end-to-end) does not cover this: R30
      orders what S1 must contain; nothing caps how far `/stories`/`/taskmap` may shard AHEAD of S1 ever
      closing. R32's one-agent-per-unit rule does not cover it either - it stops a subagent from LOOPING
      inside one spawn, not the AGGREGATE cost of many legitimately-bounded spawns sharding a plan too big
      to have been approved at that size. Two mechanisms, run as one loop - SCOPE -> PRICE -> ASK ->
      WALK/WARN -> BUILD -> ANALYZE -> repeat:
      (a) **Ask-time scope pricing.** When `/design` or `/stories` grows scope (a new epic, or stories
      added beyond what the last `/stories` pass already priced), the acting agent states the delta in
      story/task-count terms BEFORE the human approves it, and asks explicitly: build now, or keep
      scoping? The human's yes is to a NUMBER, not a blank check.
      (b) **Walking-skeleton ratchet.** `doc-stats -Findings` computes planning mass against PROVEN
      footprint (stories/tasks actually DONE, both already tracked) and WARNs when the gap crosses a
      pinned threshold - the same generated-not-authored pattern as every other finding here, e.g. R24's
      `[integrity]`/`[taskmap]` findings.
      Exact thresholds, the pricing message shape, and worked examples (using this bake-off's real numbers)
      are pinned in `## Contracts` below by `architect-agent` - this requirement records the WHAT and the
      loop shape, not the formula.

- [x] R37: **A second HARNESS, not a fourth backend mode - the gates travel, the guard scripts do not fork.**
      R34's three modes vary WHERE THE MODEL RUNS. This varies WHICH AGENT HARNESS ENFORCES THE GATES, which
      is a different axis: R22's Stop guard and R32's loop guard are only worth anything if the harness the
      human actually drives will run them. Claude Code stays the DEFAULT and the reference harness (R1, R22);
      a second harness is OPT-IN and ADDITIVE - `install.ps1 -CopilotCli` leaves the Claude Code wiring
      untouched and additionally wires the SAME guard scripts into GitHub Copilot CLI, so one machine runs both.
      (a) **One guard, many harnesses.** `dad-guard.ps1` and `dad-loopguard.ps1` stay SINGLE-SOURCE: they keep
      all project detection, git diffing, repeat-counting and fail-open policy. Per-harness difference is
      confined to (i) a hooks file in that harness's own format and (ii) a thin ADAPTER where - and only
      where - the harness's block contract differs. Forking a guard per harness is forbidden: two copies of
      a gate drift, and the drifted one fails silently, which is the exact failure R22 exists to prevent.
      (b) **Copilot CLI is a PILOT, and the Local resilience mode must stay reachable under it.** Copilot CLI
      defaults to a GitHub account billed in AI Credits. It stays in scope as an UNVERIFIED pilot (measured once,
      against one version - C2f), not a supported target, and because it has a first-class BYOK escape -
      `COPILOT_PROVIDER_BASE_URL` pointed at Ollama's OpenAI-compatible endpoint, where GitHub authentication is
      documented as not required - verified against this kit's own local models with the hooks still firing, so
      the Local resilience mode (R34b) still works under it. A candidate harness with no such path is not
      rejected on the old offline thesis (retired 2026-10-06, S28); it is judged on whether its hooks can be
      MEASURED (R37c).
      (c) **Harness contracts are MEASURED, never assumed - because a mismatch fails SILENTLY.** A hook that is
      misnamed, wrongly cased, in the wrong location, or that signals a block in a shape the harness does not
      honor produces NO error: the gate simply never fires and the run looks clean. That is R22's original
      failure mode wearing a new hat. So a harness is only supported once its event names, config location,
      payload shape and block contract are measured against the real binary and pinned in `## Contracts`
      with the evidence and a dated version, and each load-bearing fact carries a `test-kit.ps1` case. Vendor
      documentation is a starting hypothesis here, not a source of truth.
      (d) **Subagent tool-call interception is a REQUIREMENT of a harness, not a bonus.** R32's one-agent-per-unit
      rule and the loop guard both depend on seeing a SUBAGENT's OWN tool calls, not merely that a subagent
      started and stopped. Lifecycle visibility without per-tool-call interception cannot carry these gates,
      so it disqualifies a harness rather than earning it partial support. **Admission test - what counts as
      proof:** before a harness may be wired, it must pass the MARKER TEST - a NAMED custom subagent (not the
      harness's built-in general-purpose agent, which on Copilot CLI emits no lifecycle events at all) issues a
      unique string no other session issues, and that string must be observed ARRIVING in the harness's
      pre-tool-use payload. Lifecycle events alone do not pass. The RESULT is pinned in `## Contracts` with the
      marker used, per R37(c) - C2d is the worked instance. "Someone reported that it works" is not proof; that
      second-hand degradation is exactly what R37(c) exists to stop.
      (e) **Teardown symmetry.** Whatever a harness target installs, `uninstall.ps1` removes, scoped so it is
      testable against a sandbox rather than the real machine. A hook left pointing at a deleted kit folder
      fires on every turn and fails - the same reason the Claude Code hook teardown already exists.

- [x] R38: **A gate that cannot be shown to have FIRED is not a gate - gate activity leaves EVIDENCE.**
      R22, R28 and R32 each establish that a gate EXISTS; nothing in the kit proves one ever INTERCEPTED
      anything. That is this project's own thesis - never accept an assertion a script can settle - left
      unapplied one level up: the gates themselves are currently trusted by assertion. The failure is not
      hypothetical, it is R37(c)'s: a hook that is misnamed, wrongly cased or in the wrong location produces
      NO error, so the gate silently never fires and the run looks clean. Three mechanisms, each producing a
      COMPUTED artifact rather than console output a human reads once:
      (a) **Active proof, not file-existence.** A standalone command provokes a known violation against each
          real gate on a target project and confirms that gate actually intercepts it. Asserting "the hook
          file is present" tests the wrong thing; only a provoked violation distinguishes a wired gate from
          a dead one. (`dad gates-smoke`, shipped.)
      (b) **A durable, queryable record.** Every block a gate produces - the loop guard, `dad-guard`'s
          Stop hook, the ratchet's shrink refusal, a `close-unit` refusal - appends ONE structured,
          machine-readable line instead of printing to the console and vanishing, alongside the `allow`
          heartbeat lines C3b pins so that an empty block history is distinguishable from an unwired gate
          (WARN findings are not gate decisions and are not logged). Ephemeral
          output cannot be mined: R27's `/retro` parses PROSE today precisely because no data exists, and a
          model comparison counts gate interventions by a human watching and noting them by hand.
      (c) **Run cost is computed, not narrated.** The end of a `/build` scope or a full `/audit` emits a
          short summary - tokens, wall-clock, files touched, findings, and gate interventions drawn from
          (b). R24 made project STATE computed rather than observed; this extends the identical rule to what
          a RUN cost, which is today an after-the-fact human narration - and it is the real-numbers source
          R36's pricing loop needs in order to price scope against anything but an estimate.
      Amended 2026-12-03 (human), change tick-built-requirements.

- [ ] R39: **Copilot CLI PARITY - the DrDad loop, not only its two gates, runs under the second harness -
      MEASURED before it is promised.** R37 admitted Copilot CLI for exactly two things: the Stop guard and
      the loop guard. That is scope, not a defect, but it leaves the harness half-supported: under Copilot
      today the `local-tools` MCP server is not reachable (`copilot mcp list` shows only the built-in GitHub
      server, although Copilot's own help documents a workspace `.mcp.json` source), the kit's slash commands
      and `*-agent` subagents install to `%USERPROFILE%\.claude\` only, and the gate log (R38b) and its
      proofs are written and tested against the Claude Code hook payload alone. Parity means one project can
      be driven from either harness through the SAME docs, scripts and gates.
      (a) **Measure first, promise second (R37c applies unchanged).** No parity story may be written against a
          Copilot behaviour that is not pinned in `## Contracts` with the binary version and the evidence.
          The FIRST story is a measurement spike whose output is a new contract (C5): (i) why Copilot's
          workspace `.mcp.json` does not surface `local-tools` (schema, trust prompt, key names) and what
          configuration does, at user or workspace level; (ii) where Copilot loads custom agents and skills
          from, in what format, and whether the kit's `global\agents\*.md` and `global\commands\*.md` can be
          served to it without a second hand-maintained copy; (iii) whether the real PreToolUse and Stop
          payloads carry `cwd` and `session_id` (T9.5 measured Claude Code only) - the R38b writers skip
          logging on an empty `cwd`, so an unmeasured answer here means a log that looks clean and is dead.
      (b) **No fork (R37a extends).** Whatever parity ships is generated from, or points at, the Claude-side
          single source - agents, commands, guards, the gate log. A second hand-edited copy of an agent or a
          command drifts, and the drifted one fails silently.
      (c) **Explicit, additive and reversible.** It rides the existing `install.ps1 -CopilotCli` opt-in,
          leaves the Claude Code wiring untouched, and `uninstall.ps1` removes everything it adds, testable
          against a sandbox (R37e). A per-project MCP entry must not put a machine path into a committed
          file: the dev-path placeholder rule and its move-safety test still hold.
      (d) **An honest boundary.** Anything the measurement shows Copilot cannot do (for example, no
          equivalent of an orchestrating slash command) is recorded in `## Out of scope` with the evidence,
          not papered over. Partial parity that says so beats claimed parity that fails silently.
      (e) **Same pilot posture (R37b).** Nothing here may require a GitHub account beyond what R37b already
          accepts: the BYOK-to-Ollama path stays the route that needs none.

- [x] R40: **Every install run REPORTS the harness versions against the latest release and ASKS before it
      moves them - a newer harness is a MEASURED-AGAINST-drift event, never a silent one.** Today
      `install.ps1` step 3 runs `npm install -g @anthropic-ai/claude-code` on EVERY run: it already pulls
      whatever is latest, without reporting what changed and without asking. That is how a Claude Code newer
      than the one this kit's contracts were measured against reaches a machine unannounced - and the kit has
      already been bitten: on Claude Code 2.1.285 a headless local run failed and was first read as that
      version rejecting the kit's `-cc` model ids ("isn't described by this version's model catalog").
      CORRECTED 2026-10-01 by S16 / T16.1: that text is only a WARNING; the failure was settings precedence
      (R1, C4a). Either way, "latest" changed how the Local path (R1) behaves - the resilience mode -
      while every gate still reported green. The user's aim is the
      opposite of stale - access to the latest models and features on each run - so the rule is: latest is
      the DEFAULT OFFER, and it is taken knowingly.
      (a) **Check and report, every run.** For Claude Code, and for GitHub Copilot CLI whenever `copilot` is
          on PATH, print installed version, latest published version (from the package registry, offline-safe:
          an unreachable registry prints `latest: unknown (registry unreachable)` and never fails the
          install), and the version each contract was last MEASURED against (`$CopilotMeasuredVersion` for
          C2; the C4a stamps for Claude Code). Copilot CLI is NEVER installed as a side effect of a default
          install: `-CopilotCli` stays the explicit opt-in (R37); with `copilot` absent and no `-CopilotCli`
          the Copilot section prints one skipped line and does nothing.
      (b) **Ask before updating.** When installed < latest, the installer says so and asks; declining leaves
          the machine untouched and the install continues. `-Yes` (non-interactive) is an explicit consent
          flag, never the default. The unconditional `npm install -g` in step 3 is REPLACED by this: with no
          Claude Code installed the installer still offers the install (a first-time install is the one case
          it is unasked-for-safe), but an existing install is not overwritten without the question.
      (c) **Drift is loud, never blocking (extends R37/C2f).** When the version in use is NEWER than the one
          the contracts were measured against, setup and `dad-doctor` warn and NAME which measurements need
          re-checking for that harness: hook events and payload (C2, T9.5), usage/transcript fields (C4a),
          and the local model catalog (a `-cc` model must still resolve). Nothing blocks and no gate
          weakens - a warning is the honest state until someone re-measures.
      (d) **Verified after a move, with a way back.** After the installer updates a harness it runs a cheap
          smoke check (the kit's own `dad gates-smoke` for the guards, and for Claude Code that a local -cc
          model (the `fast` alias) still resolves - "resolves" is defined in C4a's S16 amendment; amended
          2026-10-01, OPEN-4(a), from "the configured local model alias") and, on failure, prints the previous version and the
          exact command to return to it. It never auto-rolls-back, and it never lowers any security setting
          to make a check pass (R35).
      (e) **Contract text follows the versions.** A version stamp in `install.ps1` and the matching stamp in
          `## Contracts` cannot drift apart (the C2f/C4a device); re-measuring a newer harness is a `/design`
          step (unlock, amend the measured table and stamp, re-lock), not a silent code edit.
      Worked example (a run where Claude Code is behind and Copilot CLI is current):
      ```
      [harness] claude-code   installed 2.1.285   latest 2.1.301   measured against 2.1.285
      [harness]   update available - update now? [y/N]
      [harness] copilot-cli   installed 1.0.89    latest 1.0.89    measured against 1.0.89   (current)
      ```
      Declining `N` leaves 2.1.285 in place and the install continues; answering `y` updates, then prints
      `[harness] claude-code now 2.1.301 (newer than measured 2.1.285) - re-check: hooks/payload (C2, T9.5),
      usage fields (C4a), local model catalog` and runs the smoke check.
      Amended 2026-12-03 (human), change tick-built-requirements.
- [x] R41: **A generated project commits nothing machine-specific, and build products stay out of `docs\`
      and out of git.** Its `.mcp.json` names the kit through `${DAD_HOME}` and the docs dir relatively; the
      pre-commit hook (v2) finds the kit through `DAD_HOME` at commit time, falls back to the installing
      kit, and says "kit not found" when neither resolves; the API surface is written to
      `.claude\API-SURFACE.md`; `new-project` creates `grades\gates-log.jsonl` before the initial commit;
      `upgrade-project` converts an older project on each point. (S38; CHANGELOG 0.60.0 issues 1, 10, 15.)
- [x] R42: **close-unit is the only writer of close state, and a refusal cannot be walked around.**
      `dad-status-guard.ps1` refuses a story heading that became DONE outside close-unit - in the
      pre-commit hook and at the start of every close-unit run; `DAD_ALLOW_STATUS_EDIT=1` is the human
      override, and each refusal is logged (C3). A close whose commit does not land rolls back its tick,
      stamp, STATUS, RECIPES rows, evidence file and archive. A story that rolled up owes its story-level
      close (`close-unit -Id <story> -RequireGrade`) before a task of another story may close, and that
      close always leaves a `<story>:` commit; a re-run that would stage only gate-log lines makes no
      commit. (S39, S48; CHANGELOG 0.60.0 issues 2, 14. The `-AcceptShrink` reason is R28.)
- [x] R43: **The dashboard, the scratch folder and the shell's privilege report themselves.** Every close
      that changes the bookkeeping regenerates the Snapshot of `docs/STATUS.md` (R14); `doc-stats
      -Findings` reports `[status]` for wrong counts, a template dashboard on a project with work done, or
      a narrative ten or more closes old. A story close sweeps `_tmp\` files older than one hour and never
      a file git tracks, whatever form the project path arrives in - an 8.3 short path included (S47).
      `close-unit` and `dad doctor` WARN when the shell is elevated and never block; `dad doctor` names
      broad permission allow-rules and `-PrunePermissions` removes them only on a human's yes at a console.
      (S40, S46, S47; CHANGELOG 0.60.0 issues 4, 18, 16; 0.61.0 issue 16.)
- [x] R44: **Tests are checked at every task close, and the two test-writing agents do not duplicate each
      other.** An optional `- Fast test: <command>` line in a project's CLAUDE.md is run on every task
      close; failure or zero tests refuses the close; the full `Test:` suite still runs at a story close.
      qa-agent lists the existing tests first and adds only uncovered acceptance criteria or contract
      examples; dev-agent and qa-agent share one fixtures folder. (S41; CHANGELOG 0.60.0 issue 12, 0.61.0
      issue 13 - prompts only, no script check, by the owner's choice.)
- [x] R45: **A grade rests on facts the grader cannot fake, and a suggestion that keeps recurring becomes
      a decision.** At roll-up close-unit writes `grades\<story>_EVIDENCE.md` (test result, closes blocked
      for failing tests, findings naming the story, a grade cap); `-RequireGrade` rejects a card that does
      not quote its Evidence line or grades above the cap. `grade-trends` lists suggestions recurring on
      three or more cards; close-unit WARNs with them at every roll-up and refuses the next roll-up when
      five stories have closed since the last recorded retro and something recurs; `grade-trends
      -RecordRetro` releases it. (S42; CHANGELOG 0.61.0 issues 5, 6. Extends R27.)
      Every `file:line` a card cites must resolve (S18): the path relative to the project root, else a
      unique file of that name under the project (`.git`, `_tmp`, `bin`, `obj` and `node_modules`
      excluded); the largest number of an `a-b` range is at most the file's line count. Recorded
      2026-12-05 (human), as built (T18.1).
- [x] R46: **Scope and work in progress are bounded by rules the human owns.** (a) `- Human-gate WIP
      limit: N` in a project's CLAUDE.md: over it (more stories waiting on a human gate than N; at
      exactly N a new story still starts - recorded 2026-12-05 (human), as built), close-unit refuses the first task of a new story and
      `doc-stats -HumanGates` prints the open gates; no line, or a line without a number such as `off`,
      means no limit. New projects start at 3; an upgrade adds 10 when the line is absent (R15). (b) A new
      epic quotes the Goal clause it serves (`- Serves: "..."`); an epic outside the Goal needs a dated
      human amendment or goes to `## Deferred`; `doc-stats` checks the quote. (c) One task per story is
      tagged `[e2e]` and runs the real entry point; where `grades\e2e-exempt.txt` exists, close-unit
      refuses to roll up a story without one. A task only a human can do is tagged `[human]`.
      (S43, S50; CHANGELOG 0.61.0 issues 7, 8, 9. Extends R36.)
- [x] R47: **The working documents stay small, and a source's tier says who set it.** The story-level
      close moves the bodies of the story's ticked tasks to `docs\archive\TASKS-<story>.md` (headings and
      counts stay; `dad archive-tasks -AllDone [-DryRun]` catches up an old project); `local-tools` does
      not index `docs\archive\`. security-agent edits a decision in place and moves the old wording to
      `docs/archive/SECURITY-history.md`. `dad source-tier <ids> primary|secondary` asks a human at the
      console and stamps `human <date>`; `source-stats` fails an unstamped tier and `-LockCheck` blocks
      locking a design that cites unknown or unstamped sources. (S44; CHANGELOG 0.61.0 issues 11, 17.
      Extends R23.)
- [x] R48: **A reindex costs in proportion to what changed.** `IndexAsync` reuses the stored vector of
      every chunk whose text is unchanged and returns at once when nothing changed; vectors are float32 in
      `.index\vectors.bin`, `chunks.json` holds text only, `index.meta` names the embedding model, and the
      server keeps the parsed index in memory until the files change; an index written by an older kit is
      read as it is and converted without re-embedding. Measured on the reviewed corpus: 279 MB -> 112 MB,
      reindex after one tick 136 s -> 1.3 s, one shell search 4.6 s -> 0.4 s. (S45; CHANGELOG 0.61.0.
      Extends R3, R4.)
- [x] R49: **A LOCKED design is changed through a proposal, not by unlocking it to think.**
      `/change <summary>` writes `docs/changes/<name>/proposal.md` in the format of C7 - why, the delta to
      requirements and contracts, the impact - and touches nothing else: the design stays LOCKED, STORIES
      and TASKS are not edited, `/build` goes on. `<name>` is lowercase kebab-case (lower-case letters,
      digits, single hyphens; the pattern is in C7) [S005]: the model picks it - two to four words from
      the summary - and states it before writing, and when `docs/changes/<name>/` already exists `/change` writes nothing and stops; an
      existing proposal is never overwritten or merged into. A delta is one of three operations on a
      STABLE id (`R<n>`, `C<n>`, `C<n><letter>`): ADDED (a new id; `/change` suggests the next free one,
      and any free id is valid - R50), MODIFIED (the COMPLETE new text of the item, never a diff
      [S002][S003][S010]) and REMOVED (with a Reason and a Migration [S002][S006]). There is no RENAMED:
      OpenSpec needs one because it identifies a requirement by its heading text [S003]; here the id is the
      identity and a new title is a MODIFIED. The Goal, the security decisions, the epics and the solution
      architecture are outside a proposal's reach; they still go through `/design`. The kit points at
      `/change` in five more places: `/design` run on a LOCKED design names it before it offers to unlock;
      the CLAUDE.md of the kit repository itself (not a template for new projects; those are separate)
      names it in the mode list and beside "never edit DESIGN prose when LOCKED"; the gap text of `/spec`
      and `/build` names it; EVERY template `templates\*\CLAUDE.md` that carries its own mode list names
      it in that list, so a new project of any kind starts with the line, and a template without a mode
      list is left alone; and `upgrade-project` adds the `/change` line to the mode list of an EXISTING
      project's CLAUDE.md. Modelled on OpenSpec's
      change folders and delta specs [S001][S007]; where it departs is stated in R51. (Decided by the owner
      2026-11-25; review of 2026-11-24, recommendation 2.)
      Amended 2026-11-26 (human), S53-S57: the owner's answers 3, 10, 11, 26 and 28 on R49-R52 and C7 (the
      17 open questions and the 11 that followed) - what "the next free one" means, how the name is
      settled and that it is lower case, the places that point at `/change`, and which CLAUDE.md is the
      kit's own - and point 6 of the six task-map points decided the same day - every template with its
      own mode list gets the `/change` line - are the text above.
      Amended 2026-12-03 (human), change tick-built-requirements.
- [x] R50: **What a change touches is computed, not recalled.** `dad change-impact <name>` validates the
      proposal and writes its Impact block. It refuses a `<name>` that is not lowercase kebab-case (C7)
      before any file is read. Valid means: every MODIFIED and REMOVED id exists in the
      design and is not a tombstone (a MODIFIED would bring a removed id back; the fault names the id);
      every ADDED id is free - not in use and not a tombstone; it need not be the next free one,
      and no lettered id under a tombstoned `C<n>` is ever free; an ADDED `C<n><letter>` has a parent
      `C<n>` that exists and is not a tombstone; MODIFIED and ADDED carry the item's full text, and that
      text begins with the item line of its OWN id - the requirement bullet or the contract heading of
      the id the operation names, never another's (the fault names the id); REMOVED
      carries a Reason and a Migration; no id appears in two operations (OpenSpec's validator makes the
      same class of check [S004]); and the proposal does not name both a contract and one of its own
      sub-contracts (the fault names both ids). The Impact block lists every story whose heading cites an
      affected id and every task whose `Refs:` line does, split into DONE and open; DONE work is listed
      "to review"; an ADDED id that no story heading cites is listed "no story covers it"; an id is cited
      only as a whole word, and the block's exact forms are in C7. For each MODIFIED and REMOVED id that has no
      `Base:` line it records a `Base:` hash of the text the proposal was written against (C7). A `Base:`
      line that is already there is never rewritten: when it no longer matches the design the proposal is
      STALE, the line is KEPT and the id is named. A rebase is the author's deliberate act (re-read the
      item, rewrite the proposal's text, delete the old `Base:` line so that the next run writes a new
      one), and there is no switch for it. It exits 1 on an invalid or a stale proposal, and then it
      writes NOTHING: the proposal is byte-identical and the faults go to the console. It is read-only on the
      design, STORIES and TASKS; the proposal file is the only thing it ever writes; and it works in a
      project that is not a git repository.
      Amended 2026-11-26 (human), S53-S57: the owner's answers 2, 3, 4, 8, 9c, 10b, 17b and 26 on R49-R52
      and C7 (the 17 open questions and the 11 that followed) - a stale `Base:` is kept, the two contract
      validity rules, the lower-case name check, nothing written on a fault - and points 1 and 2 of the
      six task-map points decided the same day - which ADDED ids are listed "no story covers it", the
      whole-word match, a text that must begin with the item line of its own id, a tombstone that is
      neither modified nor removed - are the text above.
      Amended 2026-12-03 (human), change tick-built-requirements.
- [x] R51: **Only the owner applies a change, and the apply is all or nothing.** `dad change-apply <name>`
      validates first and asks last. Every refusal that does not depend on the answer comes BEFORE the
      console check and the question, so a caller whose input is not a console is still told why a proposal
      cannot be applied, and the owner is only asked about a proposal that can be. It refuses, changing
      nothing: when `<name>` is not lowercase kebab-case (C7; before any file is read); when the
      project is not a git repository (there is no `-NoCommit`); when the design's `Status:` is not LOCKED
      (a DRAFT design is edited through `/design`, and the message says so); when the proposal is invalid
      (R50); when a
      MODIFIED or REMOVED operation has no `Base:` line (the message names the id and says to run
      `dad change-impact <name>` first); when a `Base:` hash no longer matches the design; when an ADDED
      id has been taken; when the archive folder `docs/changes/archive/<YYYY-MM-DD>-<name>/` already
      exists; or when the design file has uncommitted changes. Only then does it refuse when its input is
      not a console, as `dad source-tier` does (R47), so a model cannot approve its own change - no flag
      and no environment variable reaches the yes path - and only then does it show what will change and
      ask at the console. On yes it does seven things in this order. It WRITES THE DESIGN: it unlocks it,
      applies every operation, stamps each changed item once, `Amended <date> (human), change <name>`, and
      keeps a REMOVED id as a one-line tombstone (an id is never reused, and the ratchet's requirement
      count does not drop - R28). It runs the LOCK CHECK, `source-stats -LockCheck`. It RE-LOCKS - the
      design's `Status:` line is then byte-identical to the line before the apply, with no new stamp. It
      rewrites the PROPOSAL's `Status:` to `APPLIED <date> (human)`. It MOVES the folder to
      `docs/changes/archive/<YYYY-MM-DD>-<name>/` [S011]. It REINDEXES, after the move, so that the index
      holds the amended design and not the applied proposal. And it makes ONE commit with the subject
      `change <name>: <ids>` (C7), with the kit identity `DrDad <drdad@local>`, as every scripted commit
      is made (R8). It ends by
      printing `/change follow-up <name>` as the next step (R52). Any failure on the way puts
      the design and the folder back (the undo of R42). Three deliberate departures from OpenSpec: it
      records no base version, so a MODIFIED overwrites text another change altered since [S010]; it
      writes no trace of the change on the requirement it changed [S010][S011]; and its default workflow
      has an agent edit the specs by hand under instructions that disagree with each other on whether a
      partial MODIFIED is allowed [S013], where its command-line archive is transactional [S011][S012].
      Here the merge is a script, a stale base is a refusal, and the changed item names its change.
      Amended 2026-11-26 (human), S53-S57: the owner's answers 1, 4, 5, 10b, 13, 15, 16, 17a, 21, 23 and
      26 on R49-R52 and C7 (the 17 open questions and the 11 that followed) - refusals before the question,
      the added refusals, the lower-case name check, the full order after yes, the unchanged `Status:`
      line, the commit's subject and its kit identity - and point 3 of the six task-map points decided
      the same day - a design that is not LOCKED is refused - are the text above.
      Amended 2026-12-03 (human), change tick-built-requirements.
- [x] R52: **An applied change becomes work, and an unapplied one stays visible.** After the apply,
      `/change follow-up <name>` - the line `dad change-apply` prints as the next step - hands the Impact
      list to `/stories` and `/taskmap`: every ADDED id gets a story, and every DONE story on the
      "to review" list is DECIDED in one of exactly two ways, the only two shapes `doc-stats` recognises:
      a task of that story whose `Refs:` line contains `change <name>` (the rework) - the line is read in
      TASKS.md AND in `docs/archive/TASKS-S<n>.md` of that story, so a rework task whose body has been
      archived still counts and the finding stays quiet - or a line
      `- <YYYY-MM-DD> S<n>: no rework - <why>` in the `## Follow-up` section of the archived proposal,
      after the Impact block's end marker (C7). For each DONE story on the list `/change follow-up <name>`
      asks the owner "rework task, or no rework and why"; for a "no rework" it writes that line with the
      owner's reason, never one of its own, and it makes one commit with the subject
      `change <name>: follow-up` and the kit identity; the owner may also add the line by hand.
      `doc-stats -Findings` reports `[change]` on four
      conditions: a proposal that names an id the design does not have; one whose `Base:` is stale; one
      that was applied with "to review" items still undecided; and one that was applied and has an ADDED
      id that no story heading cites - each of these last two findings names `/change follow-up <name>`.
      `close-unit` WARNS - it does not refuse - when the unit it closes cites an id that an active
      proposal modifies or removes; a STORY close cites by its heading, a TASK close by its `Refs:` line
      or by its parent story's heading (the owner's choice, 2026-11-25: a proposal is not yet
      the contract, and a refusal would let anyone who can write a proposal stall `/build`).
      Amended 2026-11-26 (human), S53-S57: the owner's answers 12, 13, 14, 24 and 27 on R49-R52 and C7
      (the 17 open questions and the 11 that followed) - what "decided" is, the fourth `[change]`
      condition, `/change follow-up <name>` and who writes the follow-up line, the two findings that name
      it, and what "cites" means at a task close - and point 5 of the six task-map points decided the
      same day - the recogniser reads the archived task bodies too - are the text above.
      Amended 2026-12-03 (human), change tick-built-requirements.
- [ ] R53: **The motion of a UI is chosen by a person, in STYLE.md; the design does not pin it.**
      `templates/_common/docs/STYLE.md` gains a `## Motion` section: the kind of motion, on a line
      `- Kind: <text>` (for example
      "parallax conveyor", "slow sway with fade swaps", "static"), how speed, blur, size, opacity and haze
      vary with depth, what "rotation" or "cycling" looks like on screen, how a new item enters and an
      old one leaves, the reduced-motion behaviour, and one worked example in plain words that a person
      can picture. `/design` step 2c proposes two or three motion directions alongside the palette - a
      one-line rationale each, and a recommendation - and WAITS for the owner's pick, exactly as it does
      for the visual direction; with the chosen direction it proposes the `Motion check minimum` line
      that `dad motion-check` reads (C8). A static UI gets the line `- Kind: no motion`; the `Kind`
      line is what tells `dad motion-check` whether STYLE.md declares motion (C8). `/proto` records a
      dated motion decision in STYLE.md, not in DESIGN, and offers a `dad motion-check` look (R56) before
      it ends. STYLE.md stays editable while DESIGN is LOCKED, so the owner retunes motion without an
      unlock. The reason is a bake-off of the same brief built three ways: the run without the kit
      drifted every photo across the screen, its speed tied to its depth (far 5 px/s, near 17 px/s),
      and both kit runs built fixed slots (a 4 x 3 grid; 18 hard-coded positions) with a 10-30 px or
      +/-12 px sway over 24-55 s and a fade swap every 6 s, because `/proto` had recorded "12 slots, 6 s
      rotation" and the design had pinned it; the person judged only the first one's motion correct.
      (Decided by the owner 2026-11-26; incident measured 2026-11-24.)
- [ ] R54: **Contracts pin behaviour and invariants, never feel.** `architect-agent` pins what must
      hold - for example "every stored photo is shown within N cycles", "reduced motion stops movement
      but keeps photos visible", "a new upload appears within 1 s" - and does NOT pin animation formulas,
      easing, exact timings or layout coordinates unless the owner asks for that explicitly. Those belong
      in STYLE.md `## Motion` (R53), as tunable values with the picture they produce. "The owner asks
      explicitly" is a line IN the contract, `- Feel pinned by the owner <YYYY-MM-DD>: <what was asked>`,
      which architect-agent writes only with the owner's own words.
      `doc-stats -Findings` reports `[feel]` when a contract contains animation parameters - keyframes,
      easing, drift or offset formulas, per-frame maths; what it matches is the list of shapes in C9, and
      it is a finding, as `[style]` and `[ux]` are, not a refusal; a contract that carries the owner's
      line is skipped and listed as pinned by the owner. `[style]` keeps its one meaning (the CSS has
      left the palette). In the incident architect-agent pinned the feel as a contract of that project
      ("replace the oldest slot every 6 s", plus the exact drift formula `dx = ((i*7)%5 - 2)*6`), and
      once feel was a contract everything downstream built to it.
      (Decided by the owner 2026-11-26; incident measured 2026-11-24.)
- [ ] R55: **A feel unit closes only on a person's sign-off.** `taskmap-agent` tags a task `[feel]` when
      its acceptance is experiential - motion, animation, "looks like", depth, mood - and a story whose
      Goal is experiential gets at least one `[feel]` task, in ANY project kind, general or experience.
      A re-run of `/taskmap` tags OPEN tasks only, never a closed one, and its report names every tag
      it added. `/build` routes every `[feel]` unit to `playtest-agent` after `ui-agent` and `ux-agent`, even in a
      general project, and playtest-agent returns a concrete look-and-feel protocol - what to watch for,
      for how long, at what window sizes - drawn from STYLE.md `## Motion`. The unit closes only with
      `dad close-unit ... -FeelReviewed -FeelNote "<what I saw>"`, which writes a `Feel-reviewed:`
      trailer into the commit and is CONSOLE-ONLY, as `dad source-tier` (R47) and `dad change-apply`
      (R51) are: it refuses when its input is not a console, so no model and no unattended run closes a
      feel unit, and a standing "take your recommended option" answer never satisfies the gate.
      `-UxReviewed` and `-Playtested` are unchanged: `-Playtested` keeps its meaning for experience
      projects, and both flags may apply to one project and to one unit. Without the sign-off
      `close-unit` refuses the unit, and it stays open as a human gate: it counts toward the human-gate
      WIP limit (R46) and is listed by `dad doc-stats -HumanGates`, and an unattended run lists the open
      feel gates in its end-of-scope report. `-SkipVerify` does NOT skip the gate. A `[feel]` tag is
      not an agent's to remove: `close-unit` compares the task's heading with its committed version and
      refuses the close when a tag that was there is gone, naming it, and the agent prompts forbid the
      edit. Adding the tag is always allowed, and `/build` adds it itself when ux-agent reports the
      motion UNVERIFIED on a unit that is not tagged, and says so. `doc-stats -Findings` reports
      `[feel]` when a project has closed `[feel]` tasks that are not exempt and have no commit recording
      a feel review. The gate applies wherever a task carries
      `[feel]`; a project may list task ids, each with a reason, in `grades/feel-exempt.txt`, and
      `close-unit` then closes those with a WARN instead of refusing; a line without a reason exempts
      nothing. An exemption cannot be told from the owner's own edit, so the agent prompts forbid
      writing that file and every exempt id is REPORTED with its reason - at each close of that unit,
      by `dad doc-stats -HumanGates`, in the `[feel]` finding and in the end-of-scope report. C9 pins
      the tag, the sign-off, the refusals and both findings. In the incident `playtest-agent` was
      routed only to experience (TEDD) projects, so a "general" project whose key story was experiential never got a feel review; the
      unattended run's standing answers stood in for the human look; and one commit recorded the motion
      as "UNVERIFIED", which was written down and never became a gate.
      (Decided by the owner 2026-11-26; incident measured 2026-11-24.)
- [ ] R56: **Motion is reviewed over time, not in one frame.** `dad motion-check <url>` (C8) loads the
      page ONCE in a headless browser - Edge, then Chrome, driven over the DevTools protocol; there is no
      Playwright path - captures several frames over time, emulates
      reduced motion in the same load and captures again; it writes the frames, a pixel-difference score
      per pair of frames, and a contact sheet (the frames side by side) for the person, and it exits
      non-zero when the motion is below the minimum and STYLE.md declares motion. STYLE.md is the
      `docs\STYLE.md` under `-ProjectDir` (default: the current directory), and it declares motion when
      its `## Motion` section has a line `- Kind: <text>` whose text is not `no motion` or `static`; a
      section still holding the template's placeholders declares nothing. The reduced-motion result is
      reported and never changes the exit code. Everything is captured
      inside ONE page load so that a random layout cannot pass for motion (measured by the spike: 0
      within one load, 19% across two). With no browser it fails open with a clear message and its own
      exit code, and that is never a pass. `ux-agent` checks motion against STYLE.md `## Motion` on
      those frames (by default 4, about 1.5 s apart) and on the reduced-motion frames: it reports P1
      when a surface that STYLE.md says moves is static - little or no displacement between frames - and
      P2 when the motion contradicts the chosen direction (for example sway in place where parallax
      travel was chosen). When the frames cannot be captured, ux-agent marks the motion UNVERIFIED, and
      that raises the feel gate of R55; it never passes silently. The script is Windows-first like the
      rest of the kit, and its working syntax is recorded in `docs/RECIPES.md`. In the incident
      ux-agent reviewed single screenshots - one commit says "hover, drift, reduced-motion ...
      UNVERIFIED", another verified only the contract ("22 photos rotate within 13 s") - and a still
      frame cannot show motion. (Decided by the owner 2026-11-26; incident measured 2026-11-24.)
- [ ] R57: **Tests may not flatten feel.** The prompts of `dev-agent`, `ui-agent` and `qa-agent` say:
      inject the clock and the random source so the code is testable, and do NOT reshape continuous
      motion into discrete or static behaviour just to make it unit-testable. The invariants (R54) are
      unit-tested; the motion itself is verified end to end with `dad motion-check` (C8), run from
      qa-agent's acceptance of the `[feel]` task. In the incident testability pushed the design toward
      the static: the scene became pure functions with a seeded random source so that 538 unit tests
      could pin it, and what they pinned was a slideshow.
      (Decided by the owner 2026-11-26; incident measured 2026-11-24.)
- [x] R58: **A model is pinned per agent, from ONE table, and the installer writes the pins for the
      mode.** `models.json` is the one source: it gains a table agent -> ALIAS (C10), where the alias
      is one of its own `models` entries and never a model id, and no agent file in the repository
      carries a model id - the files under `global\agents\` stay unpinned. The table, on the kit's
      existing lineup, names 19 agents: `quality` for `architect-agent`, `taskmap-agent`, `grade-agent`,
      `security-agent`, `deploy-agent` and `codebase-analyst`; `oss` for `scribe-agent`, `requirements-agent`,
      `librarian-agent`, `research-agent` and `corpus-agent`; `dev` for `dev-agent`, `qa-agent`,
      `ui-agent`, `ux-agent`, `playtest-agent`, `hygiene-agent` and `survey-agent`; `fast` for
      `doc-researcher`. `install.ps1` writes the `model:` line into the INSTALLED copies of the agent
      files, under the Claude Code profile (`%USERPROFILE%\.claude\agents\`), resolved through the
      alias's `cloud` id. Cloud and Hybrid get the pins - agents run in the cloud in both. LOCAL gets
      NONE: every agent runs on the model of the conversation that starts the agent, and there is no
      switch to turn Local pins on in this release (one GPU holds one model, and a custom Ollama model
      name in an agent's `model:` field is not documented behaviour). An install that changes mode
      rewrites or removes the pins to match. `dad doctor` reports the pins; `use-model` leaves them
      alone. Only the Claude Code profile copies are pinned; the Copilot CLI copies are not (unmeasured
      there, R37c). What this relies on is documented by Claude Code (Claude Code documentation, read
      2026-11-26): the field accepts one of Claude Code's own aliases or a full model id, and the
      precedence is the per-call override, then the agent file, then `CLAUDE_CODE_SUBAGENT_MODEL`,
      then the model of the conversation that starts the agent. The first task confirms the Cloud
      behaviour in a real run before the rest relies on it. The reason: today agents inherit the model
      of the conversation that starts them (no agent file carries `model:`), so routine units cannot
      run on a cheaper model without downgrading the whole conversation.
      (Decided by the owner 2026-11-26.)
      Amended 2026-12-07 (human), change roster-and-epic-checks.
- [ ] R59: **Every close regenerates a human-readable status page, and git keeps its history.**
      `dad dashboard [-ProjectDir <dir>]` (`dashboard.ps1` + `dashboard.cmd`, PowerShell only - no Node,
      no Python, no second server) writes ONE self-contained file `_site/dash.html`: inline CSS and at
      most a little inline script, no external URL of any kind (no CDN, font or image fetch), so it opens
      offline from disk. Every figure on it is COMPUTED from the files - the same sources `doc-stats`
      reads (DESIGN `Status:`, STORIES, TASKS, `grades/`, `grades/gates-log.jsonl`, the `doc-stats
      -Findings` lines, git) - and never authored by a model; the one composed part is the narrative of
      `docs/STATUS.md`, shown verbatim under a label that says it is composed, not computed. The page
      shows: the design status; stories and tasks done/total; the next unit; each open story with its
      task progress; the grade per graded story; blockers and the WAITS-FOR-HUMAN / `[human]` items; the
      most recent closes with their commit; the current findings. Color carries state (done / in
      progress / blocked / waiting on the owner) and is never the only carrier - every state also has a
      text label - with a light and a dark palette. Motion is light and CSS-only (for example a progress
      bar that fills on load) and is OFF under `prefers-reduced-motion: reduce`. `close-unit` runs it on
      every close, after the Snapshot step, and the page is committed in the close's own commit; like the
      Snapshot it is never fatal - a failed render prints a WARN and the close goes on. The page is
      DETERMINISTIC: it carries no wall-clock time, only dates and ids taken from the files and the last
      commit, so a re-run of a closed unit leaves the tree clean. `_site/` is tracked, not ignored:
      `new-project` and `upgrade-project` must not add it to `.gitignore`, and the kit repo tracks its
      own `_site/dash.html` the same way. The generator's own text stays ASCII (non-ASCII glyphs on the
      page are written as HTML entities). `dad` with no arguments lists `dashboard`.
      Added 2026-11-30 (human), change status-dashboard-page.
- [ ] R63: **A project sets its versioning strategy early, and when stories are used its epics start with E0 and E1, laid out by the architect.**
      Two rules, both for a project the kit scaffolds (this kit's own, already-numbered epics are
      untouched).
      (1) VERSIONING. Before the design can be locked, `/design` records a versioning strategy in DESIGN:
      the scheme (for example semantic versioning, or calendar versioning), the single file that holds
      the current version, what a bump means (what is a major, a minor, a patch), and when the version
      is bumped and the changelog entry is opened (the first story of a release, as in this kit's own
      CHANGELOG rule). The `architect-agent` DRAFTS it from the epic layout in rule (2) - E1 is the first
      release the scheme must name, later epics are the release train - and the owner chooses; the
      agent never fixes a scheme on its own. `/scaffold` creates the version file at `0.1.0` and an
      empty changelog, so a version exists from the first commit; the scheme is not chosen at scaffold
      time, and `/design` replaces the value if the chosen scheme starts elsewhere.
      (2) EPICS. When a project uses stories (`docs/STORIES.md`), the `architect-agent` LEADS the epic
      layout - it proposes the epics and their order, the owner confirms each (the existing Goal check
      and pricing ask still apply), and `/stories` then expands them. Epics are numbered from zero.
      **E0 - Foundation (boilerplate and system concerns) always exists and is always built first**:
      the work every project needs before a feature can be built or released - repository and ignore
      rules, the real build and test commands in CLAUDE.md, secrets by name and `.env.example`,
      configuration, a logging and error baseline, the version file and changelog of rule (1), and the
      CI and deployment pieces that R64 pins. **E1 - MVP is the first epic that implements features**:
      the smallest set of features that makes the project do its one job end to end. Later epics (E2
      onward) come after E1. No feature story is written under E0, and no foundation story under E1
      onward. `/stories` refuses to expand a feature epic while E0 or E1 is missing from DESIGN, and
      says which one.
      DECIDED 2026-12-06 (owner): (a) there is NO default scheme - the architect proposes semver or
      calver from the project kind and the owner chooses for every project, recorded in DESIGN's
      versioning section; (d) the rule is enforced by `/stories` (it refuses to expand a feature epic
      while E0 or E1 is missing and names which) AND by `doc-stats` (a WARN for a missing E0 or E1, for a
      story tagged to an epic that `## Epics` does not hold, for a story tagged E1 or later that is DONE
      while an E0 story is not, and for a LOCKED design whose `## Versioning` section is missing or
      unfilled); `close-unit` is not changed. Whether a story under E0 is foundation work and one under
      E1 onward is feature work is not a field `doc-stats` can read: the architect and
      `librarian-agent` review it, and no check claims to.
      (b) there is NO fixed E0 list: the architect proposes E0 for each project from its design and the
      owner approves each E0 story; the architect works from a checklist (repository and ignore rules,
      build and test commands, secrets by name, configuration, logging and error baseline, version file
      and changelog, and where the project has them CI, deployment, a UI shell, a data store) and a
      checklist item left out is stated with its reason, so an omission is a recorded decision.
      (c) E0 is written by `/design` with the architect only; `/scaffold` creates just the version file
      and changelog stubs (rule 1) and no epic, since E0 depends on the stack, the security review and
      the release review, none of which exist at scaffold time.
      (e) every project, with or without stories, records its versioning strategy in one
      `## Versioning` section of DESIGN, required before lock: four lines - scheme, version file, what a
      bump means, when it bumps. With stories the architect drafts it from the epics; without them
      `/design` drafts it with the owner directly.
      (f) an existing project (brownfield, `/document`, or epics already numbered) adopts the
      rule FORWARD ONLY and is never renumbered: its epics keep their ids and order, the architect adds
      an E0 for the foundation work still missing, and a one-line note in DESIGN names which existing
      epic is the E1-equivalent; `doc-stats` accepts that note as satisfying the rule. Nothing already
      DONE is touched. The `## Versioning` section is still required before the project's next lock.
      (g) the order in `/design` is: stack (2), security review (2b), visual contract (2c), a NEW step 2d
      for R64's release review, requirements (3), then step 4 where the `architect-agent` lays out
      the epics and proposes E0 from the pinned security and release decisions, with the Goal check
      (4a) on every epic as today; the `## Versioning` section is drafted at the end of step 4, once
      E1 and the later epics exist; contracts (5) follow.
      All of R63's decisions are now taken; nothing is left OPEN for R63.
      Amended 2026-12-07 (human), change roster-and-epic-checks.
- [ ] R64: **A deployment agent pins current CI/CD guidance for the chosen stack, seeds E0, and says what to research.**
      A new agent (`deploy-agent`) is built on the
      pattern of `security-agent`: ONLINE (`web_search`, `ingest_url`, `search_datasheets`,
      `index_datasheets`), run by `/design` once the stack is known, before the epics are laid out. For
      THIS stack and THIS project's deployment target it finds the CURRENT (under about six months old)
      CI/CD and deployment conventions - the build and test pipeline the platform's own documentation
      now recommends, release and versioning automation, artifact and container handling, environment
      and secret injection (by NAME only, as the Secrets rule requires), and what is no longer
      recommended - and pins each as a dated, cited decision (a `[Snnn]` in `docs/SOURCES.md`) in a
      new DESIGN section, `## Release decisions`. It does not decide the target: whether the project
      deploys at all, and to where, is the owner's answer, asked once like the security review and
      recorded in a header line of the same kind (`Release review: REQUIRED | NOT-REQUIRED (<why>) |
      DONE <date>`; a header name and its gate are `/design` decisions). Its outputs are three, and it
      writes no application code: (1) the pinned decisions; (2) the BOILERPLATE LIST that seeds E0 - the
      pipeline file, the release script, the ignore and environment files - handed to the
      `architect-agent`, which turns it into E0 stories (the agent does not write stories); (3) a
      RESEARCH LIST - the specific questions and library or platform documents the corpus lacks for
      deployment, each phrased so `/research` can run it or `/corpus` can ingest it - which the owner
      approves before anything is fetched. If the agent cannot search (the `local-tools` server is not
      connected) it says so plainly and stops, exactly as `security-agent` does; it never relays
      deployment guidance written from memory.
      DECIDED 2026-12-06 (owner): (a) the agent is named `deploy-agent`; (c) `/build` does NOT refuse
      while the `Release review:` header says REQUIRED - `doc-stats` reports REQUIRED-and-not-done as a WARN
      only, because deployment is often settled after the first features exist.
      (a2) its model alias in `models.json` is `quality`, like `security-agent` (R58 pins every
      agent from one table, so the new agent is a row there).
      (b) the header is `Release review: REQUIRED | NOT-REQUIRED (<why>) | DONE <date>` and the section is
      `## Release decisions` (the owner chose the word Release over Deployment, because versioning and
      release automation are part of the agent's job; the agent stays `deploy-agent`). A new project
      starts REQUIRED, as security does; `doc-stats` WARNs when it is DONE with no cited sources and
      when it is REQUIRED and not done.
      (d) ownership is split by subject: `security-agent` owns every decision about a secret, a
      credential, a permission or the pinning of a third-party action or image, including how a
      pipeline receives them; `deploy-agent` owns the pipeline's shape (build, test, release,
      artifacts, environments) and CITES the `## Security decisions` entry instead of restating it. If
      no such entry exists, `deploy-agent` records a question for the owner and does not decide it.
      (e) which projects skip it: `/design` step 2d SUGGESTS per project kind and the owner confirms.
      A local-only script or tool, a library published nowhere and a throwaway proof of concept are
      suggested `NOT-REQUIRED (<why>)`; a web app or service, a published library or package, and
      anything with an artifact someone else installs are suggested REQUIRED. The suggestion is carried
      by the kind templates and is never applied without the owner's answer.
      (f) at apply time the R6 agent list and the R58 table each gain `deploy-agent` (a MODIFIED of
      each; the R58 count of agents goes from 18 to 19).
      (g) its citations are gated at `dad source-stats -StaleDays 180`, as security's are.
      All of R64's decisions are now taken; nothing is left OPEN for R64.
      Added 2026-12-06 (human), change early-versioning-and-epics.
- [ ] R62: **A project can generate a self-contained what / why / how page from its own documents.**
      The kit's slash command `/site` (a global command) runs the page prompt
      (`site/PROMPT.md` moves to the kit's templates and is copied to the project, so it works offline
      and per project) against the project's own documents - README, guide, CHANGELOG, CLAUDE.md, and
      DESIGN / STORIES / TASKS where they exist - and writes `site/index.html` and `site/README.md` in
      the PROJECT, never in `%USERPROFILE%\.claude\`. The page states only what those documents state.
      Contract that must hold, whatever the look: one file, inline CSS / SVG / JS; no network request, no
      installed asset, no second server; ASCII and LF; no horizontal scroll at 360 / 390 / 768 / 1280 px;
      complete and still with `prefers-reduced-motion`, with the MOTION button off, with JavaScript off
      and in print. The page follows the project's `docs/STYLE.md` (`## Motion` for motion); the look
      stays the owner's choice per project and is never scored by a check. `dad motion-check` is its
      motion check (exit 0 = MOVING with motion on, `stops` under reduced motion); a person judges
      whether it looks right. Generated output is a DRAFT the owner reviews before it is committed.
      DECIDED 2026-12-07 (owner): (a) the command is the slash command `/site`, a global command -
      a model writes the page, so it is not a script; (b) the prompt is a TEMPLATE FILE,
      `templates/_common/site/PROMPT.md`, copied to the project's `site/PROMPT.md` by `/scaffold` and
      by `upgrade-project` (which never overwrites one the owner has edited), and the command reads
      it; (c) the page is regenerated on request and OFFERED at release - `doc-stats` prints one
      `[site]` line when the version the page says it was written against differs from the project's
      version file - and nothing regenerates it automatically; `close-unit` is not changed; (d) the
      page's mechanical invariants (ASCII, LF, one file, no request that leaves the page, the
      reduced-motion block, a print stylesheet) are checked by a script any project can run,
      `dad site-check`, and the kit's suite runs it on the kit's own page; it never scores the look
      or the motion.
      Amended 2026-12-07 (human), change roster-and-epic-checks.
- [ ] R61: **Web grounding reaches the source directly and does not depend on scraping a search page.**
      `web_search` and `ingest_url` (the `local-tools` server's only online tools) are reworked so that a
      question whose answer lives at a known source is answered by fetching that source's link, not by a
      search on every request, and so that a search, when one is needed, does not rest on scraping
      DuckDuckGo's HTML. A search provider other than DuckDuckGo (Exa or similar) is considered; any
      provider that needs a credential holds it by NAME only (an environment variable, never a file in
      the repository), and the kit works offline without it, as today. Captured pages land in ONE folder
      with provenance (source, date), and the design states whether that folder is committed or ignored.
      OPEN, to be decided in `/design` before any build: (a) the provider, or none; (b) the capture
      folder, `docs/web` or `docs/sources`; (c) committed or ignored; (d) what a direct-link answer cache
      looks like, if any. Nothing in this requirement changes the rule that web tools are the
      `local-tools` ones and not the built-in WebSearch / WebFetch.
      Added 2026-12-06 (human), change web-search-rework.
- [ ] R60: **A visible surface's human gate runs from a scripted FTUX scenario, and the run leaves evidence.**
      A scenario is a plain-text file `docs/ux/<name>.ftux.md` (ASCII, indexed like the rest of `docs/`):
      Markdown prose for the person, plus numbered step lines in a small fixed verb language (C11) - open
      a page, click, type, press a key, wait, resize, emulate reduced motion, expect an element or a
      text, take a screenshot, capture motion, and ASK the person a question. `dad ux-run <scenario>`
      (`ux-run.ps1` + `ux-run.cmd`, PowerShell 5.1, Windows-first) runs it in Edge, then Chrome, over the
      DevTools protocol - the same browser path as `dad motion-check` (C8); there is no Playwright, Node
      or Python path and no second server. At a console it shows the scenario's steps and lets the person
      select which to run (one, a range, all, or a re-run of a step); with input that is not a console it
      runs every non-ASK step and records each ASK as `UNANSWERED`, which is never a pass. The browser is
      VISIBLE (headed) at a console, so the person watches the surface move while the steps run, and
      headless otherwise. Every run writes an evidence folder, `grades/ux/<unit id>/<yyyymmdd-hhmmss>/`,
      tracked in git: a JSON-lines step log (step, verb, arguments, start time, duration, result, the
      file it produced), one PNG per `shot` step, the frames and contact sheet of each `motion` step
      (written by the C8 code, not a copy of it), the person's answer to each ASK in their own words, the
      host line of the person's console (the C9 probe, `Get-FeelHostLine`), and a `summary.md` a person
      reads first. The run judges only what is mechanical - an expected element missing is a FAIL; it
      never scores the feel: the ASK answers are the person's, recorded verbatim, and no answer, flag or
      exit code of `ux-run` closes or waives a `[feel]` gate. The gate still closes only on the
      person's console sign-off (R55, C9); `ux-run` ends by printing the complete `close-unit ...
      -FeelReviewed -FeelNote "..."` line for the unit with the evidence folder named in the note, for
      the person to type. `playtest-agent` and `ux-agent` write their protocol for a `[feel]` or `[ui]`
      unit AS a scenario file (a new one, or new steps in the surface's existing one) instead of prose
      only, and `/build` step 2b / 3b relays the `dad ux-run` line with the protocol. A new global
      command `/ftux <unit id>` drafts or updates the unit's scenario from STYLE.md `## Motion`, the
      task's Acceptance and the surface's routes, runs `dad ux-run -List` to show it, and hands the run
      to the person; it never answers an ASK. A scenario holds no credential: a `type` step's text is
      literal and scanned by `scan-secrets.ps1` like any file in the repository, and a login is the
      surface's own concern (see Out of scope, "Handling security"). `dad` with no arguments lists
      `ux-run`. `doc-stats -Findings` reports `[ux-evidence]` (WARN) for a closed `[feel]` task whose
      sign-off commit names no `grades/ux/` folder while the project has a scenario for that surface.
      Added 2026-12-07 (human), change ux-gate-harness.
- [ ] R65: **Reach for 0.66.0 - a newer local model and a second local model server - is MEASURED FIRST on
      the owner's machine in one session, wired second, and either makes Local and Hybrid work faster or
      is recorded as a "no".** This requirement is the frame R66 and R67 hang from; together they are
      the body of work of release 0.66.0, the equivalent of an epic. Two things stay exactly as they are
      whatever is found: Cloud is the default backend (R34, C6) and Claude Code is the default and
      reference harness (R1, R37). Ollama stays the server `local-tools` uses for embeddings and vision
      (R34) and the server of plain Local and plain Hybrid; Basalt answers the AGENT LOOP in Local mode
      or `local_generate` in Hybrid only where the owner NAMED it at install (d). Everything below is
      ADDITIVE, and `uninstall.ps1` removes whatever the kit writes for it (R37 (e)).
      (a) **Phase 0 - the sources (done 2026-12-13).** The nine questions recorded in `docs/SOURCES.md`
          on 2026-12-12 (Q1 to Q9) were worked through `/research`: one question per research-agent
          run, every source captured under `docs/sources/` with its ledger row, every source tiered by
          the owner with `dad source-tier`. What no source settles stays in `## Open questions`. Phase
          0 ends when `dad source-stats` exits 0 and the owner has tiered every source.
      (b) **The measurement - one session, by hand, before any kit file changes.** The owner runs the
          written procedure `docs/measurements/basalt-spike.md` at a console: the model on Ollama
          (R66 (a)), the same model on Basalt (R67 (a)), Claude Code driving each, and both servers on
          one card. An agent installs nothing, downloads no model pack and changes no driver or
          registry setting. The result is one record under `docs/measurements/` that names the machine
          (h), the versions and the packs, and carries the owner's verdict.
      (c) **The contract, then the wiring.** The record is pinned in `## Contracts` with the versions
          measured and the record as evidence; the stories that wire a server or list a model are
          written only after that contract exists.
      (d) **Basalt is offered by NAME, never chosen automatically (the owner, 2026-12-14).** The bar for
          offering it at all is the owner's rule of 2026-12-13: Claude Code completes the tool round
          trip and the named sub-agent unit on it, and its warm tokens per second on the fixed prompt
          are higher than Ollama's serving the same model on the same machine (each server in the pack
          it runs; the record names both packs), with no margin. The record of 2026-12-14
          (`docs/measurements/basalt-20261214.md`, verdict WORKS) shows both. The automatic default
          that rule first carried is WITHDRAWN: plain `-Local` and plain `-Hybrid` are Ollama (more
          models, memory left for other work), and Basalt is selected only by name - `-LocalBasalt`,
          or `-Server Basalt` with `-Local` or `-Hybrid` (R67 (c), C12). A named Basalt must pass the
          kit's readiness check of C12 (Basalt v0.7.3 has no `doctor` of its own); when it fails, the
          install is refused with the reason and nothing falls back. Ollama always serves embeddings
          and vision, and Cloud stays the install's default mode (C6 is not changed).
      (e) **OpenCode is deferred out of 0.66.0 (the owner, 2026-12-13).** R68 and R69 keep their text
          and their sources (S044 to S067) and are not built in this release; they do not serve the
          speed of Local or Hybrid work, which is what this release is for.
      (f) **What a story may state.** A story of R66 or R67 states a fact about Ollama, the model or
          Basalt only when the fact is a captured source cited as `[Snnn]` or a measurement pinned in
          `## Contracts` with the version measured and the evidence; vendor documentation is a starting
          hypothesis, not a source of truth (R37 (c)). A measurement enters the design as a contract -
          in `/design` with the owner while the design is DRAFT, through a `/change` proposal when it
          is LOCKED - before the stories that build on it are written.
      (g) **The work may end in "no".** When the measurement shows that the model or the server cannot
          carry what is needed, that part ends there: the finding goes into `## Out of scope` with the
          record as evidence, and what depended on it is not started. A recorded "no" is a result of
          the release, not a failure of it.
      (h) **The machine the measurements are made on** is the owner's: one NVIDIA RTX 5080 with 16 GB of
          video memory and 62 GB of system memory, Windows 11. Every measured figure is recorded with
          that machine named, and no figure is presented as holding for another card.
      Added 2026-12-12 (human), change runtime-and-harness-reach. Reworked 2026-12-13 (human, `/design`):
      five gated phases became one measured session; the default rule (d); OpenCode deferred (e).
      Reworked 2026-12-14 (human, `/design`): the automatic default withdrawn, Basalt by name only (d).
- [ ] R66: **Qwen4-35B-A3B is offered as a manifest model after it has been MEASURED on this machine, and
      it is the default model only on a server whose default it is.**
      (a) **Measured before it is listed.** In the session of R65 (b), with the Ollama version the model
          needs installed, the record holds: that the model loads at the kit's context size (`numCtx`
          in `models.json`); how much of it sits in video memory and how much in system memory; tokens
          per second on the fixed prompt; and, through Claude Code pointed at Ollama (R1), that a tool
          call round-trips and that a NAMED sub-agent of the kit, launched with the Task tool,
          completes one small unit. The same fixed prompt is run on Basalt serving the same model
          (R67 (a)), so the figures compare like with like. The record names the exact tag measured.
      (b) **One manifest entry, nothing hand-written.** The model enters `models.json` as one entry
          (alias, `-cc` name, base tag, role, memory figure) and `sync-models.ps1` generates its
          Modelfile; no script gains a model name. Where the model needs a newer Ollama than the one
          installed, the entry says so in a new optional manifest field (the minimum server version), and
          `dad-doctor.ps1` reports an older server as a WARNING that names both versions - it does not
          fail the check, and `install.ps1` does not update Ollama without asking (R40).
      (c) **The thinking level is set where the measurement says it works.** How a thinking level
          reaches the model through Claude Code (a Modelfile parameter, a request field, a server
          setting, or not at all) is recorded per server; the kit sets it in ONE place per server,
          generated from the manifest, and the documents state the level the measurement was made at.
      (d) **An honest listing.** If the model does not fit the card and runs partly from system memory,
          the manifest's memory figure and the README's model table say so with the measured speed. If
          the measurement fails on a server - no tool call, no sub-agent, or a load failure - the model
          is NOT listed for that server, and the finding is recorded as R65 (g) says.
      (e) **Which default.** On Ollama the default model stays the one the manifest marks today. The
          model is the default only where the selected server's own default model (R67 (b)) is this
          one - which is how it is the model of an install that names Basalt (R65 (d)).
      (f) **The same gates.** A local model gets no exception: R34 (b)'s statement that Local is the
          weakest backend stands until a full `/design -> /build -> close` has been completed on a
          local model without human repair, and this requirement does not claim one.
      Added 2026-12-12 (human), change runtime-and-harness-reach. Reworked 2026-12-13 (human, `/design`).
- [ ] R67: **Basalt is a second LOCAL MODEL SERVER - for the Local agent loop and for Hybrid's
      `local_generate` - measured by hand first, wired only when Claude Code is MEASURED driving it,
      selected only by name (R65 (d), C12), and never a replacement for the Ollama that
      `local-tools` needs.** R34's modes say where the agent loop runs; this is a narrower choice
      inside Local and Hybrid: which server on this machine answers `ANTHROPIC_BASE_URL` (Local) and
      which answers `local_generate` (Hybrid).
      (a) **The spike, by hand.** In the session of R65 (b), before any kit file changes, the record
          holds, against a named Basalt version: that it installs and starts on the owner's machine and
          what its own readiness check reports; the exact base URL and path at which Claude Code
          reaches its Anthropic-compatible endpoint, and whether a token is needed; that a tool call
          round-trips and a NAMED sub-agent completes one small unit; the memory it uses at the kit's
          context size; tokens per second on the fixed prompt, against Ollama serving the same model;
          how a later turn of one session compares with its first (whether the server reuses the
          session's state); what happens when a sub-agent's request arrives beside its parent's (one
          request at a time, or more, and at what memory); the video memory when Ollama holds its
          embedding model beside it; and whether it serves embeddings. The result is pinned in a
          contract (R65 (c)). If Claude Code cannot drive it, this requirement ends as R65 (g) says.
      (b) **The servers are a manifest, not a list in a script.** `models.json` gains a section naming
          the local model servers the kit knows (Ollama, and Basalt once measured): for each, its base
          URL, how its presence and version are read, which models it serves under which name, which
          of them is its default model, and the settings the kit generates for it. `use-model`,
          `install.ps1`, `uninstall.ps1`, `dad-doctor.ps1` and `local-tools` (for `local_generate`)
          read that section. An existing install with no server recorded behaves as it does today.
      (c) **Selecting it.** `install.ps1 -Local` and `install.ps1 -Hybrid` take one optional parameter
          that names the server (`-Server Ollama|Basalt`), and `-LocalBasalt` is a shortcut for
          `-Local -Server Basalt` - not a fourth mode. Basalt is never chosen automatically: where it
          was never named the server is Ollama. The install prints the mode and the server in one
          line. `use-model` switches the model on the selected server and says which server it is
          talking to; it does not change the server. A re-install keeps the recorded server unless
          told otherwise, as C6 keeps the mode. The forms, the usage errors and what is recorded are
          pinned in C12.
      (d) **Ollama stays.** `local-tools` reaches Ollama for embeddings and for `describe_image`
          independent of the agent loop (R34). Basalt v0.7.3 does not serve embeddings (`POST
          /v1/embeddings` answers HTTP 501, the record of 2026-12-14), so selecting Basalt does not remove the need for Ollama and its
          embedding and vision models, and `dad-doctor.ps1` goes on checking them. Two servers holding
          models on one card at once is the case the documents warn about, with the measured memory.
      (e) **What the kit does not do.** It does not install Basalt or download a model pack (the packs
          are tens of gigabytes; both are the owner's acts); it does not generate a Modelfile for
          Basalt (the context size and the slots are the server's own settings, written in ONE place
          from the manifest); it does not start or stop a server (h); and when the owner NAMED Basalt
          and C12's readiness check fails, the install refuses the selection with the reason in a
          line rather than falling back to Ollama.
      (f) **Teardown symmetry (R37 (e)).** Whatever the selection writes - an env value, a start-up
          helper, a config file - `uninstall.ps1` removes, tested against a sandbox. The kit never
          uninstalls Basalt itself or deletes a model pack.
      (g) **Hybrid.** With Basalt selected, `local_generate` is answered by Basalt: its draft model is
          the server's default model unless `LOCALTOOLS_DRAFT_MODEL` names another the server serves.
          The fence of R34 (c) does not move: the tool is still registered only in Hybrid, its output
          is still a draft prefixed `[LOCAL DRAFT - verify before use]`, and the cloud model still
          verifies it. One 16 GB card does not hold Basalt's model and an Ollama draft model together,
          so with Basalt selected Hybrid loads no draft model on Ollama.
      (h) **Who starts it.** The owner (C12): the kit expects Basalt running, never starts a server,
          and prints the exact start command when it is not answering.
      Added 2026-12-12 (human), change runtime-and-harness-reach. Reworked 2026-12-13 (human, `/design`):
      Hybrid (g), the default of R65 (d) in (c), who starts it (h). Reworked 2026-12-14 (human,
      `/design`): by name only (c), (e); embeddings measured (d); the owner starts it (h).
- [ ] R68: **Phase 3 - OpenCode is ADMITTED as a harness, or refused, by the admission test of R37 on the
      real binary; nothing is wired on the strength of its documentation.** R37 (a), (c), (d) and (e)
      apply unchanged: one guard and no fork, contracts measured and never assumed, sub-agent tool-call
      interception as a requirement, teardown symmetry.
      (a) **The measurement spike**, against a named OpenCode version on Windows, records and pins in a
          contract (R65 (f)): where its configuration, its command files and its agent files are read
          from, and in what precedence; which rules files it loads and whether it reads the kit's
          `CLAUDE.md`; how a stdio MCP server is declared, that `local-tools` is reachable, and the
          exact names its tools appear under; how a primary agent launches a NAMED sub-agent and
          whether sub-agents nest; which hook events a plugin receives with their payloads, whether a
          plugin can REFUSE a tool call before it runs and can act when a turn ends, and whether it can
          start `powershell.exe` (the guards are PowerShell and stay single-source); whether the
          payloads carry the working directory and a session id (the gate log of R38 (b) needs both);
          and whether there is a run mode with no person at the keyboard that `test-kit.ps1` can drive.
      (b) **The marker test decides (R37 (d)).** A NAMED custom sub-agent issues a unique string, and
          that string must be seen ARRIVING in the payload of the hook that can refuse the call. If it
          is not seen, OpenCode is not wired at all: lifecycle events alone do not pass, and the result
          is recorded as R65 (g) says.
      (c) **A route with no account (R37 (b)).** The spike confirms that OpenCode drives a model served
          by Ollama on this machine with the hooks still firing, so the Local resilience mode stays
          reachable under it; Basalt is tried the same way when R67 has shipped.
      (d) **The first wiring is the two gates and nothing else.** When the marker test passes,
          `install.ps1` gains an opt-in switch for OpenCode that leaves the Claude Code and Copilot CLI
          wiring untouched and wires `dad-guard.ps1` and `dad-loopguard.ps1` through a thin adapter in
          OpenCode's own plugin format. The adapter holds no gate logic: it passes the payload to the
          guard and returns the guard's decision in the shape OpenCode honours. `dad gates-smoke`
          (R38 (a)) proves both gates fire under it, and each load-bearing fact of the contract carries
          a `test-kit.ps1` case.
      (e) **A third harness makes the list a manifest.** C2 deferred a `harnesses.json` until a second
          harness beyond Claude Code justified it; OpenCode is that harness. The harnesses the kit knows
          (name, how its version is read, where its hooks file goes, the version its contract was
          measured against) move into one manifest that `install.ps1`, `uninstall.ps1`,
          `harness-versions.ps1` and `dad-doctor.ps1` read, and the version report of R40 lists
          OpenCode from it.
      Added 2026-12-12 (human), change runtime-and-harness-reach.
      DEFERRED 2026-12-13 (human, `/design`): out of release 0.66.0 by R65 (e); not built until the
      owner takes it up again. "Phase 3" and the R65 clauses cited above name the frame as it was added.
- [ ] R69: **Phase 4 - OpenCode PARITY: the DrDad loop, not only its two gates, runs under OpenCode -
      GENERATED from the Claude-side single source, never a second hand-kept copy.** It starts only when
      R68 admitted OpenCode, and R39's rules for Copilot CLI parity hold here word for word: measure
      first, no fork, explicit and additive and reversible, an honest boundary.
      (a) **Commands and agents are generated at install time.** `global\commands\*.md` and
          `global\agents\*.md` stay the only hand-edited source. The OpenCode install step writes
          OpenCode's command and agent files FROM them: the frontmatter translated to OpenCode's fields
          (description, mode, the model pin of R58, the tool list as OpenCode's permission rules), the
          argument placeholder mapped, and the tool names in the text rewritten to the names measured in
          R68 (a). A generated file says in its first lines that it is generated and from which file. A
          `test-kit.ps1` case regenerates into a sandbox and fails when a command or an agent of
          `global\` has no generated counterpart, or when a generated file names a tool or an agent that
          does not exist under OpenCode.
      (b) **The Task-tool wording is translated, not rewritten by hand.** The kit's commands tell the
          orchestrator to launch `*-agent` sub-agents with the Task tool by exact name. The generator
          maps that instruction to OpenCode's own way of launching a named sub-agent (measured in
          R68 (a)); the agent names do not change.
      (c) **`local-tools` is reachable per project without a machine path in a committed file.** The
          project's MCP entry for OpenCode is written by `new-project.ps1` and `upgrade-project.ps1`
          from the same placeholder the `.mcp.json` template uses, and the dev-path placeholder rule and
          its move-safety case still hold.
      (d) **The gates and their evidence travel.** The Stop guard, the loop guard, the gate log
          (R38 (b)) and `dad gates-smoke` work under OpenCode from the same scripts; `close-unit`,
          `doc-stats` and every other `dad` verb are harness-independent already and are not changed.
          A `[feel]` sign-off is still typed by a person at a console (R55): no OpenCode permission
          rule or plugin answers it.
      (e) **An honest boundary.** Whatever the measurement shows OpenCode cannot do - for example a
          gate that cannot refuse a turn ending, or a sub-agent that cannot be pinned to a model - is
          recorded in `## Out of scope` with the evidence, and the README's harness table states it.
          Partial parity that says so beats claimed parity that fails silently (R39 (d)).
      (f) **Teardown and documents.** `uninstall.ps1` removes every generated file and the plugin,
          tested against a sandbox; README, GUIDE and CHEATSHEET name the OpenCode switch, the version
          its contract was measured against, and what is and is not at parity.
      Added 2026-12-12 (human), change runtime-and-harness-reach.
      DEFERRED 2026-12-13 (human, `/design`): out of release 0.66.0 by R65 (e), with R68.

## Versioning (the strategy - required before lock)
<!-- Drafted by the architect-agent 2026-12-18 per R63 (e); scheme chosen by the owner 2026-12-18. It records
     what the kit already does; the kit's own epics are not renumbered (R63 (f)), so the release train is
     the version line itself, not an E0/E1 layout. -->
- Scheme: semantic versioning, `MAJOR.MINOR.PATCH` (chosen by the owner 2026-12-18); the kit is pre-1.0 (0.67.0 at the time of writing).
- Version file: `VERSION` at the repo root, one line holding only the version; the README banner (`**Version <v>**`) and the top `## <v>` heading of `CHANGELOG.md` must equal it (cases "VERSION is semver and matches the CHANGELOG's top entry" and "README's version banner matches VERSION").
- A bump means: MINOR - a release that ships new or changed requirements or stories (for example 0.66.0 -> 0.67.0); PATCH - a release of fixes, measurements, document passes or a redeploy on the same scope (for example 0.66.2 -> 0.66.3); MAJOR - leaving 0.x for 1.0.0, or after 1.0.0 a release that breaks an installed project's commands, agents or config shape; a major bump is the owner's call only.
- Bumped when: the FIRST story of a release bumps `VERSION` and the README banner and opens `## <version> - in progress` at the top of `CHANGELOG.md`; every later story close in that release adds its paragraph with its measured numbers; the release replaces `in progress` with the date and is tagged `v<version>` (the CLAUDE.md CHANGELOG rule, retro of 2026-11-25).

## Contracts (pin BEFORE locking - architect-agent writes these)
### C1: R36 planning-cost ratchet - thresholds, pricing message shape, worked examples
- **Status: APPROVED 2026-09-22.** R36 names two mechanisms as one loop (SCOPE -> PRICE -> ASK ->
  WALK/WARN -> BUILD -> ANALYZE -> repeat). The human picked **Option B** for C1a and approved C1b/C1c/C1d
  as written - nothing below is still open. **SHIPPED**: C1a/C1b's `[ratchet]` WARN is live in
  `doc-stats.ps1 -Findings` (Story S6, T6.1/T6.2), and C1c's pricing sentences are live in `/stories`' expand
  loop and `/design`'s requirement-capture step (Story S7, T7.1/T7.2); both carry `test-kit.ps1` cases. This
  line read "Not yet implemented ... that is `/taskmap` or `/build` work from here" until 2026-09-29, which
  is what a contract header says on the day it is approved and never says again - it outlived the build it
  was describing by two closed stories.

#### C1a: Walking-skeleton ratchet threshold formula - CHOSEN: Option B
- **Inputs (only what `doc-stats.ps1` already computes, no new data source):** `storiesTotal =
  $storyIds.Count`, `storiesDone = $storiesDone.Count`, `tasksTotal = $tasks.Count`, `tasksDone =
  $tasksDone.Count` (confirmed at `doc-stats.ps1:126,152,192-198`).
- **Option A - hard mass + zero-done gate.** Fire when `(storiesTotal + tasksTotal) >= 15 AND
  (storiesDone + tasksDone) == 0`. Simplest; matches the Opus incident exactly. Weakness: once a SINGLE
  unit closes it goes silent forever, even if scope then balloons again at a near-zero done ratio -
  does not satisfy the "scales past the first ratchet" ask.
- **Option B - mass-scaled DONE-ratio threshold (RECOMMENDED).** Let `mass = storiesTotal + tasksTotal`
  and `doneRatio = (storiesDone + tasksDone) / mass`. Fire when `mass >= 15 AND doneRatio < 0.15` (15%).
  One ratio + one floor, continuously re-evaluated (never permanently silenced), and it reads as exactly
  the human's own phrasing - "warn when the DONE ratio stays near zero" - scaled by mass so a small
  project isn't punished for having 0 done right after `/stories`, and a big one doesn't get a permanent
  pass after its first close.
- **Option C - outstanding-vs-proven multiplier.** Let `outstanding = (storiesTotal - storiesDone) +
  (tasksTotal - tasksDone)` and `proven = storiesDone + tasksDone`. Fire when `outstanding >= 20 AND
  outstanding > 5 * proven`. Most literally matches R36(b)'s own words ("planning mass against PROVEN
  footprint... the GAP crosses a threshold") and scales the same way as B, but needs two dials (a floor
  and a multiplier) instead of one ratio, which is harder to retune from a single false-positive report.
- **Worked examples (all three formulas run against the same three scenarios):**
  | scenario | storiesTotal/Done | tasksTotal/Done | A fires? | B fires? | C fires? |
  |---|---|---|---|---|---|
  | **Opus incident** (ASSESSMENT.md Failure B / `ModelTest/ASSESSMENT.md:29`) | 28/0 | 35/0 | mass=63>=15, done=0 -> **YES** | mass=63, ratio=0% -> **YES** | outstanding=63>=20, proven=0, 63>0 -> **YES** |
  | **early legit project** (fresh `/stories` pass, `/taskmap` not run yet) | 3/0 | 0/0 | mass=3<15 -> no | mass=3<15 -> no | outstanding=3<20 -> no |
  | **Opus shape before `/taskmap` ran** (scope already grew, no tasks sharded yet) | 28/0 | 0/0 | mass=28>=15, done=0 -> **YES** | mass=28, ratio=0% -> **YES** | outstanding=28>=20, proven=0 -> **YES** |
  | **healthy large project** (steady progress, big but proportionate) | 50/10 | 80/40 | done=50<>0 -> no (permanently silent from here on) | mass=130, ratio=38.5% -> no | outstanding=80, proven=50, 80<250 -> no |
  | **stalled large project** (scope kept growing, done ratio never recovers) | 50/3 | 80/5 | done=8<>0 -> no (misses this - the scaling gap) | mass=130, ratio=6.2%<15% -> **YES** | outstanding=122, proven=8, 122>40 -> **YES** |
  All three pass the Opus case and stay silent on the 3-story early-project case (the two hard
  requirements from the brief). A and B/C diverge on the last two rows, which is exactly the "scales past
  the first ratchet" criterion - A does not scale, B and C do.
- **CHOSEN: Option B** (`mass >= 15 AND doneRatio < 0.15`) - same catch rate as C on every row above, one
  tunable ratio instead of two coupled dials, and its finding message can state a single percentage a
  human can eyeball ("6% done") instead of a multiplier. A and C were considered and are recorded above for
  why they were passed over; if 15%/15% proves too noisy or too lax in practice, retune the constants
  before reaching for C's two-dial shape.

#### C1b: Where the WARN lives - finding location + tag - APPROVED
- **Decision:** lives in `doc-stats.ps1 -Findings`, in the generated (not librarian-authored) block, same
  place as `[design]`/`[scribe]`/`[taskmap]`/`[integrity]` today (`doc-stats.ps1:204-663`). New tag
  `[ratchet]` - grepped the file's existing `$f.Add("[...")` tags (`design, domain, scribe, taskmap, grade,
  dev, hygiene, ui, ux, playtest, style, research, integrity`); none collide, and `[ratchet]` names the
  mechanism the same way R36(b) itself does ("walking-skeleton ratchet"). This is a DIFFERENT mechanism
  from R28's `ratchet.ps1` (that one detects a SHRINKING verification surface; this one detects planning
  mass GROWING faster than proven footprint) - reusing the word is deliberate (both are "a threshold that
  must not be silently crossed") but the tag lives in `doc-stats.ps1`, not `ratchet.ps1`, and is scoped by
  its own `[ratchet]` prefix so the two are never confused in a findings list.
- **Format / signature:** appended alongside the other findings, WARN severity (never blocks a gate, same
  as `[research]`/`[style]`/`[ux]`): `[ratchet] planning mass ({storiesTotal} stories + {tasksTotal} tasks
  = {mass}) is far ahead of proven footprint ({storiesDone} stories + {tasksDone} tasks = {doneMass} done,
  {doneRatioPct}% of mass) - the walking-skeleton ratchet (R36b/C1) fires once mass >= 15 and the done
  ratio stays under 15%. Build out what is already scoped (S1 must close first, per R30) before sharding
  more, or explicitly re-confirm scope growth via /design or /stories now that the cost is visible.`
- **Worked example (Opus numbers, the required trace):** `storiesTotal=28, storiesDone=0, tasksTotal=35,
  tasksDone=0` -> `mass=63`, `doneMass=0`, `doneRatioPct=0` ->
  `[ratchet] planning mass (28 stories + 35 tasks = 63) is far ahead of proven footprint (0 stories + 0
  tasks = 0 done, 0% of mass) - the walking-skeleton ratchet (R36b/C1) fires once mass >= 15 and the done
  ratio stays under 15%. Build out what is already scoped (S1 must close first, per R30) before sharding
  more, or explicitly re-confirm scope growth via /design or /stories now that the cost is visible.`
  Counter-example (must stay silent): `storiesTotal=3, storiesDone=0, tasksTotal=0, tasksDone=0` -> mass=3
  < 15 -> no `[ratchet]` line printed, matching the house style proven at `doc-stats.ps1:3101-3105`'s
  "a freshly scaffolded template must not be flagged" test.

#### C1c: Ask-time scope-pricing sentence shape - APPROVED
- **Decision:** the sentence is said by the ORCHESTRATOR in the MAIN LOOP, never inside a spawned
  subagent (R32 - a subagent is unguarded and unobservable, so a gate that only a human-facing ask can
  satisfy has to be said where the transcript and the human both see it). Two trigger points, at two
  granularities, because real counts only exist once the corresponding doc exists:
  - **At `/stories`' EXPAND loop** (`global/commands/stories.md` step 2, which already runs `dad
    doc-stats -Findings` between epic spawns): the orchestrator snapshots
    `storiesTotal/tasksTotal/storiesDone/tasksDone` BEFORE spawning `scribe-agent` for the next epic, and
    diffs against the numbers `doc-stats -Findings` prints AFTER it returns - a real count, not an
    estimate. Sentence: `"Epic {epic} added ~{deltaStories} stor(y/ies) (now {afterStories} stories /
    {afterTasks} tasks total, {storiesDone}/{afterStories} stories and {tasksDone}/{afterTasks} tasks
    DONE). Build what's already scoped now, or keep scoping the next epic?"`
  - **At `/design` step 4** (adding a new epic before any of its stories exist, so there is no real count
    yet): the orchestrator counts EXISTING epics/stories only - `"Adding epic {epic} ({feature list})
    brings the design to {epicCount} epics. Its stories aren't priced yet - `/stories` will show the real
    story/task count when it expands this epic. Add it now, or build the {currentStoryCount} stories
    already scoped first?"` Deliberately does NOT fabricate a story-count estimate for an unexpanded epic -
    `ASSESSMENT.md`'s own Failure-B table flags "ESTIMATE QUALITY" as option (d)'s biggest risk, and a
    invented number the human trusts is worse than an honest "not priced yet."
- **Worked example against the actual Opus moment** (`opus/docs/DESIGN.md:295-297`/`:318-322`, cited in
  `ModelTest/ASSESSMENT.md:150-159`): opus added epic **E6** ("serving scale, tick-off persistence,
  copy-as-text, print stylesheet" - four features) DURING `/design`, before `/stories` had run at all. At
  that exact moment the `/design`-stage sentence (real numbers only) would have read: `"Adding epic E6
  (serving scale, tick-off persistence, copy-as-text, print stylesheet) brings the design to 6 epics. Its
  stories aren't priced yet - /stories will show the real story/task count when it expands this epic. Add
  it now, or build what's already scoped first?"` **Honest gap:** `ASSESSMENT.md` and `ModelTest/
  ASSESSMENT.md` do not preserve the exact pre-E6 epic count or the pre-growth requirement count from the
  transcript (only the FINAL totals - 32 requirements, 9 contracts, 28 stories - are graded); "6 epics" in
  this trace assumes E1-E5 existed before E6, which is consistent with the assessment's E6 numbering but
  not independently verified against `opus/run.txt`. The mechanism and sentence shape are pinned; the
  precise "before" number in this one historical trace is an approximation, flagged as such rather than
  invented as fact.

#### C1d: How the ratchet (WALK/WARN) and the pricing ask (ASK) interact - APPROVED
- **Decision:** stay INDEPENDENT as computations - `doc-stats.ps1` has no way to know whether a human was
  ever shown a C1c pricing sentence (that is a conversation-level event, not something STORIES.md/
  TASKS.md state can encode), so a literal cross-reference ("you were told this would add N tasks") is not
  mechanically computable and would have to be faked or stored as new state, which C1a's brief explicitly
  rules out ("no new data source"). Instead, the C1b finding's WORDING references the pricing loop
  NARRATIVELY (see the exact text above - "explicitly re-confirm scope growth via /design or /stories now
  that the cost is visible") so a reader understands the ratchet is the loop's BACKSTOP: if pricing was
  skipped, ignored, or answered "keep scoping" too many times, the ratchet is what eventually says so
  out loud, without needing to prove which of those happened.
- **Invariant:** the ratchet (C1a/C1b) may fire even when C1c was followed correctly (a human can
  knowingly accept a heavy backlog) - it is a WARN, never a gate, so a legitimate "yes, keep scoping" is
  never blocked, only made visible on every subsequent `doc-stats -Findings` run until the done ratio
  recovers or the human runs `-AcceptShrink`-style acknowledgement (out of scope here - see below).

- **Invariant(s) (all sub-decisions):** `[ratchet]` never blocks `/build`, `close-unit`, or any lock
  gate - R36 records this as a WARN mechanism, matching `[research]`/`[style]`/`[ux]`'s existing WARN
  severity, not `[design]`'s LOCK-blocking class. The formula uses ONLY `doc-stats.ps1`'s existing four
  counters - no new file, no new tracked state, no per-story metadata.
- **Out of scope:** an explicit acknowledgement/snooze mechanism for a `[ratchet]` finding the human has
  seen and deliberately accepted (the way `-AcceptShrink` works for R28's ratchet) is NOT pinned here - a
  v2 concern once the WARN exists and proves too noisy or too easy to ignore. Automatically blocking
  `/taskmap` or `/stories` on a `[ratchet]` finding is explicitly NOT proposed (R36 calls for a WARN, not a
  gate, and the human's "keep scoping" answer must stay honored). The threshold numbers are NOT open: C1a
  records **CHOSEN: Option B**, so B's 15/0.15 shipped and C's 20/5x did not. They are still not a promise
  they are final - retuning them is a normal response to a false-positive/false-negative report, not a
  contract change - and `doc-stats.ps1` keeps them as named constants near the top of the `[ratchet]`
  block so a retune is a one-line edit, the same way other WARN thresholds in this file already are
  (e.g. the `>= 5` uncommitted-done threshold at `doc-stats.ps1:595`).

### C2: R37 GitHub Copilot CLI harness contract - hook location, event casing, block semantics, subagent coverage
- **Status: MEASURED 2026-09-29 against GitHub Copilot CLI 1.0.89 on Windows.** Per R37(c) every fact in
  C2 is an empirical measurement against that exact binary, NOT vendor documentation - and on two
  load-bearing points (C2a location, C2c Stop block shape) the documented behavior and the measured
  behavior DISAGREE, with no error either way. **Version stamp: these facts are true OF Copilot CLI
  1.0.89, measured 2026-09-29.** A reader on any later version must re-measure before trusting them.
- **Enforced by `test-kit.ps1`** (R37c's "each load-bearing fact carries a test case"):
  `"copilot-hooks.json is the shape Copilot CLI actually loads"` (C2a + C2b),
  `"dad-guard-copilot converts a BLOCK into Copilot's JSON+exit-0 contract"` (C2c),
  `"uninstall removes the Copilot CLI hook file (sandboxed)"` (R37e teardown).

#### C2a: Config location - USER level only; the DOCUMENTED repo-level path loads nothing
- **Measured:** hooks load ONLY from the user-level dir `%USERPROFILE%\.copilot\hooks\*.json`. The
  documented repo-level location `.github/hooks/*.json` silently loads NOTHING - no error, no log line.
- **Evidence:** controlled comparison - identical files placed in BOTH locations, same event keys,
  `version: 1`, cwd = repo root, tested both before and after the repo had a commit. Only the user-level
  file ever fired.
- **Consequence pinned into the kit:** `install.ps1 -CopilotCli` writes exactly one file,
  `%USERPROFILE%\.copilot\hooks\dad.json` (`install.ps1`'s -CopilotCli step), and never writes `.github/hooks/`.
  An installer that followed the docs would report success and wire a gate that never fires - R22's
  original silent-failure mode wearing a new hat.
- **Teardown (R37e):** `uninstall.ps1` removes that same single file, and only if its contents reference
  our guards, so a same-named third-party file is never deleted (`uninstall.ps1`'s Copilot teardown section). The
  `-CopilotDir` parameter exists so the removal is testable against a sandbox, not the real machine.
- **Qualified 2026-10-01 by C5a (T14.1):** "loads nothing" holds for an UNTRUSTED folder; in a trusted one
  repo-level `.github/hooks/` DO fire. The decision above is unchanged, with a second reason - a repo-level
  copy would double-fire alongside `dad.json` (C2b invariant i).

#### C2b: File shape + event-name casing - PascalCase, registered ONCE
- **File shape (measured):** `{"version":1,"hooks":{"<Event>":[{"type":"command","bash":"...",
  "powershell":"...","timeoutSec":N}]}}`. `version: 1` is REQUIRED. Copilot reads the `bash` and
  `powershell` keys; it does NOT read Claude Code's `command` key, and its parser skips unrecognised keys
  without complaining - so a Claude-Code-shaped file installs cleanly and does nothing.
- **Casing (measured):** Copilot accepts BOTH camelCase and PascalCase event names, but they are NOT
  aliases - each dispatches INDEPENDENTLY. Registering both fires every hook TWICE. They also deliver
  DIFFERENT payload schemas for the same event:
  | registered as | payload fields | tool reported as |
  |---|---|---|
  | camelCase `preToolUse` | `{sessionId, timestamp (epoch ms), cwd, toolName, toolArgs}` | `"powershell"` / `"task"` |
  | PascalCase `PreToolUse` | `{hook_event_name, session_id, timestamp (ISO), cwd, tool_name, tool_input}` | NORMALIZED to Claude Code's vocabulary: `"Bash"` / `"Agent"` |
- **Decision: the kit standardizes on PascalCase, and registers each event exactly once.** Two reasons,
  both load-bearing: the PascalCase payload is the snake_case shape `dad-loopguard.ps1` ALREADY parses
  (so R37a's "one guard, many harnesses" holds with no fork and no translation layer), and
  double-registration would fire the loop guard twice per tool call and corrupt its repeat count - a
  guard that miscounts is worse than no guard.
- **Known ragged edge (pinned as a fact, deliberately unused):** PascalCase `SubagentStart` DOES fire,
  but its payload is NOT normalized - it arrives camelCase with no `hook_event_name` - unlike
  `SubagentStop`, which IS normalized. The kit does not currently use `SubagentStart`; anything that
  starts using it must not assume the C2b PascalCase schema.

#### C2c: Block/deny contract - DIFFERS PER EVENT, and a mismatch fails SILENTLY
- **Measured, `PreToolUse`:** exit code 2 IS honored as a deny. Therefore `dad-loopguard.ps1` works
  UNCHANGED under Copilot - no adapter, no second copy (R37a).
- **Measured, `Stop`:** exit code 2 is IGNORED. Full measured matrix:
  | hook emits | Copilot's behavior |
  |---|---|
  | exit 2 alone | IGNORED - the turn ends |
  | `{"decision":"block","reason":"..."}` on stdout + exit 0 | BLOCKS; the retry arrives with `stop_hook_active=true` |
  | `{"decision":"block","reason":"..."}` on stdout + exit 2 | IGNORED - a nonzero exit is treated as "the hook errored" and stdout is discarded WITH it |
- **The trap this exists to defuse (third row):** `dad-guard.ps1`'s `Block()` already emits the JSON
  decision *and* exit 2 (both on purpose, so whichever a harness honors, the message lands). Under
  Copilot that combination is discarded. Wiring `dad-guard.ps1` to Copilot's `Stop` therefore LOOKS
  correct - right file, right event, right JSON - and silently does nothing: the close-out gates quietly
  go back to being model-optional, with no error to say so.
- **Decision:** a thin adapter, `dad-guard-copilot.ps1`, is the Copilot `Stop` hook. It runs
  `dad-guard.ps1` unchanged on the verbatim stdin payload, keeps its verdict, and re-emits the JSON with
  **exit 0**. `dad-guard.ps1` stays the single source of truth for project detection, git diffing,
  `stop_hook_active` retry release and the fail-open policy (R37a - forking a guard is forbidden).
- **Signature / pre + post:** `dad-guard-copilot.ps1` reads the Stop payload on stdin (Copilot's Stop
  payload already carries the snake_case fields `dad-guard.ps1` reads: `session_id`, `cwd`,
  `transcript_path`, `stop_hook_active`, so no translation is needed - only the exit code differs).
  Post: if inner exit code == 2, write `{"decision":"block","reason":...}` to stdout and `exit 0`;
  otherwise write nothing and `exit 0`. If the inner guard blocked but produced no parsable
  `decision:"block"` JSON, the adapter SYNTHESIZES one from its stdout, so a block can never evaporate
  (`dad-guard-copilot.ps1:62-77`).

#### C2d: Subagent tool-call interception - covered, and attribution works
- **Measured:** Copilot's `PreToolUse` DOES fire for a subagent's OWN tool calls, proven with a unique
  marker string that only the subagent ever issued. This is what qualifies Copilot CLI as a harness at
  all: R37(d) makes per-tool-call interception a REQUIREMENT, not a bonus.
- **Attribution (measured):** the documented payload has no agent field, but a subagent's `PreToolUse`
  carries its OWN `session_id`, distinct from the main session's, and that value EQUALS `agent_id` in the
  matching `SubagentStop`. So subagent tool calls are attributable without any new payload field.
- **Also measured:** the built-in `general-purpose` agent emits NO subagent lifecycle events - a NAMED
  CUSTOM agent is required. Interception still held at nested subagent depth 2.

#### C2e: Offline / BYOK path - keeps the Local resilience mode reachable under Copilot CLI (R37(b))
- **Measured:** `COPILOT_PROVIDER_BASE_URL` activates BYOK, and GitHub authentication is then not
  required; `COPILOT_PROVIDER_TYPE=openai` covers Ollama's OpenAI-compatible endpoint. Verified working
  against this kit's local Ollama with the C2a/C2b/C2c hooks still firing. Under the 2026-10-06 mission
  (S28) this is no longer what puts Copilot CLI in scope - it is a pilot (R37b) - but it is what lets the
  Local resilience mode (R34b) run under it with no GitHub account.

#### C2f: Version drift policy - LOUD at setup, fail-open at runtime
- **APPROVED 2026-09-29.** Everything in C2a-C2e is true of Copilot CLI 1.0.89 and of nothing else. A harness
  that changes any of it breaks the gates SILENTLY (C2c's whole point), so the drift must surface somewhere -
  but drift is a SETUP fact, not a per-turn fact, so it surfaces where setup is inspected and NOWHERE else.
- **Runtime: unchanged, still fails OPEN.** Neither `dad-guard-copilot.ps1` nor `dad-loopguard.ps1` may block,
  warn, or self-check on a version mismatch mid-turn. A guard that blocks on its own uncertainty eventually
  blocks someone for no reason, which would violate C2's fail-open invariant and make the gate noise.
- **Setup: LOUD.** `install.ps1 -CopilotCli` and `dad-doctor` compare the INSTALLED `copilot --version` against
  the measured version and WARN on any mismatch, naming both numbers and telling the reader to re-measure
  C2a-C2e before trusting the gates. A warn, never a hard stop: an unmeasured harness is a known-unknown, not
  a known-broken, and refusing to install would be worse than saying so.
- **One source of truth for the number:** `$CopilotMeasuredVersion` in `install.ps1`. `test-kit.ps1` asserts
  that constant equals the version stamped in THIS contract, so the doc and the code cannot drift apart
  silently - the failure mode this whole contract exists to prevent, applied to itself.
- **Deliberately NOT done yet:** a `harnesses.json` manifest (the kit's usual "never hard-code a list in a
  script" convention, cf. `models.json`). One harness does not justify the scaffolding; the moment a SECOND
  non-Claude-Code harness is added, the constant becomes a manifest and this bullet is the reason why.

#### C2 worked example - the exact file the kit installs, and the exact Stop block flow
- **Worked example (1/2) - `%USERPROFILE%\.copilot\hooks\dad.json` as installed** (source template:
  `copilot-hooks.json`; `install.ps1 -CopilotCli` rewrites the dev-path placeholder
  `C:\Projects\Claude\MCP\DrDad` to the real install root on the PARSED object, because JSON doubles
  backslashes and a text replace would match nothing - see `install.ps1`'s -CopilotCli step):
  ```json
  {
    "version": 1,
    "hooks": {
      "Stop": [
        { "type": "command",
          "bash":       "powershell -NoProfile -ExecutionPolicy Bypass -File \"C:\\Projects\\Claude\\MCP\\DrDad\\dad-guard-copilot.ps1\"",
          "powershell": "powershell -NoProfile -ExecutionPolicy Bypass -File \"C:\\Projects\\Claude\\MCP\\DrDad\\dad-guard-copilot.ps1\"",
          "timeoutSec": 20 }
      ],
      "PreToolUse": [
        { "type": "command",
          "bash":       "powershell -NoProfile -ExecutionPolicy Bypass -File \"C:\\Projects\\Claude\\MCP\\DrDad\\dad-loopguard.ps1\"",
          "powershell": "powershell -NoProfile -ExecutionPolicy Bypass -File \"C:\\Projects\\Claude\\MCP\\DrDad\\dad-loopguard.ps1\"",
          "timeoutSec": 10 }
      ]
    }
  }
  ```
  Every element of that file is a C2 decision: user-level path (C2a), `version: 1` + `bash`/`powershell`
  keys (C2b), PascalCase event names each appearing EXACTLY ONCE (C2b), `dad-guard-copilot.ps1` on `Stop`
  but bare `dad-loopguard.ps1` on `PreToolUse` (C2c - only Stop needs the adapter).
- **Worked example (2/2) - the Stop block flow, traced end to end.** Model tries to end a turn with
  uncommitted work in a DrDad project:
  1. Copilot fires `Stop` -> runs `dad-guard-copilot.ps1`, stdin =
     `{"hook_event_name":"Stop","session_id":"abc123","cwd":"D:\\projects\\DrDad","stop_hook_active":false}`.
  2. The adapter writes that stdin verbatim to a temp file and runs `dad-guard.ps1` with it.
  3. `dad-guard.ps1` decides BLOCK -> stdout `{"decision":"block","reason":"<gate text>"}`, exit **2**.
  4. Adapter sees inner exit 2 -> re-emits `{"decision":"block","reason":"<gate text>"}` on stdout, exit **0**.
  5. Copilot HONORS it (row 2 of the C2c matrix): the turn is blocked and the retry arrives with
     `stop_hook_active=true`, which `dad-guard.ps1` already reads as its release condition.
  Counter-example that MUST stay broken (this is the whole point of the adapter): skip step 4 and let
  `dad-guard.ps1` talk to Copilot directly - identical JSON, but exit 2 -> row 3 of the matrix -> Copilot
  discards stdout with the nonzero exit, the turn ends, and NOTHING is logged.
- **Invariant(s):** (i) exactly ONE registration per event, PascalCase, in exactly ONE file at the
  user-level path - any camelCase duplicate double-fires the guards and corrupts the loop guard's repeat
  count; (ii) `dad-guard.ps1` and `dad-loopguard.ps1` are never copied or forked per harness (R37a) - the
  only per-harness artifacts are the hooks file and `dad-guard-copilot.ps1`; (iii) the adapter FAILS OPEN
  exactly like `dad-guard.ps1` - every error path ends in `exit 0` (allow the stop), because a guard that
  blocks on its own bugs is worse than the problem it solves; (iv) whatever `-CopilotCli` installs,
  `uninstall.ps1` removes (R37e); (v) a hook change only takes effect on Copilot CLI restart, since it
  loads hooks at startup (reported by `install.ps1`'s -CopilotCli step).
- **Out of scope:** other Copilot surfaces (VS Code Copilot Chat, Agents View, cloud coding agent) - see
  `## Out of scope`; `SubagentStart` (fires, but un-normalized per C2b, and unused); any attempt to make
  the camelCase event family work; automatic detection of a Copilot CLI version other than 1.0.89.
- **Open questions returned to the human - NOT decided here, do not implement either way yet:**
  (i) whether `SubagentStart`'s un-normalized payload should be defensively parsed now or left unused.
  Three further questions were listed here and have since been ANSWERED; they are removed rather than left
  for every audit to re-discover as open. Harness-contract DRIFT policy and how the supported version is
  RECORDED/detected at install time are both decided by **C2f** above (LOUD at setup, fail-open at
  runtime, one constant in `install.ps1` asserted by `test-kit.ps1`). Whether a future candidate harness
  must PROVE subagent interception before it may be wired is decided by **R37(d)**'s admission test (the
  MARKER TEST), of which C2d is the worked instance.

### C3: R38(b) gate-decision log - location, line schema, append semantics, rotation, query, proof
- **Status: APPROVED 2026-09-29.** Amended 2026-11-24 (human), S48 and S49: two more writers -
  `dad-status-guard.ps1` (gate id `status-guard`: one `block` line per refusal, nothing when it allows) and
  `proto-check.ps1` (gate id `proto-check`, the `/proto` check). The original text follows. R38(b) names FOUR writers (`dad-loopguard.ps1`, `dad-guard.ps1`'s Stop
  hook, `ratchet.ps1`'s shrink refusal, `close-unit.ps1`'s refusal paths) and ONE record. Per R37(c), a
  writer that disagrees with the schema produces NO error - the line is simply wrong or missing and the
  run looks clean - so the schema is pinned HERE, once, before four callers depend on it.
- **R38(b) records BLOCK decisions plus C3b's `allow` heartbeats - never WARN.** Every block is logged;
  `allow` lines are written only where C3b's per-gate table says (an "armed" line per session for the
  hooks, every invocation for `ratchet`/`close-unit-refusal`), so a quiet week proves the gates ran rather
  than that they were never wired. `doc-stats -Findings`' WARN lines (`[ratchet]`, `[integrity]`,
  `[research]`, ...) are NOT gate decisions and are NOT written to this log: they are already a computed
  artifact with their own home (R24). The `decision` enum is `{allow, block}` and has no `warn` member.
- **Supersedes:** `docs/TASKS.md` T9.1 pinned a provisional schema inside its own task body (a
  `.claude\dad-gates-log.jsonl` location and a five-field line). C3 supersedes it in four places - the
  location (C3a), the `v` and `decision` fields (C3b), the append call (C3c), the query parameters (C3e).
  T9.1-T9.4 must be re-read against C3 before they are worked.

#### C3a: Location - `grades/gates-log.jsonl`, COMMITTED, plus two adjacent globs that must not widen
- **Status: APPROVED 2026-09-29.**
- **Decision:** one file per project at `grades/gates-log.jsonl`, TRACKED BY GIT and committed like any
  other evidence artifact. NOT `.claude\` (gitignored runtime state), NOT `docs/`.
- **Reasoning:** `grades/` is already this kit's committed evidence folder - a grade card records how a
  unit went, a gate log records what the gates did, and the two belong in the same clone. `docs/` was
  rejected on R20 grounds: everything under `LOCALTOOLS_DOCS_DIR` becomes PLAINTEXT in
  `.index/chunks.json`, and a block reason quotes the command that was blocked. `grades/` sits OUTSIDE
  that root (`.mcp.json:6` points `LOCALTOOLS_DOCS_DIR` at `docs` only), so the plaintext-index hazard
  does not reach it at all. `.claude\` was rejected because a record whose entire purpose is DURABILITY
  should not die with a clone.
- **Reason-field pipeline (forced by the committed location), in this exact order:** collapse whitespace
  -> REDACT using `scan-secrets.ps1`'s OWN patterns, replacing each match with `[REDACTED]` -> truncate to
  300 chars. Redaction is not optional and not a new convention: `install-hooks.ps1:73` installs a
  pre-commit hook that runs `scan-secrets.ps1 -Staged -Quiet` and BLOCKS the commit on a finding, so an
  un-redacted credential quoted inside a blocked command line would block `close-unit.ps1`'s own commit -
  the evidence log poisoning the close it exists to be evidence for. Reusing the scanner's patterns keeps
  ONE definition of "secret" in the kit (R20).
- **Two adjacent globs that are safe today only by ACCIDENT - neither may be widened:**
  (i) `ratchet.ps1:88` totals grade-card bytes with `-Filter *_GRADE.md`, so `gates-log.jsonl` is NOT part
  of `gradeBytes`. Widening that filter to all of `grades/` would make a deliberate manual roll (C3d) read
  as a SHRINK and REFUSE the next close (R28).
  (ii) `dad-guard.ps1:153` lists `.json` in `$codeExt` but NOT `.jsonl`, and matching is on
  `GetExtension`, so `.jsonl` can never match. That is what stops the Stop hook's own append from counting
  as an unverified edit on the very turn it reports. Adding `.jsonl` would create a feedback loop in which
  the guard blocks on the log line it just wrote.
  Both facts carry a `test-kit.ps1` assertion, so the accident becomes a guarantee.
- **Worked example (the reason pipeline, end to end).** The loop guard blocks a repeated shell call whose
  raw command line was `curl   -H "Authorization: Bearer <token>"   https://api.example.com/v1/x`:
  1. collapse whitespace -> `curl -H "Authorization: Bearer <token>" https://api.example.com/v1/x`
  2. redact with `scan-secrets.ps1`'s patterns -> `curl -H "Authorization: Bearer [REDACTED]" https://api.example.com/v1/x`
  3. truncate to 300 chars -> unchanged (78 chars)
  and THAT string is what lands in the line's `reason`. (This example deliberately writes `<token>` rather
  than a realistic key literal, because `scan-secrets.ps1` runs over this document too. CAVEAT found at
  T9.1 QA: `scan-secrets.ps1:60` suppresses `<...>` placeholders and no pattern matches `Bearer <token>`,
  so a LITERAL `<token>` would NOT be redacted - step 2 only fires for a STRUCTURAL token such as `ghp_`
  followed by 40 characters. The `test-kit.ps1` assertion therefore builds its token at run time.)
  **Counter-example that MUST stay impossible:** skip step 2, and the credential reaches
  `grades/gates-log.jsonl`; `close-unit.ps1`'s `git commit` is then refused by the pre-commit scanner and
  the unit cannot close, because its own gate log is unstageable.

#### C3b: Line schema + what counts as a gate decision
- **Status: APPROVED 2026-09-29.**
- **Format:** one compact JSON object per line, UTF-8 no BOM, LF. SEVEN fields, all REQUIRED - always
  present, empty string when not applicable, so a consumer never has to test for a missing key:
  | field | type | meaning |
  |---|---|---|
  | `v` | int | schema version, currently `1`. Four writers and a committed file that is never migrated. |
  | `ts` | string | UTC, MILLISECOND precision, `yyyy-MM-ddTHH:mm:ss.fffZ`. C4 windows on this. |
  | `gate` | string | short id. Seven: `loop-guard`, `dad-guard-stop`, `ratchet`, `close-unit-refusal`, `status-guard` and `proto-check` (both added 2026-11-24), `gates-log` (C3d's genesis record). NOT a closed enum - a future gate may add its own. |
  | `decision` | string | `allow` or `block`. No `warn` member (see the C3 header). |
  | `tool` | string | the harness tool name when the gate's payload has one (`loop-guard` does, e.g. `Bash`); `""` otherwise. |
  | `reason` | string | human-readable, through C3a's collapse -> redact -> truncate(300) pipeline. |
  | `session` | string | the harness session id when the caller has one (`loop-guard`, `dad-guard-stop`); `""` for `ratchet`/`close-unit-refusal`, which run as plain subprocesses, never as hooks. |
- **Decision - WHAT GETS A LINE (the load-bearing half).** A deny-only log cannot distinguish "no
  violations this week" from "the hook was never wired", which is the exact confusion R38 exists to end -
  and it also fails S9's own AC2 ("filterable by gate id / DENY-ONLY"), which is unsatisfiable with no
  `decision` field. Logging EVERY evaluation was rejected on MEASURED grounds: `dad-loopguard.ps1` runs
  before every tool call and its own design already rejects a ~500ms-per-call full JSON parse (hence its
  regex-only stdin read), so a `powershell -File` spawn per tool call would be far worse. The pinned
  middle, per gate:
  | gate | writes |
  |---|---|
  | `loop-guard` | ONE `allow` "armed" line on the session's FIRST invocation, then every `block` |
  | `dad-guard-stop` | ONE `allow` "armed" line on the session's FIRST Stop, then every `block` |
  | `ratchet` | EVERY invocation - `allow` on a clean pass, `block` on a shrink refusal |
  | `close-unit-refusal` | EVERY invocation - `allow` on a clean close, `block` per refusal site |
  | `status-guard` | ONE `block` per refusal; nothing on an allowed edit (recorded 2026-12-05 (human), as built) |
  | `proto-check` | EVERY run - `allow` on green or yellow, `block` on red (recorded 2026-12-05 (human), as built) |
- **The heartbeat is nearly free:** `dad-loopguard.ps1:44` ALREADY keeps per-session streak state under
  `$env:TEMP\dad-loopguard`, so "no state file for this session yet" IS the first-call signal. No new
  state, no new file, one extra branch.
- **Worked example (three lines from one session, exactly as written):**
  ```
  {"v":1,"ts":"2026-09-29T14:02:11.004Z","gate":"loop-guard","decision":"allow","tool":"","reason":"armed","session":"abc123"}
  {"v":1,"ts":"2026-09-29T14:07:48.517Z","gate":"loop-guard","decision":"block","tool":"Bash","reason":"BLOCKED: 4th consecutive identical command: dir \"D:\\src\\cms\" 2>nul","session":"abc123"}
  {"v":1,"ts":"2026-09-29T14:31:02.880Z","gate":"ratchet","decision":"allow","tool":"","reason":"no shrink (tests 61, stories 14, tasks 40)","session":""}
  ```
  What this buys, stated plainly: `-Query -Decision block` over a whole week returning ZERO lines now
  MEANS something, because the `allow` heartbeats prove the gates were armed and ran. Under a deny-only
  schema the same empty result is indistinguishable from a dead hook.

#### C3c: Append semantics with concurrent writers
- **Status: APPROVED 2026-09-29.**
- **Decision (REVISED 2026-09-29):** `New-Object System.IO.FileStream($path, [IO.FileMode]::OpenOrCreate,
  [System.Security.AccessControl.FileSystemRights]::AppendData, [IO.FileShare]::ReadWrite, 4096,
  [IO.FileOptions]::None)` and ONE `Write` of the complete UTF-8 line including its trailing LF.
  `FileMode.Append` is REJECTED BY NAME, like `AppendAllText`: see Reasoning.
  Bounded retry on a sharing violation - 3 attempts at 40 / 80 / 160 ms with jitter - then give up,
  swallow, and `exit 0`, still failing OPEN.
- **Reasoning:** `[System.IO.File]::AppendAllText` (T9.1's draft) opens with `FileShare.Read`. A second
  writer - `dad watch` in another terminal, a subagent's hook, `close-unit.ps1` running while a Stop hook
  fires - takes a sharing violation, T9.1's blanket try/catch swallows it, and THE LINE IS SILENTLY LOST.
  That is precisely the failure class this requirement exists to eliminate, reintroduced by the mechanism
  meant to end it. `FileMode.Append` (this contract's first pin) is ALSO wrong, found by measurement at
  T9.1 QA: on .NET Framework (PS 5.1) it seeks to EOF ONCE at open and writes at that private position, so
  two handles opened close together write at the SAME offset and one line silently overwrites the other
  (two processes x 12 appends gave 19-23 of 24 lines, no exception swallowed). `FileSystemRights.AppendData`
  gives true append-only semantics - the OS positions every write at the current EOF (24/24 on repeated
  runs). `FileShare.ReadWrite` plus a single sub-4KB `AppendData` write lets concurrent writers interleave
  whole LINES and never fragments. A named machine-wide Mutex was considered and rejected: correct, but it
  introduces a lock a hung process can hold, inside a hook that must never hang.
- **INVARIANT: one line must be UNDER 4096 BYTES.** This is what makes C3a's 300-char `reason` truncation
  LOAD-BEARING rather than cosmetic - the truncation is what keeps the single-write atomicity argument
  true. It may not be raised without revisiting this decision.
- **Worked example (this is the `test-kit.ps1` assertion):** start two `dad-gates-log` appends within the
  same 5 ms window against one sandbox - one `ratchet` block, one `loop-guard` block. EXPECTED: the file
  contains EXACTLY 2 lines, each independently parseable by `ConvertFrom-Json` with all seven C3b keys
  present; their ORDER is unspecified and must NOT be asserted. Counter-example the case exists to catch:
  1 line (one writer's line lost), or 2 lines one of which is a truncated fragment of the other. The
  shipped `test-kit.ps1` case is the harder form - two processes x 12 appends must yield exactly 24 lines -
  because a 2-line race passes by luck under `FileMode.Append` and only a burst exposes it.

#### C3d: Rotation - MANUAL only, with a genesis record; no automatic roll, ever
- **Status: APPROVED 2026-09-29.**
- **Decision:** the log NEVER rolls itself. Nothing in the kit renames, trims or truncates
  `grades/gates-log.jsonl`. Instead:
  - `dad-doctor` REPORTS the log's size, line count and newest-entry age, and WARNs past 5 MB, naming the
    manual roll as the fix.
  - Rolling is a HUMAN renaming the file (convention: `grades/gates-log-<yyyy-MM-dd>.jsonl`).
  - The next append finds no `gates-log.jsonl`, creates it, and writes a GENESIS RECORD as its first line.
- **Why no automatic roll:** for a COMMITTED file, a size-triggered roll bounds the working-tree file but
  NOT the repository - git keeps every blob - so the roll's main benefit evaporates while its main cost
  remains. An append-only evidence record that silently discards its own history is the wrong shape for
  committed evidence.
- **The genesis record is a NORMAL JSONL line, not a comment header** - `gate: "gates-log"`,
  `decision: "allow"`. Deliberate: C3e pins stdout as VERBATIM JSONL, and a `#` preamble would break every
  `ConvertFrom-Json` consumer on the very first line of the file.
- **Predecessor discovery needs no stored state:** on creation, scan `grades/` for other
  `gates-log*.jsonl` and name the NEWEST one in the reason, with its line count and date span. If there is
  none, say so plainly. A genesis record is written on ANY fresh log, INCLUDING a brand-new project, so a
  reader can always tell a complete history from a continuation.
- **The gate log is NOT a ratcheted surface (R28).** A deliberate roll must never read as a shrink - which
  is exactly what C3a(i) protects by keeping `ratchet.ps1:88`'s `*_GRADE.md` filter narrow.
- **Worked example (both genesis forms, verbatim).** After a human renames a 12,481-line log to
  `grades/gates-log-2026-04-02.jsonl`, the next append creates the file and writes:
  ```
  {"v":1,"ts":"2026-09-29T14:02:11.004Z","gate":"gates-log","decision":"allow","tool":"","reason":"log created; prior history in grades/gates-log-2026-04-02.jsonl (12,481 lines, 2026-04-02..2026-09-29)","session":""}
  ```
  On a brand-new project with nothing to find, the same code writes:
  ```
  {"v":1,"ts":"2026-01-08T09:14:03.221Z","gate":"gates-log","decision":"allow","tool":"","reason":"log created; no prior history found - this log begins here","session":""}
  ```

#### C3e: Query contract - machine-clean stdout
- **Status: APPROVED 2026-09-29.**
- **Signature:** `dad-gates-log.ps1 -ProjectDir <dir> -Query [-Gate <id>] [-Decision <allow|block>]
  [-Since <datetime>] [-Last <n>] [-Count]`. Filters compose with AND.
- **Post-conditions:** stdout is VERBATIM JSONL and nothing else - one matching line per matching line,
  unmodified. Any human-facing note (for example "no gate log yet") goes to STDERR. `-Count` prints a bare
  integer, and prints `0` for a missing or empty log. ALWAYS `exit 0`. Because C3d has no automatic roll,
  `-Query` reads the CURRENT file only - there are no `.1` generations to chain, and a rolled-away
  predecessor is queried by pointing `-ProjectDir`/the path at it directly.
- **Three T9.1 defects this fixes:**
  (i) T9.1 used `-Gate` to APPEND and `-FilterGate` to QUERY, so the obvious invocation
  `-Query -Gate ratchet` was silently IGNORED and returned EVERY line - a wrong answer with no error.
  `-FilterGate` is DROPPED; `-Gate` is the filter in query mode.
  (ii) T9.1 printed "no gate log yet" to STDOUT, while T10.1 counts returned lines as gate interventions -
  so an EMPTY log could be counted as one intervention. Human notes now go to stderr.
  (iii) T9.1 had no deny-only filter, leaving S9's AC2 unsatisfiable. `-Decision block` is it.
- **Worked example (against the C3b three-line log above):**
  ```
  > dad gates-log -ProjectDir . -Query -Decision block -Since 2026-09-29T14:00:00Z -Count
  1
  > dad gates-log -ProjectDir . -Query -Gate ratchet
  {"v":1,"ts":"2026-09-29T14:31:02.880Z","gate":"ratchet","decision":"allow","tool":"","reason":"no shrink (tests 61, stories 14, tasks 40)","session":""}
  > dad gates-log -ProjectDir <fresh sandbox with no log> -Query -Count
  0
  ```

#### C3f: Proving the LOG ITSELF is wired - runtime silent, proof at smoke time
- **Status: APPROVED 2026-09-29.**
- **Decision:** the same split C2f pinned for version drift. **RUNTIME stays silent and fail-open:** no
  writer may block, warn, or self-check on a failed append mid-turn. **PROOF moves to smoke/setup time:**
  - `dad gates-smoke` (R38a, shipped as S8) gains a FOURTH assertion - after provoking each gate in its own
    throwaway fixture, assert that a matching `"decision":"block"` line landed in that fixture's
    `grades/gates-log.jsonl`. If not, report `SILENT-FAIL "<gate>-log"` and exit non-zero, exactly like its
    existing three gate assertions.
  - `dad-doctor` additionally reports the newest-line age of a project's log, alongside C3d's size/count.
- **Reasoning:** without this, the one thing that can still fail silently is the WRITER WIRING itself.
  Concretely: `dad-loopguard.ps1` has never read `cwd` - it extracts only `session_id`, `tool_name` and
  `tool_input` (`dad-loopguard.ps1:300`) - T9.2 proposes adding a `cwd` regex and SKIPPING the log call
  when it comes back empty, and T9.4's tests supply `cwd` themselves. If the real payload does not carry
  `cwd`, the loop guard never logs, every test still passes, and the log looks clean. That is C2c's trap
  wearing a third hat.
- **PREREQUISITE MEASUREMENT (blocks T9.2):** confirm whether Claude Code's real `PreToolUse` payload
  carries `cwd`, measured against the installed binary and recorded in C2b's measured-table style with a
  `claude --version` stamp. Vendor documentation is a starting hypothesis, not a source of truth (R37c).
  If it does NOT, the fallback - a machine-level log, or resolving the project another way - is a NEW
  decision to be taken then; it is deliberately not pre-decided here.
- **This REOPENS S8, which is currently DONE/closed.** The fourth assertion is new scope against a closed
  story: route it as a follow-up unit rather than silently editing a closed story's acceptance criteria.
- **Worked example (what a wired-but-unlogged gate looks like):**
  ```
  gates-smoke: loop-guard INTERCEPTED (logged), ratchet-close-refusal INTERCEPTED (logged),
               dad-guard-stop INTERCEPTED (NOT LOGGED) -> SILENT-FAIL "dad-guard-stop-log"
  exit 1
  ```
  The gate itself fired correctly in that trace; only its evidence did not land. Under R38 that is still a
  failure, because a gate that cannot be shown to have fired is not a gate.

- **Invariant(s) (all C3 sub-decisions):** (i) logging NEVER changes a gate's own verdict or exit code -
  every writer's log call is best-effort and every failure path ends in the gate's original behaviour
  (R22/R28/R32 all fail open on their own bugs; a logging bug must not become a new way for a real gate to
  misbehave). (ii) `reason` is ALWAYS redacted before it is written (C3a) - there is no unredacted path.
  (iii) one line is always under 4096 bytes (C3c). (iv) the log is append-only from the kit's side; only a
  human ever renames it (C3d). (v) the log is NOT a ratcheted surface (R28) and is NOT counted in
  `gradeBytes` (C3a-i). (vi) `-Query` stdout is machine-parseable JSONL with no prose (C3e).
- **Out of scope:** a cross-project or per-machine aggregate log (each project owns its own file); any
  automatic rotation, trimming or compaction (C3d); `grade-trends.ps1`/`/retro` actually CONSUMING the log
  (S9 AC3 requires only that it CAN be read as a data source - a plain, documented JSONL file at a fixed
  path satisfies that, and no `grade-trends.ps1` change is in scope); a schema migration path for `v: 2`
  (the field exists so one is possible, not because one is planned); logging `doc-stats` WARN findings
  (see the C3 header).

### C4: R38(c) run summary - tokens, session discovery, scope boundary, files touched
- **Status: APPROVED 2026-09-29.** Pinned as a SEPARATE top-level contract rather than as C3g-C3j: R38(b)
  is a data FORMAT with four writers; R38(c) is a single CONSUMER script with its own sourcing and its own
  open measurement, and the two are cited by different tasks (T9.x cite C3, T10.x cite C4). An id exists to
  be cited - "per C3" pointing at ten sub-decisions spanning two unrelated scripts stops being a pointer.
- **Supersedes:** `docs/TASKS.md` T10.1's in-task sourcing pins in three places - tokens (C4a), the
  missing-`-StartTime` behaviour (C4b/C4c) and the files-touched definition (C4d).

#### C4a: Tokens - CONDITIONAL on a measurement; never a fabricated number, never an unmeasured denial
- **Status: APPROVED 2026-09-29** (conditional pin; the measurement that resolves it is a named follow-up
  task, and until it returns `dad-run-summary.ps1` prints the fallback line WITH its reason).
  **RESOLVED 2026-09-30 by T10.6's measurement - see the MEASURED stamps at the end of this section.**
- **Decision:** the token figure is MEASURED-OR-NAMED, stamped per harness and per version:
  - measured YES -> `dad-run-summary.ps1` streams the session transcript, sums input / output / cache
    tokens over entries at or after the window start, and prints the number WITH its source and the
    version it was measured against.
  - measured NO, or transcript missing, or a non-Claude harness -> print the fallback line NAMING THE
    REASON. An honest gap that says WHY is a finding; a bare "not available" is an assertion.
- **Why not simply pin "not available" (T10.1's draft):** T10.1 justified that line by grepping this kit's
  own `.ps1` files for token/usage parsing. That evidence proves THE KIT does not read it - a different
  claim from THE DATA IS ABSENT. Direct evidence in this repo points the other way: `dad-guard.ps1:63`
  documents that the Stop payload carries `transcript_path`, and `dad-guard.ps1:76-77` OPENS that file
  (`Test-Path` + `Get-Item ... CreationTimeUtc`) to derive session start. The transcript is a local file
  this kit already touches. Pinning "not available" without opening it would be accepting an assertion a
  script can settle - which this document forbids in its own words (R24: "never accept an assertion a
  script can settle").
- **Two facts the pin carries regardless of the outcome:** (i) the number is HARNESS-specific - Copilot
  CLI (R37) has no Claude Code session transcript at all, so on that harness the fallback line is the
  correct and PERMANENT answer, not a gap; (ii) it is BACKEND-specific - whether an Ollama-proxied response
  populates a usage field at all is itself unmeasured, so R1 (local) and R34(b) (cloud) must BOTH be
  measured and neither generalised from the other.
- **The measurement task carries:** both backends, the exact transcript path measured, the field names
  found, and a `test-kit.ps1` assertion tying the stamped version constant in the script to the version
  recorded in this contract - the same doc-and-code-cannot-drift device C2f pinned for the harness version.
- **Worked example (both branches; each names its provenance):**
  ```
  [run-summary] tokens: 412,300 in / 38,914 out / 1,204,880 cache read
                (source: transcript abc123.jsonl, 214 assistant entries, Claude Code <measured version>)
  [run-summary] tokens: not available (harness=copilot-cli: no session transcript is exposed to project tooling)
  [run-summary] tokens: not available (transcript path recorded but file missing: .claude\.dad-session.json -> C:\...\abc123.jsonl)
  ```
  The third form is the one that matters most: it is still an honest gap, and it names a cause a human can
  act on, instead of collapsing three different situations into one unfalsifiable sentence.
- **MEASURED (T10.6, 2026-09-30) - the outcome of the conditional pin.** The stamp lines below are what
  `test-kit.ps1`'s drift case parses (`MEASURED <date> against Claude Code <version>`); the script's
  `$MeasuredClaudeCodeVersion` must equal the first.

  MEASURED 2026-09-30 against Claude Code 2.1.285

  Cloud (R34b): assistant entries in the session transcript carry `message.usage.input_tokens`,
  `output_tokens`, `cache_read_input_tokens` and `cache_creation_input_tokens` (plus `service_tier`,
  `iterations`, `speed` and others), on 219 of 219 assistant entries in the measured transcript. Models seen
  in the corpus: `claude-sonnet-5-5`, `claude-opus-5-5`, `claude-haiku-4-5-20251001` and earlier ids.

  MEASURED-LOCAL 2026-09-30 against Claude Code 2.1.191 (backend R1, Ollama, model `qwen3-coder-next-cc`)

  Local (R1): the same usage fields are populated (`cache_read_input_tokens` measured as 0), taken from an
  EXISTING transcript written by Claude Code 2.1.191. The usage fields of a fresh local run on 2.1.285 are
  UNMEASURED, so the local figure carries its OWN version constant, `$MeasuredLocalClaudeCodeVersion`, and is
  never stamped with the cloud version (fact (ii) above). **CORRECTED 2026-10-01 (S16 / T16.1, measured
  2026-09-30 on 2.1.285):** this paragraph used to say 2.1.285 "rejected an unmapped local model id
  (`--model qwen3-14b-cc`)". It does not - see the S16 amendment below.
- **Counting rule (measured, and load-bearing):** Claude Code writes ONE transcript entry PER CONTENT BLOCK,
  so a single API message appears as several entries sharing one `message.id`. Usage is identical across
  those entries on the cloud backend (a naive sum over-counts about 1.8x) and, on the local backend,
  `output_tokens` can GROW across streamed partials of one message (a naive sum over-counts about 1.6x).
  The figure is therefore the per-field MAX over each `message.id`, never a sum over entries, and the
  printed entry count is the number of DEDUPED messages: "N assistant entries" means N messages.
- **Mixed and foreign transcripts:** an assistant entry whose model is neither `claude-*` nor a `-cc` name
  in `models.json`, a `<synthetic>` entry, or an entry without usage is SKIPPED, and a transcript lacking
  the `version`/`sessionId` stamp (another harness) yields the reasoned fallback line, never a number. A
  transcript that mixes measured and skipped entries understates the total, so the script must COUNT the
  skipped-as-unmeasured entries and name that count on the tokens line rather than staying silent.
- **S16 amendment - local models on Claude Code 2.1.285 (T16.1, measured 2026-09-30; record:
  `grades/S16_GRADE.md` "Measured-facts record (T16.1)"; Windows 11 Pro 10.0.26200, Ollama 0.34.0).**
  Headless only; the interactive rows (`/model`, interactive `claude --model`, the model-switch script) are
  NEEDS HUMAN and unmeasured.
  1. **Warning, not rejection.** `claude -p ... --model qwen3-14b-cc` exits 0 and answers; the catalog text
     ("isn't described by this version's model catalog ... `[claude-code:unrecognized_model]`") is a
     WARNING. A base tag (`--model qwen3:14b`) behaves the same.
  2. **Precedence.** User `settings.json` `env.ANTHROPIC_MODEL` OVERRIDES a process `ANTHROPIC_MODEL` (row a:
     process `qwen3-14b-cc`, user settings `claude-sonnet-5-5` -> exit 1 naming `claude-sonnet-5-5`); with the
     user source excluded (`--setting-sources project,local`) the same call succeeds; a project
     `.claude/settings.json` env beats the user one. That was T10.6's failure: the machine was in cloud/hybrid
     mode, so the user setting held a cloud id. Kit probes therefore pass `--model <-cc name>`.
  3. **"Local model resolves" (R40d) means:** with per-process `ANTHROPIC_BASE_URL=http://localhost:11434`
     and a dummy `ANTHROPIC_AUTH_TOKEN`, `claude -p "<tiny prompt>" --max-turns 1 --model <-cc name>
     --output-format json` exits 0, its JSON `result` is non-empty, and `modelUsage` is keyed by the `-cc`
     name. `unrecognized_model` is a WARN, never a FAIL. Ollama unreachable -> SKIP, never a pass.
     S17 implements this in `harness-versions.ps1` `Test-LocalModelResolves` (adding
     `--setting-sources project,local`).
  **Worked example (row e):** `claude -p "Reply with the single word: pong" --max-turns 1 --model
  qwen3-14b-cc --output-format json --setting-sources project,local` -> exit 0, `result` = `"pong"`,
  `modelUsage` has the key `"qwen3-14b-cc"`, and `ollama ps` shows `qwen3-14b-cc` loaded 100% GPU -> PASS
  (the local model answered, not a cloud fallback).
  **Where S17 differed from this text - DECIDED 2026-10-01, chosen by the human (OPEN-4).**
  (a) **Model = the `fast` alias (option A).** R40(d) is amended to "a local -cc model (the `fast` alias)",
  matching `harness-versions.ps1`: S16 measured that resolution is model-independent, and `fast` is the
  cheapest to load. Rejected: B, probe "the configured" alias - costs a bigger model load and proves nothing
  more, since resolution does not depend on which `-cc` name is asked.
  (b) **stderr is CAPTURED and the WARN is PRINTED (option A).** The probe must capture the `claude` call's
  stderr and, when it contains `unrecognized_model`, print one line
  `[harness] local model <cc>: WARN unrecognized_model (Claude Code assumes a 200000 context window;
  Ollama serves <ctx>)` while the result stays a PASS (WARN, never FAIL); it must never discard stderr, and
  other stderr content does not change the outcome. **The SOURCE of `<ctx>` - DECIDED 2026-10-03, chosen by
  the human (OPEN-4(b), `<ctx>`):** the local Ollama's `/api/show` for the model's `-cc` name. `<ctx>` = the
  LOWER of (i) the integer on the `num_ctx` line of the response's `parameters` text and (ii) the integer at
  `model_info` key `<arch>.context_length`, where `<arch>` is the value of `model_info` `general.architecture`;
  it is printed as a plain integer. It is `unknown` - never a guess, never the manifest `numCtx` - when Ollama
  is unreachable (including the `DAD_SMOKE_OLLAMA=down` test seam), the `/api/show` call fails or times out
  (3 seconds, the same bound as the reachability check), the response is not JSON, or either value is missing or not a positive integer. The lookup never changes
  the outcome: the WARN stays a WARN and the check stays PASS in every case (no FAIL from the ctx lookup).
  `models.json` `numCtx` is NOT a proxy (65536 configured while S16 measured 40960 served). The min() rule
  rests on ONE measured model, where `num_ctx` > `context_length` (65536 > 40960) and the lower value is the
  one S16 measured as served; it is therefore stated as the rule, not as a universal law. Before this
  decision the WARN carried `unknown` unconditionally; it now carries the derived number, and `unknown` only
  in the cases above. Reason for (b): that warning is the only visible trace of the context-window
  hazard in Open (ii) below. Rejected: B, keep discarding stderr - a WARN nobody can see is exactly the
  silent outcome R40 ("never a silent one") forbids.
  **DONE 2026-10-03 via S24:** `Test-LocalModelResolves` no longer discards stderr - it keeps it via a temp
  file and prints the WARN line while the result stays PASS; other stderr content does not change the
  outcome; an unreachable Ollama gives SKIP, and a skipped local-model check is named in the final smoke line
  (`[harness] <name> smoke check passed (local-model check SKIPPED: <reason>)`), never a bare pass. The S24
  code first printed `unknown` for `<ctx>`. **The 2026-10-03 source rule above is DONE via S24 / T24.5 and
  T24.6 (commits 5980965 and 1a90092):** `Get-OllamaServedContext` reads the lower of `num_ctx` and
  `<arch>.context_length` from `/api/show`, and the WARN prints it, with `unknown` only on the failure cases
  above; the `DAD_SMOKE_OLLAMA_SHOW` seam keeps every test free of network calls. (Corrected 2026-10-08: this
  paragraph used to say the rule was "not yet implemented".)
  **Worked example:** row (e) above (`fast` = `qwen3-14b-cc` in `models.json`), whose stderr carries
  `[claude-code:unrecognized_model]` -> exit 0, `result` `"pong"`, `modelUsage` key `"qwen3-14b-cc"`. The
  `<ctx>` lookup (measured on this machine 2026-10-03, Ollama 0.35.0): `/api/show` for `qwen3-14b-cc` returns
  `parameters` containing `num_ctx 65536` and `model_info` `general.architecture` = `qwen3`,
  `qwen3.context_length` = 40960 -> `<ctx>` = min(65536, 40960) = 40960, which equals what S16 measured as
  served -> the probe prints `[harness] local model qwen3-14b-cc: WARN unrecognized_model (Claude Code
  assumes a 200000 context window; Ollama serves 40960)` and scores PASS. Second row: the same run, but the
  `<ctx>` lookup finds Ollama down -> `[harness] local model qwen3-14b-cc: WARN unrecognized_model (Claude
  Code assumes a 200000 context window; Ollama serves unknown)`, still PASS. The same run with empty stderr
  scores PASS and prints no WARN line. Interplay with item 3: an Ollama unreachable when the probe STARTS
  gives SKIP and no `claude` call, so no WARN line at all; the `unknown` row is what the `<ctx>` lookup itself
  yields whenever it finds Ollama unreachable (live, or forced by `DAD_SMOKE_OLLAMA=down`).
- **Open:** (i) local usage fields on 2.1.285 - re-measuring is NO LONGER BLOCKED (the local run succeeds,
  amendment item 1); it is simply UNMEASURED. Until someone measures it the local stamp stays at 2.1.191,
  and `test-kit.ps1`'s drift case must compare BOTH constants to their stamps and must not pass merely
  because a stamp is absent. (ii) **Context-window risk (open, not a measured failure):** Claude Code assumes
  a 200000-token window for an unrecognised model (`modelUsage` `contextWindow` 200000) while Ollama serves
  the `-cc` model at ctx 40960, so auto-compact keyed to 200k could let a long local session overrun the real
  window. How it fails, if it does, is unmeasured; the warning text names `CLAUDE_CODE_MAX_CONTEXT_TOKENS`
  and a `modelOverrides`/`behavesAs` mapping as knobs - none is tried or chosen here.

#### C4b: Session discovery - the Stop hook records what only it can see
- **Status: APPROVED 2026-09-29.**
- **Decision:** `dad-guard.ps1`'s Stop hook writes `{session_id, transcript_path, first_seen_utc}` ONCE
  per session to `.claude\.dad-session.json`. Any later plain subprocess - `dad-run-summary.ps1`,
  `publish-run.ps1` - reads it to find both the session clock and the transcript. `-StartTime` and
  `-TranscriptPath` remain explicit overrides and always win.
- **Reasoning:** the Stop hook is the ONLY place in the kit that ever sees `transcript_path`, and it
  already parses and opens it (`dad-guard.ps1:76-77`). This is therefore ONE EXTRA WRITE of data already
  in hand, not a new discovery mechanism. Scanning `~/.claude/projects/` for the newest JSONL was
  rejected: it guesses the session by mtime and picks the wrong one whenever two sessions share a project.
- **This file is EPHEMERAL RUNTIME STATE, and therefore correctly lives in gitignored `.claude\` -
  deliberately NOT in `grades/`.** It is a pointer to a machine-local transcript, valid only on the machine
  that wrote it and only while that transcript exists. It is not evidence, and committing it would put a
  dead absolute path into every clone. The split IS the point: C3a's log is evidence and is committed;
  this is state and is not.
- **Worked example:** `.claude\.dad-session.json` after the first Stop of a session:
  ```json
  {"session_id":"abc123","transcript_path":"C:\\Users\\me\\.claude\\projects\\D--projects-DrDad\\abc123.jsonl","first_seen_utc":"2026-09-29T13:38:07.412Z"}
  ```
  `dad-run-summary.ps1` invoked with no `-StartTime` then windows from `2026-09-29T13:38:07.412Z` and
  labels that figure `source: session start` (C4c).
- **Clarifications (from T10.5, 2026-09-30):**
  - **A different `session_id` REPLACES the pointer** with a fresh `first_seen_utc`. The pointer is to the
    CURRENT session; "ONCE per session" means the SAME session id never rewrites its own
    `first_seen_utc`. The alternative (keep the first session's pointer) would point every later summary
    at a stale transcript.
  - **One pointer per project directory, so two concurrent sessions in one project overwrite each other**
    (last Stop wins). That is a known limit of a single-file pointer, not a defect; the summary then
    windows from whichever session stopped last, and the `source: session start` label says which pointer
    it used. The remedy for a precise window is the explicit `-StartTime` / `-TranscriptPath` override.
  - **Written only for a DAD project and only when both `session_id` and `transcript_path` are present**
    (never under `-Check`/`-Ack`, never on the `stop_hook_active` retry pass), best-effort, and it can never
    change the Stop hook's verdict or exit code.

#### C4c: Scope boundary - caller-supplied, with a LABELLED session-start fallback
- **Status: APPROVED 2026-09-29.**
- **Decision:** NO marker file and NO `-Start` mode. The orchestrator prose of T10.2 (`/build` captures a
  git ref + timestamp baseline at Gate 3) and T10.3 (`/audit` captures one at audit start) stands as
  drafted. What makes the prose path safe is its composition with C4b:
  - `-StartTime` / `-SinceCommit` supplied -> use them; every figure's provenance reads `caller-supplied`.
  - either absent -> fall back to `.dad-session.json`'s `first_seen_utc`, and to the git HEAD as of that
    time for the commit range; provenance reads `session start`.
  A forgotten `-StartTime` therefore yields a LABELLED DEFAULT window, not a silently wrong one.
- **C4 INVARIANT - EVERY PRINTED FIGURE NAMES ITS PROVENANCE:** one of `source: caller-supplied`,
  `source: session start`, `source: git range`, `source: gate log`, `source: transcript`,
  `source: doc-stats -Findings`. This is R23's provenance thesis - a corpus without provenance fails the
  same way code without a build does, because six weeks later nobody can tell where a number came from -
  applied to RUN COST. It is the rule that makes the prose boundary acceptable: a number whose origin is
  printed beside it cannot be quietly mistaken for a different number, and a wrong window announces itself
  instead of being believed.
- **Worked example (the full summary, both boundary paths).** `/build` scope, baseline supplied:
  ```
  [run-summary] wall-clock: 42m 11s                              (source: caller-supplied -StartTime 2026-09-29T14:02:00Z)
  [run-summary] files touched: 14 (11 committed, 3 uncommitted)  (source: git range 77bf021..HEAD + working tree)
  [run-summary] findings: 2                                      (source: doc-stats -Findings)
  [run-summary] gate interventions: 1 block, 2 armed             (source: gate log, grades/gates-log.jsonl)
  [run-summary] tokens: not available (harness=copilot-cli: no session transcript is exposed to project tooling)
  ```
  **Gate-intervention counting (from T10.1, 2026-09-30):** `block` = every log line with decision `block`
  (all gates); `armed` = decision `allow` AND reason exactly `armed`. The genesis line (C3d) and the
  every-invocation `allow` lines of `ratchet` and `close-unit-refusal` (C3b) count as NEITHER. A close that
  passes `-AcceptShrink` still writes a `ratchet` block line (ratchet does not know the flag), so it counts
  as an intervention - deliberately: an accepted shrink is exactly what a reader of the summary should see.
  The same run with `-StartTime`/`-SinceCommit` forgotten changes exactly two things - the window and the
  label, never the silence:
  ```
  [run-summary] wall-clock: 1h 06m 04s                           (source: session start, .claude\.dad-session.json first_seen_utc 2026-09-29T13:38:07Z)
  [run-summary] files touched: 19 (16 committed, 3 uncommitted)  (source: git range 4a1c9f2..HEAD + working tree, HEAD at session start)
  ```

#### C4d: Files touched - committed AND uncommitted, reported SPLIT
- **Status: APPROVED 2026-09-29.**
- **Decision:** the union, deduplicated by path, of `git diff --name-only <since>..HEAD` (committed),
  `git diff --name-only <since>` (tracked but uncommitted) and `git ls-files --others --exclude-standard`
  (untracked), printed SPLIT: `files touched: 14 (11 committed, 3 uncommitted)`. NO extension filter and
  NO directory filter - the summary is descriptive, not a gate.
- **Reasoning:** T10.1's committed-range-only definition reports the wrong number for exactly the run this
  kit exists to catch. R22's motivating failure - a 7,115-line `/build` that made 106 file edits and ZERO
  shell calls, never committed, and left 47 dirty files - would print `files touched: 0`: the worst
  possible answer from the summary whose entire job is making a run's cost visible. The UNCOMMITTED half is
  the half that correlates with every failure R22 and R28 exist for, so it may not be invisible; and
  splitting rather than merging the two is what makes the pathology legible at a glance.
- **Worked example (the R22 run, scored both ways):** this contract prints
  `files touched: 47 (0 committed, 47 uncommitted)   (source: git range <baseline>..HEAD + working tree)`,
  where T10.1 as drafted prints `files touched: 0`. A reader of the first line knows immediately what went
  wrong; a reader of the second concludes the run did nothing.

- **Invariant(s) (all C4 sub-decisions):** (i) every printed figure names its provenance (C4c) - a number
  without a source is a defect, not a formatting preference. (ii) `dad-run-summary.ps1` NEVER fabricates a
  figure it cannot source, and never prints a bare "not available" without a reason (C4a). (iii) it is
  READ-ONLY - it computes and prints, it writes no project state and takes no action on what it finds.
  (iv) it never blocks anything: a summary is a report, and no gate depends on it.
- **Out of scope:** a per-run HTML or markdown artifact (the summary is console output relayed by the
  orchestrator; `publish-run.ps1` remains the mechanism for a committed run receipt); cost in CURRENCY
  (tokens are the unit, and a price table would be a second thing to keep true); attributing figures to
  individual subagents (R32 - a subagent is an unobservable region; the summary is per SCOPE); a
  cross-run trend view of these figures (that is `/retro`'s territory, R27, once the data exists).
#### C4e: Tokens from SUBAGENT transcripts - the files read, the dedupe, what is printed (extends C4a)
- Amended 2026-12-18 (human), change restamp-contract-status.
- **Status: IMPLEMENTED in S86 (proposed 2026-12-15, change `run-summary-subagent-tokens`).** It EXTENDS C4a and
  supersedes it in ONE place only: C4a says the script "streams the session transcript" (one file); from this
  contract on it reads the main transcript AND the subagent files below. Everything else in C4a stands: the
  per-`message.id` MAX counting rule, the mixed-and-foreign-transcript rules, the three printed fields (in / out /
  cache read) and every fallback line. C4b (session discovery) and C4c (scope boundary) are unchanged.
- **Evidence (measured, one session):** `docs/measurements/spend-log-20261215.md`, Claude Code 2.1.335. Subagent
  assistant messages are NOT in the main session file. They are in `<session-id>\subagents\agent-<agentId>.jsonl`,
  next to a `agent-<agentId>.meta.json` (the measured session: 45 agents, 90 files, 1309 assistant entries across the
  subagent files against 443 in the main file). Every subagent entry has `isSidechain: true`, an `agentId`, the same
  `message.usage` shape as C4a, the same `version` / `sessionId` stamp, and a top-level `attributionAgent` naming
  the agent (1309 of 1309). The `<session-id>` folder name equals the main transcript's file name without `.jsonl`.
  Stamp: MEASURED 2026-12-15 against Claude Code 2.1.335 (the layout fact; see "Stamps and drift" below).
  Not measured: any layout of an older Claude Code, and a subagent that launches another subagent.
- **Files read [P].** `M` = the main transcript C4b records (or `-TranscriptPath`). The subagent files are
  `<directory of M>\<M's file name without .jsonl>\subagents\agent-*.jsonl`, every one of them, no recursion. A
  `.meta.json` is never read. A subagent folder that does not exist, or holds no `agent-*.jsonl`, is NOT an error.
  If `M` itself is missing, C4a's missing-file line stands and the subagent files are NOT read on their own (a
  total built from subagents alone would pass as the whole).
- **Counting.** C4a's rule applied across ALL the files read together: usage is the per-field MAX over each
  `message.id`, whichever file the entry sits in, so an id found in two files merges and counts once. The
  printed entry count is the number of DEDUPED messages over all files. The window is C4b/C4c's start, applied to
  every entry's own timestamp in every file. C4a's skip rules (a model that is neither `claude-*` nor a `-cc` name,
  `<synthetic>`, no usage, no `version`/`sessionId`) apply entry by entry in every file, and the skipped count is
  named as C4a requires.
- **What is printed [P].** The C4a line keeps its three fields, its provenance and its version stamp
  (`$MeasuredClaudeCodeVersion`, unchanged); only the source text names the extra files. With subagent files:
  ```
  [run-summary] tokens: 3,900 in / 800 out / 150,000 cache read
                (source: transcript main.jsonl + 2 subagent file(s), 5 assistant entries, Claude Code 2.1.285)
  [run-summary] tokens by source: main 2 entries 1,500 in / 300 out / 50,000 cache read; subagents 3 entries 2,400 in / 500 out / 100,000 cache read
  ```
  The second line is printed only when at least one subagent entry was counted. An entry's "source" is `subagents`
  when its file is an `agent-*.jsonl`, else `main`; after the merge, an id present in both counts under `main`.
  When no subagent file was read the output is exactly what C4a printed before this change, with the note
  `(no subagents folder: main transcript only)` added inside the source parentheses so the gap is visible:
  ```
  [run-summary] tokens: 1,500 in / 300 out / 50,000 cache read
                (source: transcript main.jsonl (no subagents folder: main transcript only), 2 assistant entries, Claude Code 2.1.285)
  ```
  A subagent file that cannot be opened is skipped and counted: `, <n> subagent file(s) unreadable` after the
  entry count; a line in it that is not JSON is skipped silently, as in the main file. The per-agent breakdown
  (`attributionAgent`) is NOT printed here; it belongs to the spend journal (C14).
- **Worked example.** Main file: `msg_a` (1,000 in / 200 out / 50,000 cache read) and `msg_b` (500 / 100 / 0).
  `agent-1.jsonl`: `msg_c` (2,000 / 400 / 100,000) in two content-block entries with the same usage, and `msg_d`
  twice with `output_tokens` 50 then 80 and input 300. `agent-2.jsonl`: `msg_e` (100 / 20 / 0). Merged by `message.id`
  with the per-field MAX: main = 2 messages, 1,500 in / 300 out / 50,000 cache; subagents = 3 messages (`msg_c`,
  `msg_d` at 80 out, `msg_e`), 2,400 in / 500 out / 100,000 cache; total 5 messages, 3,900 / 800 / 150,000 - the
  first example above. With the folder `main\subagents` deleted the same main file prints the second example.
- **Stamps and drift.** The stamp above is the LAYOUT fact (where subagent messages are written). It is NOT the
  version `dad-run-summary.ps1` prints and does not change `$MeasuredClaudeCodeVersion` (2.1.285, the C4a cloud
  stamp) or `$MeasuredLocalClaudeCodeVersion` (2.1.191): those tie the usage FIELD names, which this contract does
  not alter. The two existing drift cases ("R40 AC7: measured-version stamp is locked ..." and the C4a stamp case)
  read the FIRST `MEASURED <date> against Claude Code <v>` line at the start of a line, and the C4a section only;
  this contract's stamp is written mid-line and sits after C4a, so neither case is affected and neither needs the
  new stamp. A NEW case pins the layout fact with a fixture instead (see below). The local backend's subagent
  layout is UNMEASURED; a local-model session still reads whatever files exist and the local stamp is unchanged.
- **C14 consistency.** `dad spend-log` (C14) reads the SAME file set with the SAME dedupe and window; for one
  window, the cloud totals of its raw lines equal this script's total. `dad run-summary` stays read-only.
- **Cases the story must hold:** the worked example's two outputs on a fixture (counts-only transcripts, no prompt
  text); an id in two files counts once; a missing subagents folder prints the note and the C4a numbers; a missing
  main file prints C4a's line and reads no subagent file; an unreadable subagent file is counted not fatal; the window
  excludes a subagent entry older than the start; the two drift cases still pass unchanged; seeds: read only the
  main file (the total and the by-source line fail), sum instead of MAX (the merged id double-counts).

### C5: R39(a) Copilot CLI parity surfaces - MCP route + folder trust, agents, commands-as-skills, hook payloads, the UNMEASURED boundary
- **Status: MEASURED, pinned 2026-10-01 from S14 / T14.1 (commit e313aa0).** Source of truth: `grades/S14_GRADE.md`
  "Measured-facts record (T14.1)", "Verdicts feeding C5" and "Unmeasured items". Every fact below is an
  observation of the installed binary in scratch projects under `_tmp\t141` (since removed), with
  `COPILOT_ALLOW_ALL=true` as a PROCESS env var (writes nothing) and hooks captured per the T9.5 recipe;
  `~\.copilot\config.json` was SHA256-identical before and after. Vendor documentation is not used as a fact
  (R37c). **Version stamp: true OF Copilot CLI 1.0.89 on Windows 11 Pro 10.0.26200 - the same binary C2 was
  measured against - and of nothing else.**

  MEASURED 2026-09-30 against GitHub Copilot CLI 1.0.89

- **The rule this contract exists to enforce (R39a, R37c):** a parity story may rely ONLY on C5a-C5d facts.
  Anything in C5e is UNMEASURED and no parity story may rely on it. The three choices once marked open
  (OPEN-1 trust route, OPEN-2 delivery location, OPEN-3 version constant) were DECIDED by the human on
  2026-10-01 (C5a, C5b, C5f); two of them gate parity work on a consented measurement first (C5a, C5b).
- **Enforced by `test-kit.ps1`:** nothing yet - no parity code exists. Per R37(c) each C5 fact a parity story
  starts relying on lands WITH its `Test-Case` in that story.

#### C5a: MCP route - the workspace `.mcp.json` works AS-IS; the blocker is FOLDER TRUST, not schema
- **Measured:**
  | fact | observed |
  |---|---|
  | why `local-tools` did not list (R39 prose) | FOLDER TRUST. Workspace MCP servers, skills and hooks load only for a TRUSTED folder. Untrusted: `copilot mcp list` shows only `github-mcp-server`; with `COPILOT_ALLOW_ALL=true` (exactly `true`) the cwd is trusted and `local-tools (local)` lists |
  | schema | the kit's project `.mcp.json` works unchanged (`mcpServers`, absolute exe `command`, `env` block, no `type`/`args`); `copilot mcp get local-tools` -> Enabled, local, tools `*`, Source Workspace. `type:"stdio"` / `tools:["*"]` variants also list - key names were never the cause |
  | portable command (since 0.60.0; UNMEASURED) | a scaffolded project's `.mcp.json` now names the server as `${DAD_HOME}\local-tools\...` with a relative `docs` dir. Whether Claude Code and Copilot CLI expand `${DAD_HOME}` there is NOT measured (T46.6 - it needs an interactive approval only a human can give); the row above describes the absolute-path form that was measured. Added 2026-11-24 |
  | `.github/mcp.json` | works the same as `.mcp.json` |
  | nested launch | a `.mcp.json` at an ancestor git root is picked up from a nested directory |
  | real call | a `list_datasheets` call was answered through the workspace `.mcp.json` (`copilot -p ... -s --allow-all-tools`) |
  | docs path | `"LOCALTOOLS_DOCS_DIR":"./docs"` works and resolves against the SESSION cwd (C5d: the launch dir); `${workspaceFolder}` is NOT expanded |
  | env display | env values are masked (`***`) in `copilot mcp get` |
- **Consequences pinned:** (i) no Copilot-specific MCP file is needed - Copilot reads the same project
  `.mcp.json` Claude Code does, so R39(c)'s no-machine-path rule adds no NEW path; the exe `command` is the
  one machine-specific value, exactly as it already is for Claude Code (`local-tools` is not on PATH).
  (ii) `./docs` resolves against the launch dir, so a Copilot session launched from a project SUBDIRECTORY
  resolves `<subdir>\docs`, not the project's docs - parity guidance must say "launch from the project root"
  or the server must not depend on a relative path. (iii) `--additional-mcp-config` was not exercised (the
  workspace file sufficed) and is not part of the route.
- **Qualifies C2a (dated 2026-10-01):** in T14.1's TRUSTED scratch folders, hooks at the repo-level
  `.github/hooks/cap.json` DID fire. C2a's "the repo-level path loads nothing" was observed in an untrusted
  folder and is true only of one. C2a's DECISION is unchanged and now has a second reason: the kit writes
  hooks at user level ONLY and never writes `.github/hooks/`, because in a trusted folder a repo-level copy
  would fire alongside the user-level `dad.json` and double-count the loop guard (C2b invariant i).
- **Trust route: DECIDED 2026-10-01, chosen by the human (OPEN-1 = A).** The user trusts each project folder
  ONCE, themselves, through Copilot's own interactive trust prompt. The kit NEVER sets `COPILOT_ALLOW_ALL` -
  not in a script, a hook, a generated file, an env block or guidance text - because what that variable
  permits beyond trusting the cwd is UNMEASURED (C5e item 3), and a kit that switches on a harness's
  blanket-permission flag would be lowering a security setting on the user's behalf (R35) and acting on
  the harness's authorization surface, which `## Out of scope` "Handling security" places outside the kit.
  Rejected: B, the kit sets `COPILOT_ALLOW_ALL=true` for Copilot sessions - unmeasured blast radius, and a
  security decision made for the user; C, the kit pre-writes trust into `~\.copilot\config.json` - an
  unmeasured file format and a user-level write without consent (R35).
  **Gate:** the MCP parity story is BLOCKED until a consented, human-attended measurement of the interactive
  trust prompt (and its probable `config.json` write) is recorded and stamped into C5a via `/design`. Until
  then C5e item 3 stays UNMEASURED and no story may rely on how, or whether, trust persists.
  **Worked example:** a user opens Copilot CLI in `D:\projects\demo` for the first time; `copilot mcp list`
  shows only `github-mcp-server` (untrusted). They answer Copilot's trust prompt themselves; from then on
  `local-tools (local)` lists. Nothing in `install.ps1 -CopilotCli`, the hooks or the generated skills ever
  contains the string `COPILOT_ALLOW_ALL`; a parity story's `Test-Case` asserts that by grep over what it
  ships.

#### C5b: Agents - `global\agents\*.md` load AS-IS from a workspace dir; their tool grants are UNMEASURED
- **Measured:** Copilot discovers custom agents in `.github/agents/*.md`, `.github/agents/*.agent.md` and
  `.claude/agents/*.md` (evidence: `copilot --agent <nonexistent> -p hi` lists the available agents).
  Three UNMODIFIED copies of `global\agents\*.md` (Claude frontmatter `name` / `description` / `tools`,
  including `mcp__local-tools__*` names) were discovered with no error. A skill can spawn a named custom
  agent through Copilot's `task` tool and get its reply back (marker `PROBE-AGENT-OK`), so the
  orchestrator -> subagent pattern `/build` uses is viable. C2d still applies: lifecycle events and
  attribution need a NAMED custom agent, never the built-in `general-purpose` one.
- **Not measured (C5e):** whether Claude `tools:` names map to any Copilot tool grant; user-level agent
  paths; discovery in an UNTRUSTED folder (inconclusive).
- **Delivery location: DECIDED 2026-10-01, chosen by the human (OPEN-2 = B with A as fallback; shared with
  C5c).** Every MEASURED location is WORKSPACE-level, so before ANY agents/skills parity story a small
  CONSENTED spike measures whether user-level `~/.copilot/agents` and `~/.copilot/skills` load (C5e item 2).
  (B) If they load: `install.ps1 -CopilotCli` generates agents and skills ONCE at user level - mirroring the
  Claude side (user-level `~\.claude\agents`, `~\.claude\commands`) and C2a (hooks at user level only).
  (A, fallback) If they do not: per-project generation into `.github/agents/` and `.github/skills/`,
  gitignored and regenerated, never hand-edited. NEVER `.claude/agents/` or `.claude/skills/` in either case:
  Claude Code reads those too, so a generated copy there would be seen by BOTH harnesses and would shadow
  the user-level agent in Claude Code. Rejected: A outright - a per-project copy in every project when one
  user-level copy may work; C, `.claude/agents` + `.claude/skills` - double-loaded and shadowing, as above.
  Until the spike's result is stamped into C5b/C5c via `/design`, the location is UNMEASURED and no
  agents/skills parity story may be sharded.
  **Worked example:** spike result "loads" -> `install.ps1 -CopilotCli` writes
  `%USERPROFILE%\.copilot\skills\build\SKILL.md` (and one per command) and
  `%USERPROFILE%\.copilot\agents\dev-agent.md`, and `uninstall.ps1` removes exactly those. Spike result
  "does not load" -> generating for `D:\projects\demo` writes `D:\projects\demo\.github\skills\build\SKILL.md`
  and `D:\projects\demo\.github\agents\dev-agent.md`, both under a `.gitignore` entry; nothing is ever
  written to `D:\projects\demo\.claude\agents\` or `.claude\skills\`.

#### C5c: Commands as skills - a GENERATED transform of `global\commands\*.md`, never a hand copy (R39b)
- **Measured:** skill locations discovered: `.github/skills/<n>/SKILL.md`, `.agents/skills/`,
  `.claude/skills/` (user-level `~/.copilot/skills` not tested). Of the 19 command files loaded RAW as
  skills: 2 load (`corpus`, `scaffold`); 13 fail `argument-hint must be a string` (a `[...]` value parses as
  a YAML list); `assess` and `design` fail YAML parse (a colon inside an unquoted scalar); `audit` and
  `grade` fail, cause not individually counted. Single-quoting `description` and `argument-hint` made 15
  load; `corpus` and `research` contain `'` and need proper escaping.
- **Decision (the record's verdict, made exact):** the skill set is GENERATED from `global\commands\*.md` by
  a kit script - never hand-copied, never hand-edited (R39b). The transform touches the FRONTMATTER ONLY:
  - `description` and `argument-hint` (when present) are re-emitted as YAML single-quoted scalars, each
    embedded `'` doubled to `''` (YAML's single-quote escape).
  - every other byte - other frontmatter lines, the `---` fences, the whole body - is copied unchanged; no
    key is added or removed. Output path: `<skills-root>\<command basename>\SKILL.md`, where `<skills-root>`
    is decided in C5b (OPEN-2): `~/.copilot/skills` if the consented spike shows it loads, else the
    project's gitignored `.github/skills/`; never `.claude/skills/`.
- **Signature / pre + post:** `Convert-CommandToSkill(<command .md text>) -> <SKILL.md text>`. Pre: the file
  opens with a `---` frontmatter of single-line `key: value` entries. A frontmatter it cannot parse that way
  is an ERROR naming the file - never a silent skip, never a partially emitted skill. Post: the transform is
  DETERMINISTIC (same source -> byte-identical output) and always reads `global\commands\`, never its own
  output (it is not idempotent on a quoted value); the generated set has exactly one skill per command file.
- **What is and is not measured about the OUTPUT:** loading after quoting is measured for 15 files. Whether
  the doubled-quote form loads `corpus` and `research`, and whether `audit` and `grade` load after the
  transform at all, is UNMEASURED (C5e) - the S14 card names a follow-up measurement for exactly this.
- **Invariant:** generated set == transform(current `global\commands\*.md`); a parity story that ships the
  generator ships a `test-kit.ps1` case asserting that equality, so a drifted skill is a test failure, not
  a silent difference.

#### C5d: Hook payloads, `cwd` and the session id - PascalCase per C2b; `cwd` is the LAUNCH dir
- **Casing is NOT decided here:** C2b already decided it - PascalCase, each event registered ONCE. T14.1
  re-confirms C2b's finding that casing selects the payload SHAPE. Under the C2b registration the fields the
  kit reads are `hook_event_name`, `session_id`, `cwd`, `tool_name`, `tool_input` (PreToolUse) and
  `session_id`, `cwd`, `transcript_path`, `stop_reason`, `stop_hook_active` (Stop). The camelCase family
  (`preToolUse`, `agentStop`; `sessionId`, `toolName`, `transcriptPath`, ...) is never registered.
- **Measured:**
  | fact | observed |
  |---|---|
  | `cwd` | PRESENT and non-empty in all four captured payloads; an absolute Windows path, JSON-escaped (`\\`) |
  | session id | PRESENT, a UUID (`session_id` in the PascalCase shape) |
  | launch from a subdirectory | `cwd` = the LAUNCH dir, not the git root (git-root hooks are still found) |
  | after an in-session `cd` | `cwd` is UNCHANGED on the next `PreToolUse` - it stays the launch dir |
  | tool name | PascalCase reports the alias `tool_name:"Bash"` (camelCase would say `powershell`) |
  | hook command key | on Windows the `powershell` key ran and the `bash` key did not |
  | Stop | carries `stop_reason`, `stop_hook_active:false`, and a `transcript_path` to Copilot's own `events.jsonl` under `~\.copilot\session-state\<uuid>\` |
  Verbatim PascalCase captures (transcript path redacted in the record):
  `{"hook_event_name":"PreToolUse","session_id":"1d0ab973-d259-4a6f-bc5e-6188c753ac5b","timestamp":"2026-09-30T19:18:03.077Z","cwd":"D:\\projects\\DrDad\\_tmp\\t141\\p9","tool_name":"Bash","tool_input":{"command":"echo hello-root","description":"Run the requested shell command","mode":"sync","initial_wait":10}}`
  `{"hook_event_name":"Stop","session_id":"1d0ab973-d259-4a6f-bc5e-6188c753ac5b","timestamp":"2026-09-30T19:18:05.022Z","cwd":"D:\\projects\\DrDad\\_tmp\\t141\\p9","transcript_path":"<REDACTED>","stop_reason":"end_turn","stop_hook_active":false}`
- **Answer to R39(a)(iii):** yes - both payloads carry a non-empty `cwd` and a `session_id`, so the C3 writers'
  "skip logging on empty `cwd`" branch does not silently kill the Copilot log.
- **CONSTRAINT on all future parity work touching the C3 gate-log writers (and anything else that reads the
  payload `cwd`):** `cwd` is where the session was LAUNCHED, and it does not follow an in-session `cd`.
  A writer must therefore (i) never treat `cwd` as the project root - it resolves the project by walking UP
  from `cwd` to the nearest ancestor that is a DrDad project, as `dad-loopguard.ps1`'s `Resolve-LogProject`
  already does; and (ii) never treat `cwd` as where the current tool call is acting - a session launched in
  project A that `cd`s into project B keeps logging to A. A parity story that needs per-call project
  attribution must derive it from `tool_input`, and that is a new decision, not something C5 grants.
- **Stop `transcript_path` vs C4a:** Copilot DOES expose a transcript path, so C4a fact (i)'s wording "no
  session transcript is exposed" is imprecise for 1.0.89. Its CONCLUSION stands: `events.jsonl`'s format is
  UNMEASURED and carries no Claude Code `version`/`sessionId` stamp, so C4a's reasoned fallback line remains
  the correct output on this harness. Reading `events.jsonl` for tokens would need its own measurement.

#### C5e: The UNMEASURED boundary - no parity story may rely on any of these (R39a, R37c)
Each item was named in the T14.1 record as not measured or inconclusive. They are pinned AS UNMEASURED: a
story that needs one must first get it measured and amended into C5 via `/design`.
1. **Claude `tools:` -> Copilot tool mapping** - agents load, but what tools a `tools:` list (including
   `mcp__local-tools__*`) actually grants under Copilot is unknown.
2. **User-level discovery paths** - `~/.copilot/agents`, `~/.copilot/skills` and plugins were not tested
   (consent guard: user-level writes). The consented spike C5b requires before any agents/skills parity
   story measures the first two.
3. **Trust persistence via the interactive prompt** - not run; probably a user-level `config.json` write, so
   it needs a human-attended, consented run (R35); C5a BLOCKS the MCP parity story on exactly that run. Also
   unmeasured: what `COPILOT_ALLOW_ALL` permits BEYOND trusting the cwd (moot for the kit, which never sets
   it - C5a).
4. **`$ARGUMENTS`-style substitution in skill bodies, an `allowed-tools` equivalent, and equivalents of
   Claude's hook/permission settings** - recorded as "not measured", which is NOT the same as "no
   equivalent"; R39(d)'s honest-boundary entry in `## Out of scope` waits for a measurement either way.
5. **The `audit` and `grade` skill failure cause**, and whether the C5c transform loads `audit`, `grade`,
   `corpus` and `research`.
6. **Agent (and skill) discovery without folder trust** - inconclusive.

#### C5f: Version stamp and drift for C5
- **Fact:** C5 and C2 were measured against the SAME binary (1.0.89). C2f's `$CopilotMeasuredVersion` in
  `install.ps1` is the one Copilot constant today, and `test-kit.ps1`'s C2f case compares it to EVERY
  `MEASURED <date> against GitHub Copilot CLI <v>` stamp in this doc, C2's and C5's (DONE via S25, below).
- **Whether that constant also governs C5: DECIDED 2026-10-01, chosen by the human (OPEN-3 = A, ONE
  constant).** `$CopilotMeasuredVersion` covers C2 AND C5. Consequence: a Copilot update that is
  re-measured re-measures BOTH, and the constant may not move until every Copilot stamp in this doc moves
  with it. The C2f drift test therefore had to be extended so that EVERY
  `MEASURED <date> against GitHub Copilot CLI <v>` stamp in DESIGN equals `$CopilotMeasuredVersion` (it used
  to check the first stamp alone, C2's). **DONE 2026-10-03 via S25:** `test-kit.ps1`'s
  `Get-CopilotStampProblems` finds every such stamp (`[regex]::Matches`, not `Match`), FAILS when there is
  none (never a vacuous pass), and names the line of each stamp that differs from the one constant; the C2f
  case and the fixture case "S25: the Copilot stamp check covers EVERY MEASURED stamp, not just the first
  (AC1-AC3)" both use it.
  Rejected: B, a second constant for C5 - two numbers to keep true for one binary, and nothing gained while
  C2 and C5 are measured together; C, no constant for C5 - C5 could silently go stale.
  **Worked example:** `$CopilotMeasuredVersion = '1.0.89'`; DESIGN holds two stamps, C2's and C5's, both
  `... against GitHub Copilot CLI 1.0.89` -> the extended case PASSES. Someone re-measures C2 on 1.0.95, bumps
  the constant and C2's stamp but not C5's -> the case FAILS naming the C5 stamp `1.0.89 != 1.0.95` (the
  pre-S25 first-stamp-only case would have passed it).

#### C5 worked example - the transform on real bytes, and a subdirectory launch traced to the log
- **Worked example:** (1/2) `Convert-CommandToSkill` on two real command files. Input frontmatter of
  `global\commands\build.md`:
  ```
  ---
  description: Orchestrate dev -> qa per task, grade + hygiene per story; close-out is scripted. Gated on DESIGN LOCKED.
  argument-hint: [scope; empty = next ready task]
  ---
  ```
  Output frontmatter of `<skills-root>\build\SKILL.md` (body unchanged byte-for-byte):
  ```
  ---
  description: 'Orchestrate dev -> qa per task, grade + hygiene per story; close-out is scripted. Gated on DESIGN LOCKED.'
  argument-hint: '[scope; empty = next ready task]'
  ---
  ```
  Raw, the input fails with `argument-hint must be a string` (`[...]` is a YAML list); quoted, it is a
  string. `global\commands\corpus.md` (`description: Set a knowledge corpus's directive and run ...`) becomes
  `description: 'Set a knowledge corpus''s directive and run ...'` - the embedded `'` doubled - and its
  `argument-hint: <corpus-name> [-env <env>]   (empty = list corpora and pick one)` becomes
  `argument-hint: '<corpus-name> [-env <env>]   (empty = list corpora and pick one)'`. qa's first unit test is
  exactly these two input -> output pairs.
- (2/2) A Copilot session launched in `D:\projects\demo\src`, where `D:\projects\demo` holds `docs\` and
  `grades\`:
  1. `PreToolUse` stdin = `{"hook_event_name":"PreToolUse","session_id":"1d0ab973-d259-4a6f-bc5e-6188c753ac5b","cwd":"D:\\projects\\demo\\src","tool_name":"Bash",...}`.
  2. The loop guard decodes `cwd` = `D:\projects\demo\src`, walks up, and resolves the project
     `D:\projects\demo` (the nearest ancestor with `docs\` or `grades\`).
  3. Its log line lands in `D:\projects\demo\grades\gates-log.jsonl`.
  4. The model runs `cd ..\..\other`; the next `PreToolUse` still says `"cwd":"D:\\projects\\demo\\src"`, so
     that call is logged to `demo` as well.
  Counter-example that MUST NOT ship: a writer taking `cwd` as the root writes
  `D:\projects\demo\src\grades\gates-log.jsonl` - a log nobody queries, while `demo`'s real log looks clean.
- **Invariant(s):** (i) no parity story relies on a C5e item, and none is sharded ahead of the consented
  measurement its C5a/C5b gate names; (ii) skills are GENERATED
  from `global\commands\` and agents are served from `global\agents\` - never a second hand-edited copy
  (R39b); (iii) hook registration stays exactly C2's - user level, PascalCase, once per event - and the kit
  never writes `.github/hooks/`; (iv) every reader of payload `cwd` resolves the project by walking up and
  never assumes `cwd` follows the session; (v) whatever parity installs, `uninstall.ps1` removes, testable
  against a sandbox (R39c / R37e).
- **Out of scope:** the RESULTS of the two consented measurements C5a and C5b gate on (they are amended in
  via `/design` when run); the kit setting `COPILOT_ALLOW_ALL` (never - C5a); the camelCase hook family; reading Copilot's `events.jsonl`;
  `--additional-mcp-config`; other Copilot surfaces (see `## Out of scope`); any Copilot version other than
  1.0.89.

### C6: R34 installer mode selection - Cloud is the default, `-Local` is explicit, a no-flag re-run keeps Local/Hybrid
- **Status: DECIDED 2026-10-06 (human; Stories S28/S29); IMPLEMENTED in Story S29 (v0.59.0, commits
  T29.1-T29.9).** `install-mode.ps1` holds `Resolve-InstallMode` (this contract's resolution order, a pure
  function), `install.ps1` calls it before any write, and the test seam `DAD_INSTALL_SANDBOX` lets the suite run
  a real install end to end in a sandbox profile. `-CopilotCli` combined with each mode, and the `-Local -Cloud`
  conflict, are tested through the real installer in a sandbox (Story S33, v0.59.3; Copilot CLI itself remains a
  pilot, so those cases test only what the installer writes). Nothing below is open except the exact banner
  wording.
- **Switches:** `-Cloud`, `-Local`, `-Hybrid` (plus the unchanged `-CopilotCli` and `-Yes`). `-Cloud` with
  `-Hybrid` behaves as today (the cloud loop plus the GPU tools; Hybrid wins the label). `-Local` combined with
  `-Cloud` or `-Hybrid` is a CONFLICT: the installer prints which two switches conflict and exits non-zero
  BEFORE it writes or copies anything.
- **Resolution, in this order:**
  1. An explicit flag wins: `-Hybrid` -> Hybrid, `-Cloud` -> Cloud, `-Local` -> Local.
  2. No flag: read the existing `%USERPROFILE%\.claude\settings.json` `env` block, BEFORE step 1 changes
     anything. `ANTHROPIC_BASE_URL` present -> **Local** (keep). Else `LOCALTOOLS_HYBRID` equal to `1` ->
     **Hybrid** (keep). Anything else - no file, an empty `env`, a Cloud install - -> **Cloud**.
  3. A `settings.json` that cannot be parsed counts as "nothing to keep": Cloud, with a WARN naming the file
     (the existing `settings.json.bak` step still runs).
  These are the SAME tells R34 already uses (the base-URL's presence, `LOCALTOOLS_HYBRID`); no marker file is
  added, so `dad-doctor`, `use-model` and `uninstall` need no new reader.
- **The banner says why.** Step 7's `MODE` line names the mode AND its reason, one of: `default (no flag, nothing
  installed to keep)`, `kept from the existing install (pass -Cloud to switch)`, `explicit flag`.
- **Prerequisites follow the RESOLVED mode:** Ollama, a pulled model and the step-8 GPU tuning are required for
  Local and Hybrid exactly as today; Cloud keeps Ollama optional, with the loud embed/vision verification (R34a).
- **Worked examples** (every row's `settings.json` is the machine's state BEFORE the run):

  | # | Machine state | Command | Result |
  |---|---|---|---|
  | 1 | no `settings.json` | `install.cmd` | **Cloud**, reason `default` |
  | 2 | `ANTHROPIC_BASE_URL=http://localhost:11434` | `install.cmd` | **Local**, reason `kept` |
  | 3 | no base-URL, `LOCALTOOLS_HYBRID=1` | `install.cmd` | **Hybrid**, reason `kept` |
  | 4 | Local (as row 2) | `install.cmd -Cloud` | **Cloud**; base-URL dropped; old file saved as `.bak` |
  | 5 | no `settings.json` | `install.cmd -Local` | **Local**, reason `explicit flag` |
  | 6 | any | `install.cmd -Local -Hybrid` | exit non-zero, message names `-Local` and `-Hybrid`, NOTHING written |
  | 7 | Cloud (no base-URL, no hybrid flag) | `install.cmd` | **Cloud**, reason `default` |

  Counter-example that MUST NOT ship: row 1 installing Local (today's behavior), or row 2 silently becoming
  Cloud because the user re-ran `install.cmd` without a flag.
- **Invariant(s):** (i) an explicit flag always wins; (ii) a no-flag run never changes an installed Local or
  Hybrid mode; (iii) the conflict check runs before any write; (iv) every reader of the mode uses R34's existing
  tells; (v) tests exercise a SANDBOX profile and never the real `%USERPROFILE%\.claude` (R35b);
  (vi) `dad-doctor` fix hints that say "re-run install.cmd (or install.cmd -Cloud)" name the intended switch
  (`-Local`, `-Cloud` or `-Hybrid`) instead.
- **Out of scope:** removing Local, renaming models or aliases, changing `-CopilotCli`, a separate `dad mode`
  command, and any change to the gates.

### C7: R49-R52 change proposal - file format, item boundaries, the Base hash, what apply writes
- Amended 2026-12-03 (human), change c7-owner-answers.
- **Status: DECIDED 2026-11-25 (human).** Amended 2026-11-26 (human), S53-S57: the owner's 17 answers to
  the open questions on R49-R52 and C7, and the answers 18-28 that followed the same day (docs/TASKS.md,
  Open questions, decided one question at a time), and the six task-map points decided the same day (the
  Impact block's forms, two validity rules, the refusal of a design that is not LOCKED, the insert position
  and the stamp's indent, the archived task bodies), are pinned in the bullets below; where an answer
  replaced a sentence, the sentence was rewritten. Amended 2026-11-28 (human), OWNER QUEUE answers 10/14a and
  11b/15 (docs/TASKS.md, Open questions, RESOLVED 2026-11-28; built by T46.27 and T46.28): the fence closing rule and the
  unclosed-fence fault in "Format", the ADDED item into an empty section in "What apply writes" and the missing-section
  refusal in "Order". Not yet implemented.
- **Decision:** one file per change, `docs/changes/<name>/proposal.md`. Operations are level-3 headings
  under `## What changes`; the Impact block is generated between two markers; an applied change lives in
  `docs/changes/archive/<YYYY-MM-DD>-<name>/` and that folder is not indexed.
- **Format:**
  ```
  # Change: <name>
  Status: PROPOSED
  Design: <path of the design document, relative to the project>
  Created: <YYYY-MM-DD>

  ## Why
  <one to three sentences>

  ## What changes

  ### MODIFIED <id>
  Base: <12 hex digits>
  <the complete new text of the item>

  ### ADDED <id>
  <the complete text of the new item>

  ### REMOVED <id>
  Base: <12 hex digits>
  Reason: <why it no longer holds>
  Migration: <what replaces it; what an existing project does>

  ## Impact
  <!-- change-impact:begin - written by dad change-impact; do not edit -->
  ...
  <!-- change-impact:end -->

  ## Follow-up
  - <YYYY-MM-DD> S<n>: no rework - <why>
  ```
  `Status:` is `PROPOSED` until the apply rewrites it as `APPLIED <YYYY-MM-DD> (human)`, which it does
  after the re-lock and BEFORE it moves the folder. Operation headings
  are matched exactly, upper case, one space, then the id; any other level-3 heading under
  `## What changes` is an error, as an unrecognised section is in OpenSpec [S004].
  The text of a REQUIREMENT (MODIFIED or ADDED) is written unfenced, exactly as it is to stand in the
  design. The text of a CONTRACT (MODIFIED or ADDED) is ONE fenced code block under the operation heading,
  the contract's own heading line included (`### C<n>: ...` or `#### C<n><letter>: ...`); the apply writes
  the fence's content verbatim, stamp lines excepted (see "Stamp lines" below). The fence opens with a line
  of three or more backticks and nothing else, and is closed by the NEXT line of AT LEAST that many backticks
  and nothing else; trailing whitespace is allowed on either line; backticks only, never tildes. A fence
  that is never closed runs to the end of the file: `dad change-impact` and `dad change-apply` refuse the
  proposal with the fault `unclosed fence at line <N>` (N the opener's line, 1-based) and do not add the
  `no ## What changes section` fault an open fence in `## Why` would otherwise cause. In the DESIGN a fence
  is read the same way, except that the opening line may be indented and may carry an info word after the
  backticks (no backtick in it); there too an unclosed fence runs to the end of the file, so no item starts
  after it. Three are enough when the contract's text holds no fence; when it holds one, the
  outer fence has more backticks than any fence inside it. `/change` always writes four. A line inside a
  fence is never a heading, so the rule on level-3 headings above is unchanged.
  The IMPACT BLOCK between the two markers is five lines, always all five and always in this order:
  `Affected ids:`, `Stories citing them:`, `Tasks citing them:`, `DONE work to review:` and
  `No story covers:`. A list that is empty is written `none` (`Tasks citing them: none`); the line is
  never left out and never left bare. Several entries on one line are separated by a comma and a space,
  and there is one entry per unit and id: a story that cites two affected ids is two entries
  (`S1 (DONE) cites R2, S1 (DONE) cites R3`). `Affected ids` are ordered R before C, then by number,
  then by letter (`R2, R10, C1, C1a, C2`) - not in the order of the operation headings. `No story covers:`
  lists only the ADDED ids that no story heading cites, not every ADDED id. An id is cited only as a
  whole word: a story whose heading cites `C1a` does not cite `C1`, and one that cites `R20` does not
  cite `R2`.
  `## Follow-up` belongs to the ARCHIVED proposal (R52): it comes after the Impact block's end marker and
  holds one line of exactly the shape shown per DONE story decided as needing no rework. The line is
  written by `/change follow-up <name>` with the reason the owner gave - never a reason of its own - or by
  the owner by hand. The other shape of "decided" is a task of that story whose `Refs:` line contains
  `change <name>`: the recogniser reads the `Refs:` lines of TASKS.md AND of
  `docs/archive/TASKS-S<n>.md` of that story, so a rework task that was closed and whose body
  `dad archive-tasks` moved keeps the `[change]` finding quiet.
- **Name:** `<name>` is lowercase kebab-case, `^[a-z0-9]+(-[a-z0-9]+)*$` (R49). `/change` never writes
  into a `docs/changes/<name>/` that exists. `dad change-impact` and `dad change-apply` both refuse a
  `<name>` that does not match that pattern, before any file is read.
- **Item boundaries:** a REQUIREMENT item starts at the line matching `^\s*[-*]\s*(\[[ x]\]\s*)?R<n>\s*:`
  (the pattern the ratchet counts) and runs to the line before the next requirement line, the next `## `
  heading or the end of the file, without trailing blank lines. A CONTRACT item starts at its heading
  (`### C<n>:` or `#### C<n><letter>:`) and runs to the line before the next heading of the same or a
  higher level, likewise without trailing blank lines; a `### C<n>` item therefore includes its lettered
  sub-contracts, and the END of an item is its last line that is not blank. That is the text the `Base:`
  hash covers and the text a MODIFIED or REMOVED replaces, for a contract as for a requirement. Blank
  lines after an item belong to no item: the apply keeps exactly ONE blank line between an item it wrote
  or inserted and the next heading, whatever stood there before.
- **Base hash:** the first 12 hex digits, lower case, of the SHA-256 of the item's text as UTF-8, where the
  text is the item's lines with trailing whitespace removed, joined with LF and with no final LF.
  The hash is of the item AS IT STANDS in the design: a stamp line an earlier apply wrote is one of the
  item's lines and is hashed with them (the stamp rule below concerns the text a proposal contributes,
  not the hash), so any apply that touched the item since makes the `Base:` stale.
  `dad change-impact` writes it under a MODIFIED or REMOVED heading that has no `Base:` line; a `Base:`
  line that is there is never rewritten. When it no longer matches the design, `dad change-impact` KEEPS
  the line, names the stale id and exits 1; the author rebases by hand (re-read the item, rewrite the
  proposal's text, delete the old `Base:` line; the next run writes a new one) and there is no `-Rebase`
  switch. `dad change-apply` recomputes it from the design and refuses on a mismatch, and refuses a
  MODIFIED or REMOVED operation that has no `Base:` line at all, naming the id and saying to run
  `dad change-impact <name>` first.
- **Validity of contract ids (R50):** an ADDED id is valid when it is free - it need not be the next free
  one. An ADDED `C<n><letter>` needs a parent `C<n>` that exists and is not a tombstone. No lettered id
  under a tombstoned `C<n>` is ever free. A proposal that names both a contract and one of its own
  sub-contracts is INVALID: `dad change-impact` exits 1 and names both ids. Two more rules hold for
  requirements and contracts alike, and each is INVALID, exit 1, with the id named: a MODIFIED or ADDED
  whose text does not begin with the item line of its OWN id - the requirement bullet of that `R<n>`,
  or as the first line of the fence the heading of that `C<n>` or `C<n><letter>` (a `MODIFIED R2`
  that carries the bullet of R5 would rename or duplicate an id, against invariant (ii)); and a MODIFIED
  or REMOVED that names a tombstone (the id is still in the design, but a MODIFIED would bring a removed
  item back). Whenever `dad change-impact`
  finds a proposal invalid or stale it writes NOTHING: the proposal is byte-identical and the faults go to
  the console.
- **Stamp lines:** a stamp line is a line of the shape the apply itself writes -
  `Amended <date> (human), change <name>.` or `Added <date> (human), change <name>.`, as a continuation
  line of a requirement or as a column-0 bullet under a contract heading. It is not part of the text a
  proposal contributes: the apply
  strips every stamp line the proposal's text carries and writes exactly ONE stamp, for this change.
  Every other line of the proposal's text is written verbatim. An item therefore shows its latest change
  only; the earlier ones are in git and in the archive folders.
- **What apply writes, REQUIREMENTS:** MODIFIED - the item is replaced by the proposal's text, verbatim
  but for stamp lines (its checkbox included: the author unticks a requirement whose new form is not
  built), followed by one line `Amended <date> (human), change <name>.` at the item's continuation indent:
  the indent of the text's second line when it has one, else the width of the first line's
  bullet-and-checkbox prefix (6 spaces for `- [ ] R2:`).
  ADDED - the item is inserted directly after the last line of the last requirement, with no blank line
  before it, followed by `Added <date> (human), change <name>.` at the indent found by the same rule. When
  the design holds no requirement item, it is the FIRST item of `## Requirements`: inserted directly after
  that section's last line that is not blank before the next `## ` heading (after any prose under the
  heading, or under the heading itself when the section is empty), with one blank line after it.
  REMOVED - the item is replaced by ONE line:
  `- R<n>: REMOVED <date> (human), change <name>: <Reason> Migration: <Migration>`.
- **What apply writes, CONTRACTS:** MODIFIED - the item is replaced by the content of the proposal's
  fence, verbatim but for stamp lines, and the stamp is the line directly under the item's heading: a
  column-0 bullet `- Amended <date> (human), change <name>.`, above the Status bullet. For a `### C<n>`
  the stamp sits under the parent's heading and not in a sub-contract. ADDED - the fence's content is
  inserted with `- Added <date> (human), change <name>.` directly under its heading, in the same way. An
  ADDED `C<n><letter>` goes at the END of its parent `### C<n>` item, which is the parent's last line
  that is not blank: after the parent's last sub-contract, or after the parent's own body when it has
  none. An ADDED `C<n>` goes after the last `### C` item of the Contracts section; when there is none it is
  the FIRST item of `## Contracts`, placed as an ADDED requirement into an empty `## Requirements` is. Position is by place in
  the file, not by letter order. In both cases the inserted item goes DIRECTLY after the previous item's
  last line: the apply puts no blank line before it, so an item inserted after one the apply did not
  touch follows it with none. REMOVED - the heading stays and the body becomes ONE line, a column-0
  bullet that does not repeat the id:
  `- REMOVED <date> (human), change <name>: <Reason> Migration: <Migration>`. The lettered sub-contracts
  of a REMOVED `### C<n>` go with it, and the line then names them after the change name:
  `- REMOVED <date> (human), change <name>, with C1a, C1b: <Reason> Migration: <Migration>`. The
  `, with ...` part is there only when the contract had sub-contracts. In all three cases exactly one
  blank line separates what the apply wrote or inserted from the next heading (Item boundaries).
- **Order (R51):** within the design, REMOVED, then MODIFIED, then ADDED [S010]. The run as a whole:
  (1) the name check, before any file is read; (2) every other refusal - not a git repository, a design
  whose `Status:` is not LOCKED (a DRAFT design is edited through `/design`), an invalid proposal, a missing or a stale `Base:`, an ADDED id that has been taken, an existing
  `docs/changes/archive/<YYYY-MM-DD>-<name>/`, uncommitted changes in the design file, an ADDED `R<n>` or
  `C<n>` into a design with no item of its kind and no `## Requirements` or `## Contracts` heading (the
  fault names the section); (3) the console
  check; (4) the question; and on yes (5) write the design - unlock, apply every operation, stamp;
  (6) the lock check, `source-stats -LockCheck`; (7) re-lock; (8) rewrite the proposal's `Status:` to
  `APPLIED <date> (human)`; (9) MOVE the folder to the archive; (10) reindex - the index the apply makes
  holds the amended design and not the applied proposal; (11) ONE commit; and last it prints
  `/change follow-up <name>` as the next step.
- **Status line and commit:** the design's `Status:` line after the apply is byte-identical to the line
  before it; there is no restamp. The ONE commit has the subject `change <name>: <ids>`: the ids in the
  order their operation headings appear in the proposal, each followed by its operation word in lower
  case, separated by a comma and a space (`change export-json: R2 modified, R4 added, R3 removed` for the
  first worked example). It is made with the kit identity `DrDad <drdad@local>`, as every scripted commit
  is. The commit `/change follow-up <name>` makes after it has written the `## Follow-up` lines has the
  subject `change <name>: follow-up` and the same identity.
- **Test seam:** everything `dad change-apply` does after the answer is ONE function in
  `change-apply.ps1`. A test case dot-sources the script and calls that function; the refusal case still
  covers the console check itself. No flag and no environment variable reaches the yes path.
- **Invariant(s):** (i) the apply is all or nothing - on any refusal or failure the design, the proposal
  and the folder are byte-identical to before; (ii) an id is never reused and never renumbered; (iii) a
  proposal never edits the design, and nothing but `dad change-apply` and `/design` changes a LOCKED one;
  (iv) the generated Impact block is rewritten whole on every `dad change-impact` run that finds the
  proposal valid and not stale - any other run writes nothing - and is never hand-edited; (v) the
  requirement count the ratchet sees never drops through an apply; (vi) an existing
  `docs/changes/<name>/` or archive folder is never overwritten.
- **Worked example.** (Every example line that is a requirement carries a `| ` gutter, which is NOT part of
  the file: without it the ratchet and every reader of this document would count the example's R2, R3 and
  R4 as requirements of the kit. The scripts of R50 and R51 must likewise never take a line inside a
  fenced code block for the start of an item.) The design holds, among its requirements:
  ```
  | - [x] R2: **Export.** The tool exports CSV.
  | - [x] R3: **Import.** The tool imports CSV.
  ```
  STORIES.md has `### Story S1: export a table   (R2)   <!-- Status: DONE closed:close-unit -->`; TASKS.md
  has an open task T2.1 with `- **Refs:** R3`. `docs/changes/export-json/proposal.md` after
  `dad change-impact export-json`:
  ```
  # Change: export-json
  Status: PROPOSED
  Design: docs/DESIGN.md
  Created: 2026-11-30

  ## Why
  Two users need JSON; importing moved to a separate tool.

  ## What changes

  ### MODIFIED R2
  Base: 157297728351
  | - [ ] R2: **Export.** The tool exports CSV and JSON.

  ### ADDED R4
  | - [ ] R4: **Encoding.** Every export is UTF-8 without a BOM.

  ### REMOVED R3
  Base: 919208939e85
  Reason: importing moved to a separate tool.
  Migration: use csv2db.

  ## Impact
  <!-- change-impact:begin - written by dad change-impact; do not edit -->
  Affected ids: R2 (modified), R3 (removed), R4 (added)
  Stories citing them: S1 (DONE) cites R2
  Tasks citing them: T2.1 (open) cites R3
  DONE work to review: S1
  No story covers: R4
  <!-- change-impact:end -->
  ```
  (`157297728351` is the hash of the one line `- [x] R2: **Export.** The tool exports CSV.`;
  `919208939e85` of `- [x] R3: **Import.** The tool imports CSV.`. In the Impact block `Affected ids`
  stands R2, R3, R4 - by id, not in the order of the operation headings R2, R4, R3; R4 is under
  `No story covers:` because no story heading cites it; and had no task cited an affected id, the third
  line would read `Tasks citing them: none`.) After the owner answers yes to
  `dad change-apply export-json` on 2026-12-01 the design holds:
  ```
  | - [ ] R2: **Export.** The tool exports CSV and JSON.
  |       Amended 2026-12-01 (human), change export-json.
  | - R3: REMOVED 2026-12-01 (human), change export-json: importing moved to a separate tool. Migration: use csv2db.
  | - [ ] R4: **Encoding.** Every export is UTF-8 without a BOM.
  |       Added 2026-12-01 (human), change export-json.
  ```
  its `Status:` line is LOCKED again and byte for byte the line it was before the apply, the folder is
  `docs/changes/archive/2026-12-01-export-json/` with `Status: APPLIED 2026-12-01 (human)` in its
  proposal, the index holds the amended design and not that proposal, and there is one new commit whose
  subject is `change export-json: R2 modified, R4 added, R3 removed` - the order of the proposal's
  operation headings - and whose author is `DrDad <drdad@local>`. The apply ends by printing
  `/change follow-up export-json` as the next step. S1 is DONE and on the "to review" list:
  `/change follow-up export-json` asks the owner "rework task, or no rework and why", the owner answers
  that S1 needs no rework and gives the reason, and the archived proposal then ends, after the Impact
  block's end marker, with:
  ```
  ## Follow-up
  - 2026-12-02 S1: no rework - S1 exports CSV, and the amended text still requires CSV.
  ```
  in one more commit, subject `change export-json: follow-up`, author `DrDad <drdad@local>`. Had the
  proposal's text for R2 carried a second line `Amended 2026-11-20 (human), change csv-quotes.` from an
  earlier change, the design after the apply would be the same five lines: that line is stripped and R2
  carries the one stamp of this change.
  Counter-example that
  MUST refuse: R2 was edited in the design after the proposal was written (its hash is no longer
  `157297728351`) - the apply prints which id is stale, changes nothing and exits non-zero. Run on that
  proposal, `dad change-impact export-json` keeps the line `Base: 157297728351`, names R2, writes nothing
  and exits 1.
  Second worked example, for CONTRACTS. (Here the `| ` gutter, which is NOT part of the file, is on every
  contract heading line and on every fence line of the example's own files: without it this document's
  readers would count the example's C1, C1a, C1b, C1c and C2 as contracts of the kit, and the example's
  fences would end the fence they are shown in.) The design holds, among its contracts, with no blank
  line between them:
  ```
  | ### C1: Export file
  - **Decision:** one file per table.
  | #### C1a: CSV dialect
  - **Decision:** comma, CRLF.
  | #### C1b: JSON shape
  - **Status: DECIDED 2026-11-20 (human).**
  - **Decision:** one array of objects.
  | ### C2: Import file
  - **Decision:** CSV only.
  ```
  `## What changes` of `docs/changes/json-lines/proposal.md` after `dad change-impact json-lines`:
  ```
  ### MODIFIED C1b
  Base: <12 hex digits>
  | ````
  | #### C1b: JSON shape
  - **Status: DECIDED 2026-11-20 (human).**
  - **Decision:** one object per line.
  - **Format:**
  |   ```
    {"id": 1}
  |   ```
  | ````

  ### ADDED C1c
  | ````
  | #### C1c: Line ending
  - **Decision:** LF.
  | ````

  ### REMOVED C2
  Base: <12 hex digits>
  Reason: importing moved to a separate tool.
  Migration: use csv2db.
  ```
  (The two `Base:` values are computed as in the first example and are not worked out here: for C1b over
  its three lines, from the `#### C1b:` heading to `- **Decision:** one array of objects.`; for C2 over
  its two lines; blank lines after either item would not be part of it and would not change its hash.
  Each fence is four backticks, as `/change` always writes, though C1c holds no fence and three would be
  valid there.) After the owner answers yes to `dad change-apply json-lines` on 2026-12-02 the design
  holds:
  ```
  | ### C1: Export file
  - **Decision:** one file per table.
  | #### C1a: CSV dialect
  - **Decision:** comma, CRLF.
  | #### C1b: JSON shape
  - **Status: DECIDED 2026-11-20 (human).**
  - **Decision:** one object per line.
  - **Format:**
  |   ```
    {"id": 1}
  |   ```

  | #### C1c: Line ending
  - **Decision:** LF.

  | ### C2: Import file
  - REMOVED 2026-12-02 (human), change json-lines: importing moved to a separate tool. Migration: use csv2db.
  ```
  followed by exactly one blank line before whatever heading comes after C2. The one new commit has the
  subject `change json-lines: C1b modified, C1c added, C2 removed` and the author `DrDad <drdad@local>`.
  C1b carries its stamp directly under its own heading, above the Status bullet; C1c landed at the end of
  the C1 item, after C1b, its last sub-contract; one blank line now follows each of the three items the
  apply wrote or inserted, and none was added after C1a, which it did not touch; C2 kept its heading over
  one body line and is a tombstone
  from now on, so a later `### ADDED C2` or `### ADDED C2a` is invalid. Had the proposal held
  `### REMOVED C1` instead, with the same Reason and Migration, C1a and C1b would have gone with C1 and
  the one body line under the C1 heading would read
  `- REMOVED 2026-12-02 (human), change json-lines, with C1a, C1b: importing moved to a separate tool. Migration: use csv2db.`
  Counter-example that MUST fail: a
  proposal with both `### MODIFIED C1` and `### MODIFIED C1b` names a contract and one of its own
  sub-contracts - `dad change-impact` names C1 and C1b, writes nothing and exits 1.
- **Out of scope:** the Goal, security decisions, epics and solution architecture; merging two proposals
  into one; a partial MODIFIED; detecting two active proposals that touch the same id before either is
  applied (the second one's `Base:` goes stale at the first apply, which is the refusal that catches it).

### C8: R56 dad motion-check - arguments, the single page load, the score, the minimum, exit codes, outputs
- **Status: DECIDED 2026-11-26 (human).** Not yet implemented. A value marked "(spike)" is the setting of
  the capture spike (this machine, Edge 158): the measurements in the worked example were
  taken with it and no separate decision set it.
- **Decision:** one kit script behind `dad motion-check`, PowerShell 5.1, Windows-first. It starts a
  headless browser, drives it over the Chrome DevTools Protocol, loads the page ONCE, captures frames over
  time, scores every pair of consecutive frames, emulates reduced motion in the same page load and
  captures two more frames. It judges whether the page MOVES, never whether the motion is the right kind:
  that is ux-agent's P2 and the owner's look (R56, R55).
- **Command line:**
  ```
  dad motion-check <url> [-Frames 4] [-IntervalMs 1500] [-SettleMs 1000] [-Selector <css>] [-Out <dir>]
                         [-ProjectDir <dir>] [-Browser auto|edge|chrome|<path.exe>]
  ```
  `<url>` is an `http://`, `https://` or `file://` address, or the path of a local HTML file (the suite's
  fixture pages are loaded from disk). `-Frames` is the number of frames captured before reduced motion
  is emulated, at least 3. `-IntervalMs` is the base interval between two frames ("Schedule" below).
  `-SettleMs` is the wait between the end of the load and the first frame. `-Selector` clips every frame
  to the bounding box of the first element the selector matches, measured ONCE, before the first frame,
  so that all frames show the same rectangle (spike); the score is then the share of the pixels of that
  rectangle. `-ProjectDir` is the project's directory: `docs\STYLE.md` is read from under it, and the
  default of `-Out` is under it; its own default is the current directory. `-Out` is the directory the
  outputs are written to; by default `_tmp\motion-check\<timestamp>\` under `-ProjectDir`, one new
  directory per run. `-Browser` is in "Browser" below. There is no parameter for the minimum, the
  tolerance or the viewport.
- **One page load:** one browser process tree, one tab, ONE `Page.navigate`. Nothing reloads or navigates
  again before the run ends: reduced motion is switched on by emulation in the SAME load
  (`Emulation.setEmulatedMedia`, feature `prefers-reduced-motion` = `reduce`), not by a second load. The
  normal frames are captured under an emulated `prefers-reduced-motion` = `no-preference`, set once before
  `Page.navigate`, so the OS animation setting does not decide the score (a Windows runner with animations
  off reported `reduce` to headless Edge; recorded 2026-12-05 (human), as built in T46.43). The
  viewport is 1280 x 720 CSS pixels at device scale factor 1 (spike).
- **Schedule:** wait for the load to end; wait `-SettleMs` (1000 by default; an on-load transition scored
  7-9% in the first pair and 0 after it, so without the settle it reads as motion); capture frame 1; then
  capture the remaining frames at UNEVEN intervals, which cycle through base - 200 ms, base, base +
  200 ms, where base is `-IntervalMs`: the interval before frame 2 is base - 200, before frame 3 base,
  before frame 4 base + 200, before frame 5 base - 200 again, and so on. With the defaults,
  `-Frames 4 -IntervalMs 1500`, the three intervals are 1300, 1500 and 1700 ms, in that order (motion
  that repeats in step with one fixed interval nearly cancels out); with `-Frames 6 -IntervalMs 1000`
  the five are 800, 1000, 1200, 800 and 1000 ms. Then emulate reduced motion, wait 300 ms (spike), and
  capture two more
  frames `-IntervalMs` apart. An interval is from one capture request to the next; the time recorded
  for a frame is the time of its request, in ms from the request of frame 1.
- **Score:** for each pair of consecutive frames (with 4 frames: 1-2, 2-3, 3-4) the score is the number of
  changed pixels divided by the number of ALL pixels of the frame, written as a percentage. A pixel is
  changed when the largest of its three absolute channel differences (red, green, blue; alpha is not
  compared) is GREATER than 8. Every pixel is compared; there is no sampling and no step. The comparison
  with the minimum uses the unrounded value. Two frames of different size are a failure (exit 4), not a
  score.
- **The two lines read from STYLE.md:** the script reads `docs\STYLE.md` under `-ProjectDir` and, between
  the `## Motion` heading and the next `## ` heading, exactly two shapes of line; everything else in the
  section is prose for people. `templates/_common/docs/STYLE.md` will carry both in its `## Motion`
  section (R53), to be filled in as its other `<...>` lines are. (The `| ` gutter is NOT part of the
  file.)
  ```
  | ## Motion
  | - Kind: parallax conveyor
  | - Motion check minimum: 2%
  ```
  1. `- Kind: <text>` - an optional list bullet, the word, a colon, the text up to the end of the line -
     read with `(?im)^\s*(?:[-*+]\s*)?Kind\s*:\s*(\S.*?)\s*$`. It decides "STYLE.md declares motion",
     below.
  2. `- Motion check minimum: <n>%` - OPTIONAL; an optional list bullet, the words, a colon, a number
     with an optional decimal part, a percent sign - read with
     `(?im)^\s*(?:[-*+]\s*)?Motion check minimum\s*:\s*(\d+(?:\.\d+)?)\s*%`. It raises the minimum,
     below. `/design` proposes it with the chosen direction (R53).
- **Minimum:** 0.05% by default ("anything beyond a cursor blink moves": a blinking 6 x 40 px bar scored
  0.026%). ONE `Motion check minimum` line (shape 2) raises it. A line whose number is below 0.05 is
  IGNORED with a warning - on the console and in the summary - and the default is used; the minimum
  never goes under 0.05%. A line of the section that begins with the words `Motion check minimum`, after
  the optional bullet, and does not match shape 2 in full cannot be parsed: that, or two such lines in
  the section, is a bad-arguments exit (2) that names the file and the line(s). The summary says which
  minimum was used and where it came from: `default`, or the file and line of the STYLE.md line.
- **Rule:** the page is MOVING when the number of pairs whose score is equal to or above the minimum is
  at least two thirds of the number of pairs, rounded up - with `-Frames` 3: 2 of the 2 pairs; 4 (the
  default): 2 of 3; 5: 3 of 4; 6: 4 of 5; 7: 4 of 6. Otherwise it is STATIC.
- **"STYLE.md declares motion":** the `## Motion` section of `docs\STYLE.md` has a `- Kind: <text>` line
  (shape 1) whose text, trimmed and compared without regard to case, is neither `no motion` nor
  `static` - the first is what `/design` writes for a static UI (R53). Motion is NOT declared when there
  is no STYLE.md, no `## Motion` section, no `Kind` line, a `Kind` line that reads `no motion` or
  `static`, or a `Kind` line still holding the template's placeholder - a text that begins with `<` and
  ends with `>`. When motion is not declared the script still captures, reports every score and the
  result, adds a note that says which of these cases applied, and exits 0.
- **Reduced motion:** the score of the one pair of reduced-motion frames is computed as above and
  reported beside the word `stops` when every reduced-motion pair - there is one - is below the minimum
  in use, `still moves` when not (every reduced-motion pair of the spike scored 0). It is a REPORT and
  never changes the exit code, whatever `## Motion` says about reduced motion: reading it against
  STYLE.md is ux-agent's (R56) and the owner's. The summary also records whether the page saw the
  emulation (`matchMedia("(prefers-reduced-motion: reduce)").matches`, spike).
- **Exit codes** - five distinct numbers, and every path sets one explicitly:

  | Code | Meaning |
  |---|---|
  | 0 | MOVING; or STATIC while STYLE.md does not declare motion (the output says which, and carries the note when motion is not declared) |
  | 1 | STATIC, and STYLE.md declares motion |
  | 2 | bad arguments: no `<url>`, a local file that does not exist, `-Frames` below 3, a `-Selector` that matches nothing or whose box is empty or off screen (spike), a `Motion check minimum` line that cannot be parsed, a mistyped parameter name (`-Frame 5`), a value that is not a number (`-Frames abc`), or two of them. The script declares plain string parameters and no `[CmdletBinding()]` on purpose, so a PowerShell binding error (exit 1, which reads as STATIC) never ends it (recorded 2026-12-05 (human), as built) |
  | 3 | no browser was found, or the one found could not be started |
  | 4 | any other failure: the navigation, the protocol connection, a capture, the file system |

- **What a caller does with the code** (`ux-agent` in `/build` step 2b, `qa-agent` at its acceptance of
  the `[feel]` task, `/proto`): 0 with MOVING - the page moves; whether it is the chosen KIND of motion
  is still ux-agent's reading of the contact sheet (P2) and the owner's sign-off (C9). 0 with MOVING and
  the note that the `Kind` line reads `no motion` or `static` - the page moves where STYLE.md says it
  does not: the exit code stays 0 and ux-agent reports P2. 1 - ux-agent
  reports P1, a surface that STYLE.md says moves is static, and qa-agent fails the acceptance back to the
  builder. 2 - the call was wrong; correct it and run again; it is not a result. 3 and 4 - the frames
  could not be captured: the motion is UNVERIFIED. This is what "fail open" means here: the tool does not
  call the page static, the caller does not treat it as a failed test and the build goes on; and it is
  NEVER a pass - the caller writes UNVERIFIED with the tool's message, and the feel gate of C9 stands. No
  code of this tool closes or waives a feel gate, 0 included.
- **Outputs,** in `-Out` (by default `_tmp\motion-check\<timestamp>\` under `-ProjectDir`, created by
  the run): one PNG per frame, `frame-00.png` to `frame-03.png` for the default four,
  and the two reduced-motion frames, `frame-04-reduced.png` and `frame-05-reduced.png` (the index is
  zero-based, two digits and runs on; spike); `contact-sheet.png`, all frames side by side in capture
  order, each labelled with its index and its time, the reduced-motion ones marked as such;
  and `summary.json` with the address, the frame count and the requested times, the score of every pair,
  the reduced-motion pair's score and word, the minimum used and where it came from, whether STYLE.md
  declares motion, the result (MOVING or STATIC), every note and warning, the exit code, and the
  browser's path and version. The console gets the per-pair scores, the minimum, the result, every note
  and warning, and the path of the contact sheet.
- **Browser:** the Chrome DevTools Protocol against Edge, then Chrome, is the ONLY path - there is no
  Playwright path and no other driver. `-Browser auto` (the default) looks for Microsoft Edge first,
  then Google Chrome; `edge`
  and `chrome` look for that one only; a path to an `.exe` is used as given. Nothing found, or a browser
  that does not start: exit 3, and the message names what was looked for and the value of `-Browser`.
  The browser runs with `--headless=new`, a debugging port it picks itself and a profile directory of
  its own under the temp directory whose name starts with `dad-motion-` (spike).
- **Invariant(s):** (i) ONE navigation per run; the only thing that changes between the frames is time,
  and for the last two the reduced-motion emulation; (ii) every pixel is compared - no sampling; (iii) the
  script never ends on an unhandled error: under `powershell -File` a throw exits 1, which would read as
  "static", so everything runs inside a handler and every exit names its code; (iv) at start it sweeps
  the browser processes an earlier, killed run left behind (the spike counted about 16 after one kill),
  matched by the `dad-motion-` profile name on their command line and by nothing else - it never stops a
  browser the user started; (v) at the end, on every path, it stops its own browser and removes its temp
  profile; (vi) a failed `Page.navigate` is read from `errorText` in the reply, which is how the protocol
  reports it, and is exit 4; (vii) `--virtual-time-budget` is never used - it drops the connection;
  (viii) exit 0 never follows from a missing browser or a failed capture.
- **Worked example.** The project is `D:\work\photo-cms`, and the command is run from another directory:
  ```
  dad motion-check http://localhost:5000/wall -ProjectDir D:\work\photo-cms
  ```
  Its `docs\STYLE.md` holds (the `| ` gutter is NOT part of the file):
  ```
  | ## Motion
  | - Kind: parallax conveyor
  ```
  so motion is declared, the minimum is 0.05% from `default`, four frames are requested at 0, 1300,
  2800 and 4500 ms after the 1000 ms settle, and the outputs land in a new directory under
  `D:\work\photo-cms\_tmp\motion-check\`. The table is the spike's measured scores (Edge 158, 1280 x
  720, tolerance 8, three runs each, pairs 1.5 s apart) under that default minimum and under an added
  `- Motion check minimum: 2%` line:

  | Page | Score of each pair | Minimum 0.05% (default) | Minimum 2% |
  |---|---|---|---|
  | static page | 0 | 0 of 3 pairs reach it: STATIC, exit 1 | STATIC, exit 1 |
  | continuous drift | about 12% | 3 of 3: MOVING, exit 0 | 3 of 3: MOVING, exit 0 |
  | slight sway in place | 0.08% to 0.13% | 3 of 3: MOVING, exit 0 | 0 of 3: STATIC, exit 1 |
  | blinking 6 x 40 px bar | 0.026% | 0 of 3: STATIC, exit 1 | STATIC, exit 1 |
  | random layout, one load | 0 | STATIC, exit 1 | STATIC, exit 1 |

  Every reduced-motion pair scored 0 and reads `stops`. The third row is the incident: a sway in place
  passes the default and fails the 2% that `/design` proposes where travel was chosen, so a slideshow
  built for a "parallax conveyor" fails mechanically. The last row scored 19% between two SEPARATE loads,
  which is why there is one. With the line `- Kind: no motion` (or `- Kind: Static`) instead, the static
  page exits 0 and says STATIC with the note that motion is not declared, and the drifting page exits 0
  and says MOVING with the note that the `Kind` line reads `no motion` - ux-agent reports that as P2.
  With `- Kind: <the kind of motion>`, the template's line left as it was, every row exits 0 with its
  scores and the note that the `Kind` line is still a placeholder. With `- Motion check minimum: 0.01%`
  the line is ignored with a warning and the rows read as under the default; with
  `- Motion check minimum: two percent`, or with two minimum lines, every row exits 2. With `-Frames 5`
  there are 4 pairs and 3 must reach the minimum: a page whose pairs score 9%, 0, 0 and 0 (an on-load
  transition that outlasted the settle) is STATIC, exit 1. `-Frames 2` exits 2. With no Edge and no
  Chrome on the machine every row exits 3 and the caller writes UNVERIFIED.
- **Edge cases (decided 2026-11-26 (human)):** `<timestamp>` in the default `-Out` is `yyyyMMdd-HHmmss`,
  local time. An `-IntervalMs` below 400 is exit 2 (base - 200 ms must stay a real wait). Two `- Kind:`
  lines in one `## Motion` section are exit 2, as two minimum lines are. A `-ProjectDir` that does not
  exist is exit 2. ONLY the `- Kind:` line decides whether motion is declared: placeholders elsewhere in
  the section change nothing.
- **Out of scope:** judging the KIND of motion; comparing a frame with a reference image; a viewport
  other than 1280 x 720; audio, hover and other input-driven motion; browsers other than Edge and Chrome;
  macOS and Linux; closing, waiving or recording a feel gate (C9).

### C9: R55 the feel gate - the tag, the sign-off, what close-unit refuses, what counts as reviewed
- Amended 2026-12-04 (human), change feel-sign-off-host.
- **Status: DECIDED 2026-11-26 (human).** Not yet implemented.
- **Decision:** a task tagged `[feel]` is closed only by
  `dad close-unit ... -FeelReviewed -FeelNote "<what I saw>"`, typed by the owner at a console. Every
  other close of it is refused unless the unit is exempt (grades/feel-exempt.txt, below), and until the
  sign-off it is an open human gate. `-FeelReviewed` is a NEW
  flag; `-UxReviewed` / `-UxNote` and `-Playtested` / `-PlaytestNote` are unchanged and may be given on
  the same command line. Three findings carry the tag `[feel]`; `[style]` keeps its one meaning.
- **The tag:** `[feel]` stands in the task heading where `[e2e]`, `[human]` and `[ui]` stand - after
  `T<id> - ` and before the title - and is recognised anywhere in the heading line, in any case
  (`(?i)\[feel\]`), as `[e2e]` is; a task may carry it beside another tag. (The `| ` gutter is NOT part
  of the file: without it this document's readers would take the example for a task.)
  ```
  | ### [ ] T12.3 - [feel] the photo wall drifts as STYLE.md Motion describes   (Story S12)
  ```
  `taskmap-agent` writes it, when the task's acceptance is experiential - motion, animation, "looks
  like", depth, mood - and gives a story whose Goal is experiential at least one such task, in any
  project kind (R55). A re-run of `/taskmap` over an existing task map may add the tag to OPEN tasks
  and never to a closed (ticked) one, and its report names every tag it added, by task id. ADDING the
  tag is always allowed, to anyone; `/build` adds it itself in one case ("UNVERIFIED motion" below).
  REMOVING it is the owner's alone: the agent prompts forbid an agent to delete a `[feel]` tag, and
  `close-unit` refuses the close when one is gone ("A removed tag" below).
- **What `/build` does with a `[feel]` unit, in this order:** (1) step 2, `ui-agent` builds it;
  (2) step 2b, `ux-agent` reviews the surface and its motion on the frames of `dad motion-check` (R56,
  C8), and its P1 and P2 go back to ui-agent; (3) step 3, `qa-agent` accepts the task, and that
  acceptance runs `dad motion-check` (R57); (4) step 3b, `playtest-agent` - in ANY project kind, a TEDD
  is not required - returns the look-and-feel protocol drawn from STYLE.md `## Motion`: what to watch
  for, for how long, at what window sizes; (5) the orchestrator relays the protocol, the path of the
  contact sheet and the COMPLETE sign-off command line for this unit (with `-UxReviewed` where step 2b
  ran), and stops work on this unit - it does not run `close-unit` for it, with the flag or without;
  (6) the owner looks and types the command in a terminal, or says what is wrong, and those words go
  back to ui-agent.
- **The sign-off:**
  ```
  dad close-unit -Id T12.3 -Title "<short title>" -FeelReviewed -FeelNote "<what I saw>"
  ```
  `-FeelNote` is REQUIRED with `-FeelReviewed`: without it, or with one that is empty or only spaces,
  `close-unit` refuses, changes nothing and exits 1. The flag is CONSOLE-ONLY, by the same check as
  `source-tier.ps1`: `[Console]::IsInputRedirected`, and when that cannot be read the input counts as
  redirected. When the input is not a console, `close-unit` prints
  `NOT closed: a feel sign-off is the owner's own look, and input is not a console.` and
  `Run it yourself in a terminal:` followed by the command line, and exits 3 (the code `source-tier.ps1`
  uses). Nothing is ticked, written, staged or committed then. No flag and no environment variable
  reaches past the check. THE LIMIT OF THE CHECK, stated as it is: it is a check that the input is a
  console, not a proof that a person typed. A process with a shell can give a child process a console of
  its own (`Start-Process powershell -WindowStyle Hidden -Wait` does), and the child passes the check.
  The check therefore stops an accident, a habit, piped input and a standing answer; it does not stop
  an agent that sets out to get round it, and nothing run as the same user can. What the gate adds
  against that is a RECORD (the `Feel-host:` line of the trailer and the third finding below), not a
  wall. `source-tier.ps1` and `dad change-apply` share the same check and the same limit; this contract
  does not change them. At a console the close runs as any close does - the build is verified, the
  task is ticked, the commit is made - and adds the trailer. `-FeelReviewed` belongs to a `[feel]` TASK
  and to nothing else: given with the id of a task whose heading does not carry the tag, or with a
  story id, `close-unit` refuses with a message that says which of the two it is, changes nothing and
  exits 1; a sign-off is never recorded for a unit that has no feel gate.
- **The trailer:** one paragraph of the commit body, written by `close-unit` and by nothing else, of two
  lines: `Feel-reviewed: <note>`, where `<note>` is the text of `-FeelNote`, and directly after it
  `Feel-host: window=<w>; parent=<p>`. "A commit records a feel review" means: a commit body has a line
  matching `(?im)^\s*Feel-reviewed:`; the second line changes nothing about that.
  `<w>` is what `close-unit` reads of its own console window, one of four words: `visible` - the
  process has a console window (`GetConsoleWindow` returns a handle) and `IsWindowVisible` is true for
  it; `hidden` - it has the handle and the window is not visible; `none` - it has no console window;
  `unknown` - the check could not be made. `<p>` is the name, without path or extension, of the
  process that started the PowerShell process running `close-unit` (its parent, as the process table
  gives it), or `unknown` when it cannot be read; the grandparent is not recorded. The line is
  written from what `close-unit` read and never from an argument: no flag, environment variable or
  note sets it. It is one line and carries no newline taken from any input. When the read fails the
  sign-off is NOT refused: the line says `unknown`.
- **Without the flag:** a TASK close of a unit whose heading carries `[feel]` and whose id is not exempt
  is REFUSED before anything is ticked or committed, with exit 1 as the other refusals of `close-unit`
  have, and logged as they are. The message begins
  `[close-unit] FEEL GATE - '<id>' is NOT closed. Nothing was ticked or committed.`, says that a person
  has to look at this unit, gives the sign-off command line above with the unit's id, says that it must
  be typed by the owner in a terminal, and tells an agent to stop and hand that line over. The unit stays
  open. `-SkipVerify` does NOT skip this gate: it skips what it skips today, and a `[feel]` unit closed
  with it and without the sign-off is refused in the same words.
- **A removed tag:** at the close of a task, `close-unit` compares the task's heading in the working
  copy of TASKS.md with the heading of the same task id in the committed version (HEAD). When the
  committed heading carries `[feel]` and the working one does not, the close is REFUSED before anything
  is ticked or committed, with exit 1, by a message that names the task and the removed `[feel]` tag
  and says that only the owner removes it; `-SkipVerify` and `-FeelReviewed` do not change that. A task
  that is not in the committed version has nothing to compare and is not refused by this check.
- **A human gate:** an open `[feel]` task is one only a human can clear, from the moment it is tagged.
  `doc-stats` treats it exactly as it treats an open `[human]` task today: `dad doc-stats -HumanGates`
  lists it, and a story that is not DONE and whose every open task is `[human]` or `[feel]` is waiting
  on a human gate and counts toward the `Human-gate WIP limit` of R46, above which (more waiting stories
  than the limit, R46a) `close-unit` refuses the
  first task of a new story. An open `[feel]` task that is EXEMPT is not a human gate: it is not listed
  as one and does not count toward the limit; `-HumanGates` lists it apart, as exempt, with its reason.
- **`grades/feel-exempt.txt`:** the owner's file; the gate does not depend on its existence (a project
  without it has no exemptions, and the gate applies wherever a task carries `[feel]`). One task id per
  line with its reason, read as `grades\e2e-exempt.txt` is read: the id is the text before the first
  `#`, trimmed; the reason is the text after it, trimmed; a blank line and a line that starts with `#`
  are skipped. The reason is REQUIRED: a line with no `#`, or with nothing but spaces after it, exempts
  nothing, and the gate applies to that id as if the line were not there.
  ```
  T12.3   # the wall shipped in 1.2 and the owner judged it then, before this gate existed
  ```
  `close-unit` closes an exempt `[feel]` unit without `-FeelReviewed` and prints a WARN that names the
  unit and quotes the reason and says that no feel review is recorded; it writes no `Feel-reviewed:`
  trailer. An exemption an agent wrote cannot be told from the owner's own edit, so nothing tries to:
  the agent prompts forbid an agent to write this file, and every exemption is put in front of the
  owner instead - the id WITH its reason is printed at every close of that unit, by
  `dad doc-stats -HumanGates`, in the first `[feel]` finding below, and in the end-of-scope report of
  `/build`.
- **The three `[feel]` findings** of `doc-stats -Findings`, all WARNs that block nothing:
  1. NO RECORDED FEEL REVIEW - TASKS.md has at least one CLOSED (ticked) task whose heading carries
     `[feel]`, whose id is not exempt, and for which no commit records a feel review: no commit whose
     subject begins with `<id>: ` has the trailer above in its body. It says so once, as `[ux]` and
     `[playtest]` do, names those task ids and names `-FeelReviewed`. Open `[feel]` tasks are not its
     business - they are human gates. The finding lists every exempt id with its reason.
  2. A CONTRACT PINS ANIMATION PARAMETERS (R54) - one of a contract's OWN lines in the design's
     `## Contracts` section, fenced code blocks INCLUDED, matches one of the shapes below; one finding
     per contract, naming the contract's id, the line number and the matched text. A contract that
     carries the owner's line (R54) is SKIPPED and listed by id as pinned by the owner, with the date:
     "the owner asked explicitly" is that line and nothing else, a bullet of the contract of the form
     `Feel pinned by the owner <YYYY-MM-DD>: <what was asked>`, read with
     `(?m)^\s*[-*+]\s*Feel pinned by the owner (\d{4}-\d{2}-\d{2}):\s*\S`, and written by
     architect-agent only, with the owner's own words after the colon. The owner's line counts only
     OUTSIDE a fenced code block: a line of that form quoted inside a fence pins nothing, so a contract
     that shows the line as an example is not exempted by its own example. (Shown with the `| ` gutter,
     which is NOT part of the line; the gutter stays for readers, and for a copy of the kit older than
     this rule, where a fenced line still pinned.)
     ```
     | - Feel pinned by the owner 2026-11-26: drift each photo by the formula I gave, do not retune it
     ```
     A contract's OWN lines. The section runs from the first `## Contracts` heading that is not inside
     a fence to the next `## ` heading that is not inside a fence. A contract starts at a heading line
     `### C<n>:` or `#### C<n><letter>:` that is not inside a fence, and that heading line is its first
     own line: a shape written in a contract's title is reported. Its lines run to the line before the
     next heading (`#` to `####`, followed by a space) that is not inside a fence. So a `### C<n>` owns
     the lines down to its first `#### ` heading and each lettered sub-contract owns its own; the
     owner's line of one id skips that id only, never its parent and never its sub-contracts. ONE kind
     of heading that is no contract heading still gives its lines to a contract: a `###` or `####`
     heading whose text begins with a contract id of the section followed by a space, read with
     `^#{3,4} (C\d+[a-z]?) ` - as `#### C2 worked example - ...` does. The lines under it, down to the
     next heading, are own lines of the contract with THAT id, wherever in the section the heading
     stands; they are scanned with it, and skipped with it when it carries the owner's line. The lines
     under any other heading of the section belong to no contract and are not scanned. A fence is the
     fence of C7: it opens at a line of optional whitespace and three or more backticks (an info word
     may follow) and closes at the next line of optional whitespace and at least as many backticks and
     nothing else; tildes open no fence; a fence that is never closed runs to the end of the file, and
     no heading after it starts or ends anything.
     The shapes are a LIST, deliberately short, of what an animation parameter looks like when it
     is written down; the bare words (keyframes, easing, drift, offset, animation, transition) and plain
     numbers with a unit never match, so a contract may name them, as this one and C8 do:
     ```
     @keyframes\s+[\w-]+\s*\{
     (cubic-bezier\(\s*[\d.]|steps\(\s*\d+\s*,)
     \b(animation|transition)(-[a-z-]+)?\s*:\s*[^;\n]*\d(ms|s)\b
     (?i)\b(dx|dy|offset[xy]|drift)\s*=\s*[^=\n]*[%*/]
     ```
     In words: a keyframes at-rule with its name and opening brace; an easing function - the bezier
     curve with its first argument, or the stepping function with its count AND a second argument; a
     CSS animation or transition declaration, the property name in lower case, that carries a duration
     written as CSS writes it, the unit directly after the number; a drift, a dx, a dy or an
     x- or y-offset variable assigned an arithmetic expression (the formula quoted in R54 is one). The
     first three are case-sensitive; the fourth is not. Each is applied to one line at a time. When
     several lines of a contract match, the finding names the FIRST of them, top to bottom; when two
     shapes match that line, it quotes the match of the shape that stands first in the list; the quoted
     text is what the shape matched, not the whole line. None of the four matches its own pattern
     text, and the suite runs the finding over the kit's OWN design and expects no such finding.
     Three behavioural lines that the first version of this list reported are NOT matched, and the
     suite holds each: a bullet whose bold label is the word Transition and whose text is a prose
     timing with a space between the number and its unit; a pagination offset - the bare word, no x and
     no y - computed from a page number and a page size; a call of the stepping function with a single
     number. Exact timings and layout coordinates written as prose are NOT matched - they cannot be
     told from a behavioural limit such as "appears within 1 s" - and stay the business of
     architect-agent's prompt (R54). A behavioural line that a shape reports all the same is reworded;
     the finding is a WARN and blocks nothing.
  3. A SIGN-OFF FROM A HIDDEN OR NON-INTERACTIVE HOST - a CLOSED (ticked) task whose heading carries
     `[feel]`, whose id is not exempt, and for which a commit whose subject begins with `<id>: ` has the
     `Feel-reviewed:` trailer AND a `Feel-host:` line (read with `(?im)^\s*Feel-host:\s*window=(\w+)`)
     whose window word is anything but `visible`. It names the task id, the commit and the host line as
     written, once per task, and says that the sign-off may not have been typed by a person and that the
     owner is asked to confirm it. A commit with the `Feel-reviewed:` trailer and NO `Feel-host:` line
     (a sign-off recorded before this rule) is not reported by this finding, and a task with no
     `Feel-reviewed:` trailer at all is the first finding's business, not this one's. When the host line
     is `unknown`, the finding says so in those words and does not call the sign-off forged.
- **UNVERIFIED motion:** when `ux-agent` or `qa-agent` reports the motion of a `[feel]` unit UNVERIFIED
  (C8, codes 3 and 4, or no frames at all), nothing about the gate changes and nothing can waive it: the
  orchestrator passes the word UNVERIFIED and the tool's message to the owner with the protocol, and the
  unit stays open until the console sign-off. When `ux-agent` reports the motion UNVERIFIED on a unit
  that is NOT tagged, `/build` itself writes `[feel]` into that task's heading in TASKS.md - in the
  place "The tag" gives - and says in its output that it did and why; from then on the unit is a
  `[feel]` unit in every respect, the gate included.
- **Standing answers and unattended runs:** a standing answer ("take your recommended option") is given
  to a model, and the input a model is given is not a console, so a standing answer cannot satisfy the
  gate; nothing else is needed to exclude THAT. It does not follow that no agent can satisfy the gate:
  see "The limit of the check" under the sign-off - an agent with a shell can open a console of its own,
  and the `Feel-host:` line and the third finding are what make that visible afterwards. A `/build` run that reaches its end of scope with open `[feel]` tasks lists
  them in its end-of-scope report - the `[feel]` lines of `dad doc-stats -HumanGates`, each with its
  sign-off command line - and every exempt id with its reason.
- **Invariant(s):** (i) a `Feel-reviewed:` trailer exists only where `close-unit` ran with
  `-FeelReviewed` on a console, for a task whose heading carries `[feel]`; (ii) a refused close leaves
  TASKS.md, STORIES.md, the index and the git history as they were; (iii) a `[feel]` task is ticked by
  a sign-off or by an exemption with a reason, and by nothing else - `-SkipVerify` included; (iv) no
  result of `dad motion-check`, of ux-agent or of playtest-agent closes a feel unit; (v) `-UxReviewed`
  and `-Playtested` behave as before, in a project with `[feel]` tasks and in one without; (vi) no
  agent removes a `[feel]` tag or writes `grades/feel-exempt.txt`, and no closed task is tagged
  afterwards by `/taskmap`; (vii) the `Feel-host:` line is written beside every `Feel-reviewed:` line
  that `close-unit` writes, from what it read of its own process, and from no argument.
- **Worked example.** Story S12 of a general project (no TEDD) has three tasks; T12.1 and T12.2 are
  ticked, and TASKS.md holds:
  ```
  | ### [ ] T12.3 - [feel] the photo wall drifts as STYLE.md Motion describes   (Story S12)
  ```
  `/build` has built it, ux-agent has reviewed it on a contact sheet, qa-agent's acceptance ran
  `dad motion-check` (exit 0), and playtest-agent returned its protocol. An agent that now runs
  `dad close-unit -Id T12.3 -Title "photo wall drift"` gets, with exit 1 and nothing ticked or committed:
  ```
  [close-unit] FEEL GATE - 'T12.3' is NOT closed. Nothing was ticked or committed.
  ```
  followed by the sign-off line and the instruction to hand it to the owner. The same agent trying
  `dad close-unit -Id T12.3 -Title "photo wall drift" -FeelReviewed -FeelNote "looks fine"` gets, with
  exit 3 and nothing ticked or committed:
  ```
  NOT closed: a feel sign-off is the owner's own look, and input is not a console.
  Run it yourself in a terminal:  dad close-unit -Id T12.3 -Title "photo wall drift" -FeelReviewed -FeelNote "looks fine"
  ```
  `dad doc-stats -HumanGates`, in a project whose CLAUDE.md says `- Human-gate WIP limit: 3`, prints:
  ```
  == human gates: D:\work\photo-cms ==
    [ ] * T12.3 - [feel] the photo wall drifts as STYLE.md Motion describes   (Story S12)

    1 open human task(s). * = the ONLY thing its story is waiting for (1 stor(y/ies): S12).
    limit (CLAUDE.md 'Human-gate WIP limit'): 3
  ```
  The owner watches the page for a minute at two window sizes, as the protocol says, and types in a
  terminal:
  ```
  dad close-unit -Id T12.3 -Title "photo wall drift" -FeelReviewed -FeelNote "far photos drift slower than near ones; new upload develops in; reduced motion holds still"
  ```
  The task is ticked, S12 rolls up, and the commit `T12.3: photo wall drift` carries in its body the
  paragraph:
  ```
  Feel-reviewed: far photos drift slower than near ones; new upload develops in; reduced motion holds still
  Feel-host: window=visible; parent=cmd
  ```
  `dad doc-stats -HumanGates` then prints `  none open.` and the limit line, and the first `[feel]`
  finding is gone. Counter-example that MUST refuse: the unattended run whose standing answer was "take
  your recommended option" reaches T12.3 - both closes above are refused, T12.3 stays open, and the
  end-of-scope report lists it with its sign-off line.
  Five more refusals and non-refusals, each starting again from the open T12.3 above.
  (a) The tag removed: an agent edits the heading to
  `[ ] T12.3 - the photo wall drifts as STYLE.md Motion describes   (Story S12)` and runs
  `dad close-unit -Id T12.3 -Title "photo wall drift"`, with `-SkipVerify` or without: HEAD's heading
  of T12.3 carries `[feel]` and the working one does not, so the close is refused with exit 1, the
  message names T12.3 and the removed `[feel]` tag, and nothing is ticked or committed.
  (b) The flag where there is no gate: the owner, at a console, types
  `dad close-unit -Id T12.2 -Title "photo store" -FeelReviewed -FeelNote "fine"` - T12.2's heading has
  no `[feel]` - or the same with `-Id S12`: each is refused with exit 1 and a message that says the
  flag is for a `[feel]` task; no trailer is written.
  (c) An exemption: `grades/feel-exempt.txt` holds the line
  `T12.3   # the wall shipped in 1.2 and the owner judged it then, before this gate existed`. Then
  `dad doc-stats -HumanGates` does not list T12.3 as a human gate, S12 does not count toward the limit,
  and T12.3 is listed as exempt with the reason `the wall shipped in 1.2 and the owner judged it then,
  before this gate existed`; `dad close-unit -Id T12.3 -Title "photo wall drift"` closes it, prints
  the WARN that names T12.3, quotes that reason and says no feel review is recorded, and writes no
  trailer; the first finding does not name T12.3 as unreviewed and lists it with its reason. Had the
  line been `T12.3` alone, or `T12.3   #`, it would exempt nothing and the close would be refused as at
  the top of this example.
  (d) A tag added: in story S13, ux-agent reports the motion of the untagged T13.1 UNVERIFIED (C8 exit
  3, no browser). `/build` rewrites the heading, says that it tagged T13.1 `[feel]` because its motion
  is UNVERIFIED, and T13.1 is from then on refused without the sign-off:
  ```
  | ### [ ] T13.1 - the upload tile develops in   (Story S13)
  | ### [ ] T13.1 - [feel] the upload tile develops in   (Story S13)
  ```
  A later `/taskmap` re-run finds the open T13.2 and the ticked T12.1 experiential: it tags T13.2,
  leaves T12.1 as it is, and its report says `[feel]` was added to T13.2.
  (e) A console of the agent's own: an agent runs the sign-off of T12.3 through
  `Start-Process powershell -WindowStyle Hidden -Wait`; the child's input is a console, so the check
  passes and the close is made, and the commit body carries
  ```
  Feel-reviewed: looks fine
  Feel-host: window=hidden; parent=powershell
  ```
  `dad doc-stats -Findings` then prints the third `[feel]` finding, naming T12.3, that commit and the
  line `window=hidden; parent=powershell`, and asking the owner to confirm the sign-off. Nothing is
  refused and nothing is undone: the record is the remedy, and the owner decides.
- **Edge cases (decided 2026-11-26 (human)):** `-FeelReviewed` typed for an untagged task or for a story
  id is refused FIRST, with exit 1, whether or not the input is a console - the order of the change flow
  (C7): every refusal comes before the console check. Exemptions have their OWN `[feel]` line in
  `doc-stats -Findings`, printed whenever `grades/feel-exempt.txt` exempts at least one task, also when
  no closed task lacks a review. `close-unit` compares a heading with the last commit; `doc-stats`
  ADDITIONALLY reports, as a `[feel]` line, a task whose heading carried `[feel]` in any earlier commit
  of the task map and does not carry it now, so a removal that was committed first is still seen.
  Recorded 2026-12-05 (human), as built: the exemptions line lists every line of the file that holds an id
  and a reason, whether or not that id is a `[feel]` task of the task map. DECIDED 2026-12-05 (human), NOT
  BUILT YET (next release): a line the owner writes in `grades/feel-exempt.txt` acknowledges ONE removal
  of a `[feel]` tag and silences that removal's `[feel]` line; the file stays the owner's alone. The
  two bans - removing a `[feel]` tag, adding an exemption - are written into the prompts of the agents
  that write the task map or close units (dev-agent, qa-agent, ui-agent, hygiene-agent, taskmap-agent)
  and into `/build`. A contract "pinned by the owner" is listed as an informational line, not a WARN.
- **Out of scope:** judging the feel - that is the person's; changing `-UxReviewed`, `-Playtested`, the
  `[ux]` and `[playtest]` findings or the playtest of an experience project; a sign-off given in chat, in
  a file or by a standing answer; a blocking form of any finding; PREVENTING a sign-off typed through a
  console an agent opened for itself (the owner chose on 2026-12-03 to detect and record, not prevent);
  changing the console check of `source-tier.ps1` or `dad change-apply`, which share the limit stated
  above.

### C10: R58 agent model pins - the table in models.json, what install writes, per mode
- Amended 2026-12-07 (human), change roster-and-epic-checks.
- **Status: DECIDED 2026-11-26 (human).** Implemented by S58 (closed 2026-11-28, 306af4e).
- **Decision:** `models.json` holds ONE table, agent -> alias. `install.ps1`, after it has copied the
  agent files from `global\agents\` into the Claude Code profile (`%USERPROFILE%\.claude\agents\`),
  writes one `model: <cloud id>` line into the frontmatter of every installed copy the table names
  when the mode is Cloud or Hybrid, and leaves every installed copy WITHOUT a `model:` line when the
  mode is Local. The files under `global\agents\` in the repository are read and never written.
- **The table:** a top-level object `agentModels` in `models.json`. The key is the agent's name - the
  `name:` of its file, which is the file name without `.md`; the value is the `alias` of one entry of
  the `models` list, never a model id. The key name is camelCase with no prefix, as the file's other
  top-level keys are (`embedModel`, `smallFastModel`, `cloudSmallFast`), and a string
  `_agentModelsComment` beside it says who reads the table, as `_cloudComment` and `_retiredComment` do
  for theirs. The complete table is the 19 agents of R58. An agent that is ABSENT from the table gets
  no pin: its installed copy has no `model:` line in any mode. A value that is not the `alias` of an
  entry of `models` is an install ERROR that names the agent and the alias.
- **The line written:** exactly `model: <cloud id>` - the key, a colon, one space, then the `cloud`
  value of the `models` entry whose `alias` is the table's value, and nothing after it. Its place is
  given by rule, not by line number: the frontmatter is the lines between the file's first line, `---`,
  and the next line that is `---`; the `model:` line is the LAST line of the frontmatter, directly
  above the closing `---` (every kit agent file has `name:`, `description:`, `tools:` in that order, so
  it follows `tools:`). A frontmatter line that already begins with `model:` is REPLACED by it, so an
  installed copy never holds two. Nothing below the closing `---` is read for this or changed. The
  file stays ASCII with no BOM, and the new line ends as the other frontmatter lines of that file end
  (CRLF or LF, as found).
- **Per mode** - the mode is the one the install resolved and prints, whether a switch gave it or not:

  | Mode | Installed copy of an agent in the table | Installed copy of an agent not in it |
  |---|---|---|
  | Cloud | one `model: <cloud id>` line | no `model:` line |
  | Hybrid | the same line as in Cloud | no `model:` line |
  | Local | no `model:` line | no `model:` line |

  An install that CHANGES the mode leaves the copies as that table says for the new mode: a line left
  by an earlier Cloud or Hybrid install is removed by a Local install, and a Local install followed by
  a Cloud one pins again. There is no switch that pins in Local.
- **Idempotence:** a second install of the same mode from the same kit changes no byte of any
  installed agent file.
- **Who else touches the pins:** `dad doctor` REPORTS them (its wording is in "Open"). `use-model`
  neither reads the table nor writes a `model:` line: changing the model of the conversation changes
  no pin. Copies of the agent files made for Copilot CLI - C5b names `%USERPROFILE%\.copilot\agents\`
  and a project's `.github\agents\` - never get a `model:` line from this contract, and
  `install.ps1 -CopilotCli` changes nothing about the pins (unmeasured there, R37c).
- **Invariant(s):** (i) no file under `global\agents\` is modified by an install, and none carries a
  model id; (ii) an installed copy holds at most one `model:` line, inside its frontmatter; (iii) in
  Local no installed copy of a kit agent holds one; (iv) every id written is the `cloud` value of a
  `models` entry at the time of the install - the table itself holds aliases only; (v) apart from that
  one line, an installed copy is what the install wrote before this contract.
- **Worked example.** `models.json` holds, among its `models`, `dev` with `"cloud": "claude-sonnet-5-5"`,
  `quality` with `"cloud": "claude-opus-5-5"` and `fast` with `"cloud": "claude-haiku-5-5"`, and this
  excerpt of the table:
  ```
  "agentModels": {
    "architect-agent": "quality",
    "dev-agent": "dev",
    "doc-researcher": "fast"
  }
  ```
  `global\agents\dev-agent.md` begins, and after every install still begins (the two long lines are
  shortened here):
  ```
  ---
  name: dev-agent
  description: Implements ONE self-contained story in the project's language/stack, ...
  tools: Read, Write, Edit, Grep, Bash, mcp__local-tools__search_datasheets, ...
  ---
  ```
  After `install.ps1 -Cloud`, `%USERPROFILE%\.claude\agents\dev-agent.md` begins:
  ```
  ---
  name: dev-agent
  description: Implements ONE self-contained story in the project's language/stack, ...
  tools: Read, Write, Edit, Grep, Bash, mcp__local-tools__search_datasheets, ...
  model: claude-sonnet-5-5
  ---
  ```
  and the installed `architect-agent.md` carries `model: claude-opus-5-5`, `doc-researcher.md`
  `model: claude-haiku-5-5`. `install.ps1 -Hybrid` gives the same three lines. Running
  `install.ps1 -Cloud` again changes no byte. After `install.ps1 -Local` the installed `dev-agent.md`
  begins as the repository's file does - the five lines of the first block above, no `model:` line -
  and so do the other two. Counter-example that MUST fail: with
  `"qa-agent": "sonnet"` in the table the install reports an error that names `qa-agent` and `sonnet`,
  because no `models` entry has that alias; `"qa-agent": "claude-sonnet-5-5"` fails the same way - a
  model id is not an alias.
- **Edge cases (decided 2026-11-26 (human)):** `dad doctor` prints ONE summary line for the pins (how
  many agents are pinned, and the mode) and a WARN naming every installed agent whose `model:` line
  disagrees with the table and the mode, with "re-run install.cmd". A table key for which
  `global\agents\` has no file is an install WARN and the install goes on. An alias that is not in
  `models`, or whose `cloud` value is missing or empty, is an install ERROR naming it; the whole table
  is checked BEFORE any agent file is written, so an error leaves every installed copy as it was. If
  the first task's real run does not confirm the documented behaviour (the field, the precedence), the
  story STOPS there and goes back to the owner - nothing is built on an unconfirmed harness behaviour
  (R37c). `uninstall.ps1` needs nothing new: it removes the installed agent files whole.
- **Out of scope:** pins in Local; a per-project override of the table; pinning the model of the
  conversation itself; agent files the kit did not install; the Copilot CLI copies; the choice of
  which alias suits which agent beyond the table of R58.
### C11: R60 dad ux-run - the scenario file, the step verbs, selection, the evidence folder, exit codes
- Added 2026-12-07 (human), change ux-gate-harness.
- **Status: PROPOSED 2026-12-05 (change ux-gate-harness).** Not yet implemented.
- **Decision:** one kit script behind `dad ux-run`, PowerShell 5.1, Windows-first, dot-sourcing the
  browser and capture functions of `motion-check.ps1` (C8) rather than copying them: one CDP client, one
  browser-start routine, one frame scorer in the kit. It reads ONE scenario file, runs the selected
  steps in ONE browser session in file order, and writes ONE evidence folder per run.
- **Command line:**
  ```
  dad ux-run <scenario> [-Unit <id>] [-Steps <list>] [-List] [-Headless] [-Out <dir>]
                        [-ProjectDir <dir>] [-Browser auto|edge|chrome|<path.exe>]
  ```
  `<scenario>` is a path, or a bare name resolved to `docs\ux\<name>.ftux.md` under `-ProjectDir`
  (default: the current directory). `-Unit` names the task the run is evidence for (default: the
  scenario's `Unit:` line; with neither, `adhoc`). `-Steps` is a comma list of step numbers and ranges
  (`3,5-7`); without it, at a console, the runner prints the steps and asks for that list (`a` = all,
  `q` = quit, Enter = all); with input that is not a console it runs all. `-List` prints the numbered
  steps and their verbs and exits 0 without starting a browser. `-Headless` forces headless at a console;
  without it the browser is headed at a console and headless otherwise. `-Out` overrides the evidence
  folder's parent (default `grades\ux\`).
- **The scenario file:** Markdown. The first lines may hold `Unit: <id>` and `Url: <base url>`. A step is
  a line `<n>. <verb> <arguments>` at the start of a line, numbered from 1 without gaps (a gap or a
  repeated number is a parse error, exit 2); every other line is prose shown to the person before the
  step that follows it. Arguments are separated by spaces; an argument holding a space is in double
  quotes; a CSS selector is one argument. The file is ASCII.
- **The verbs** (the complete list; any other verb is a parse error, exit 2):

  | Verb | Arguments | Does | Result |
  |---|---|---|---|
  | open | `<url or path>` (relative to `Url:`) | navigates, waits for load | PASS / FAIL (load error) |
  | click | `<css>` | clicks the first match | FAIL when no match |
  | type | `<css> "<text>"` | focuses, types literal text | FAIL when no match |
  | press | `<key>` (`Enter`, `Tab`, `Escape`, `ArrowDown`, ...) | key down + up | PASS |
  | wait | `<ms>` or `<css>` | sleeps, or waits up to 10 s for a match | FAIL on time-out |
  | resize | `<width>x<height>` | sets the viewport | PASS |
  | reduced-motion | `on` / `off` | emulates `prefers-reduced-motion` | PASS |
  | expect | `<css> ["<text>"]` | a match exists (and holds the text) | FAIL otherwise |
  | expect-not | `<css>` | no match exists | FAIL otherwise |
  | shot | `<label>` | screenshot, `NN-<label>.png` | FAIL when capture fails |
  | motion | `<label> [frames] [intervalMs]` | C8 frames + scores + contact sheet in the SAME page load | MOVING / STATIC / UNVERIFIED |
  | ask | `"<question>"` | shows the question, records the person's answer verbatim | ANSWERED / UNANSWERED |

  `motion` reports STATIC as a step result, not a FAIL, and never changes the exit code by itself; the
  feel is the person's and ux-agent's (R55, R56). An ASK answer is free text ended by Enter; an empty
  answer is recorded as `(no answer)` and counts as ANSWERED; a step is never re-asked silently.
- **Evidence folder:** `<Out>\<unit>\<yyyymmdd-hhmmss>\` holding `run.jsonl` (one JSON object per run
  step: `step`, `verb`, `args`, `start` ISO 8601 UTC, `ms`, `result`, `file` or null, `note`),
  `NN-<label>.png` per `shot`, `NN-<label>\` per `motion` (C8's frames, `contact-sheet.png`,
  `summary.json`), `answers.md` (each ASK: the question and the answer verbatim), and `summary.md`: the
  scenario path and its git blob id, the unit, the browser and its version, the steps selected, a table
  of step / verb / result / file, the host line `Ux-host: window=<w>; parent=<p>` from
  `Get-FeelHostLine` (C9), and the complete sign-off line for the unit. All text files ASCII, LF, no BOM;
  JSON no BOM. The folder is NOT under `_tmp\` (the story close sweeps `_tmp\`), and nothing in it is
  deleted by `dad tidy`.
- **Exit codes:** `0` every selected non-ASK step ended PASS, MOVING, STATIC or ANSWERED/UNANSWERED;
  `1` at least one step FAILED (the run goes on to the end and records every step); `2` a bad call or a
  scenario parse error - nothing is started, no folder is written; `3` no browser could be started (as
  C8); `4` the browser started but a capture failed in a way that left no evidence. No exit code is a
  feel sign-off: `0` included.
- **Worked example:** `docs\ux\landing.ftux.md`:
  ```
  Unit: T5.4
  Url: http://localhost:5173/
  The first thing a new visitor sees: the drifting background behind a still panel.
  1. resize 1280x800
  2. open /
  3. expect "main .panel"
  4. motion drift 4 1500
  Watch the shapes for ten seconds before answering.
  5. ask "Does the background drift slowly behind a panel that stays still?"
  6. reduced-motion on
  7. motion drift-reduced 2 1500
  8. ask "With reduced motion on, does the background stop?"
  ```
  `dad ux-run landing -Steps 1-5` at a console opens a headed Edge, runs steps 1-4, shows the prose line
  and the question of step 5, records the answer, and writes
  `grades\ux\T5.4\20261205-153000\` with `run.jsonl` (5 lines), `04-drift\contact-sheet.png`,
  `answers.md` (1 answer), `summary.md`; it exits 0 and prints
  `dad close-unit -Id T5.4 -Title "<short title>" -FeelReviewed -FeelNote "<what I saw> (evidence: grades/ux/T5.4/20261205-153000)"`.
  The same call with redirected input runs steps 1-5, records step 5 as UNANSWERED, and exits 0; the
  `[feel]` gate of T5.4 stays open either way until the person types the sign-off at a console.

### C12: R65-R67 Basalt as a named local server - the servers manifest, selection, the readiness check, the generated config, teardown
- Amended 2026-12-18 (human), change restamp-contract-status.
- **Status: DECIDED 2026-12-14 (human, `/design`; `-WithOllamaModels` by change
  `basalt-ollama-models-switch`); IMPLEMENTED in S79.**
- **Evidence:** `docs/measurements/basalt-20261214.md` (the owner's verdict WORKS, 2026-12-14). Measured
  versions: Basalt v0.7.3 (`basalt-v0.7.3-windows-x64.zip`), Ollama 0.40.22, Claude Code 2.1.335, NVIDIA
  driver 610.88, CUDA toolkit 13.5 (cuBLAS 13), uv 0.11.6, CPython 3.12.13; RTX 5080 16 GB, 62 GB system
  memory, Windows 11 (R65 (h)). Pack A `Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt` served as `qwen4`.
  Nothing here holds for another card or another Basalt version until measured.
- **Decision - Basalt is NEVER chosen automatically.** The owner withdrew the automatic default of R65 (d):
  Basalt answers only where it was NAMED. C6's three modes do not change; the server is a choice INSIDE
  Local and Hybrid.
  - `install.ps1 -Local -Server Basalt` and its shortcut `install.ps1 -LocalBasalt` (exactly equal; NOT a
    fourth mode - the mode is Local). `install.ps1 -Hybrid -Server Basalt` makes Basalt answer
    `local_generate`. `-Server Ollama` names Ollama.
  - No server named: the RECORDED server if one is recorded, else Ollama. A machine where Basalt was never
    named never gets it. A re-install with no server named keeps the recorded server, as C6 keeps the mode
    (so `-Local` typed after an earlier `-LocalBasalt` stays on Basalt and the install line says so;
    `-Server Ollama` switches back).
  - Usage errors (non-zero exit, nothing changed): `-Server` or `-LocalBasalt` with `-Cloud`;
    `-LocalBasalt` with `-Hybrid` or with `-Server Ollama`. A Cloud install does not change the recorded
    server. `-WithOllamaModels` with `-Cloud` is a usage error too.
  - `-WithOllamaModels` (the owner, 2026-12-14) is an optional install switch for a comprehensive
    install: on a Basalt selection (`-LocalBasalt`, `-Local -Server Basalt`, `-Hybrid -Server Basalt`,
    or a recorded Basalt with no server named) the install ALSO pulls and builds the Ollama chat models,
    as a Local or Hybrid install on Ollama does today. Without it, a Basalt selection pulls and builds NO
    Ollama chat model; the embedding and vision models are pulled in every selection. It changes what is
    pulled, never what is selected: the server, the env values and the generated config are the same
    bytes with it or without it. It is NOT recorded: each install does what was typed, and an install
    without it removes no model an earlier install pulled. On an Ollama selection it changes nothing and
    one NOTE line says so.
  - `-Server` is install-time only. `use-model` does not take it; it switches among the models the
    recorded server serves and names the server it talks to. An alias that server does not serve is an
    error naming the aliases it does serve.
- **Where it is recorded** (installed `settings.json` `env`, as C6 reads the mode back from there):
  `DRDAD_LOCAL_SERVER` = `basalt` (absent = Ollama, so an existing install behaves as today, R67 (b));
  `DRDAD_BASALT_DIR` = the folder given by `-BasaltDir <folder>` (kept on re-install; `-BasaltDir` is
  required the first time Basalt is named); `DRDAD_BASALT_PACK` only when `-BasaltPack <file>` overrides
  the manifest's pack (a path relative to `DRDAD_BASALT_DIR`, or absolute).
- **The readiness check (the stand-in for `doctor`; v0.7.3 has none).** Two stages; every check is from the
  record.
  - INSTALL-TIME (static; the server need not be running), in this order, the first failure is the
    reason: (1) `DRDAD_BASALT_DIR` is set and the folder exists; (2) `<dir>\bin\basalt.exe` exists;
    (3) `<dir>\bin\basalt.exe --version` exits 0 and prints `v<major>.<minor>.<patch>` that is >= the
    manifest's `minVersion` (0.7.3) - a failure here names cuBLAS 13 on `PATH` as the likely cause (record
    step 1); (4) `<dir>\.venv\Scripts\python.exe` exists; (5) the pack file exists. A version newer than
    `measuredVersion` passes with one INFO line. The card is not checked separately.
  - RUN-TIME (`dad doctor`, `use-model`): `GET <baseUrl>/health` answers within 5 s with `loaded` true,
    `model` equal to the configured served name, and `max_context` >= the configured `maxContext`. The
    exact JSON shape of `/health` is taken from the record's reading and is verified in the first wiring
    story.
  - A NAMED Basalt (on this install or recorded from an earlier one) that fails the install-time check is
    REFUSED: one line with the reason, a non-zero exit, nothing written. There is NO fallback to Ollama;
    the refusal line says `-Server Ollama` switches.
- **Who starts it (R67 (h)):** the owner. The kit expects Basalt running and never starts a server. The
  install line, `use-model` and `dad doctor` print the exact start command when needed:
  `Set-Location "<dir>"; .\bin\basalt.exe serve --config "<config>" --fit-max-tokens` (the measured form;
  load about 7 s).
- **The generated config (R67 (e): ONE place, from the manifest).** The install writes
  `%USERPROFILE%\.claude\drdad\basalt_config.json` (UTF-8, no BOM) from the selected server's manifest
  entry: the absolute pack path, `alias` = the served name, `gpu`, `kv`, `max-context`,
  `"fit-max-tokens": true`, and `server.port` taken from `baseUrl`. The kit never writes Basalt's own
  `basalt_config.json`. If the first wiring story shows that a config outside the Basalt folder or an
  absolute pack path does not work, the kit writes `<dir>\drdad_basalt_config.json` instead and the
  install line SAYS so; that is the only file the kit ever writes into the owner's folder.
- **The output cap:** Basalt refuses prompt + max_tokens > context and never truncates (record step 5;
  the kit's own `CLAUDE_CODE_MAX_OUTPUT_TOKENS` is 64000). The generated config sets `fit-max-tokens` AND the
  start command passes `--fit-max-tokens`; the kit does not lower `CLAUDE_CODE_MAX_OUTPUT_TOKENS`.
  Measured 2026-12-16 (`docs/measurements/basalt-local-fishtank-20261216.md`): Basalt recomputes the cap on
  every request ("answer-room auto", about window - prompt - 8): `thinking budget 35558 tokens, output cap
  47431` at pp=18097, and cap 72 (thinking budget 20, `end=length`) at pp=65456.
- **The context:** Claude Code assumes 1M for the unknown name `qwen4` and will not compact before the
  server's 65536 (record). The kit STATES this in the install line and the README; it sets no Claude Code
  context setting (none is known from a source - a to-measure item).
  Measured 2026-12-16 (Claude Code 2.1.335, Basalt v0.7.3, kit 0.66.3; `docs/measurements/basalt-local-fishtank-20261216.md`):
  compaction fires AT or AFTER the window, not before it - 5 automatic compactions at 65,704 / 65,719 / 67,222 /
  65,938 / 47,529 tokens and 1 manual at 65,717. Basalt refused 22 requests with
  `engine reported request exceeds the context window: prompt (N tokens) leaves no room to answer in the context (65536); requests are never truncated`
  (N repeats at 65588-65590 and otherwise runs to 72924, so it is not a precise size; refusals come in pairs or
  triples as Claude Code retries). The largest prompt answered was 65,527. The refusals and retries are the measured
  cost of Claude Code assuming 1M; the session still finished.
- **What install writes, per selection** (beside what C6 and C10 already write; C10's pins are unchanged -
  Local writes none):
  - Local + Basalt: `ANTHROPIC_BASE_URL` = Basalt's `baseUrl`; the conversation model (where Local writes
    it today) AND `ANTHROPIC_SMALL_FAST_MODEL` = the served name of the server's `defaultModel`; the same
    dummy auth token Local writes today; `DRDAD_LOCAL_SERVER`, `DRDAD_BASALT_DIR`.
  - Hybrid + Basalt: the agent loop stays Cloud; `LOCALTOOLS_DRAFT_URL` = `<baseUrl>/v1/chat/completions`
    and `LOCALTOOLS_DRAFT_MODEL` = the served name (where Hybrid writes `LOCALTOOLS_HYBRID` today);
    `DRDAD_LOCAL_SERVER`, `DRDAD_BASALT_DIR`. No Ollama draft model is loaded (R67 (g)).
  - `local-tools`: `LOCALTOOLS_DRAFT_URL` absent = today's `OLLAMA_HOST` + `/api/chat`. Present =
    OpenAI-style POST with `reasoning_effort: "none"` (thinking off), the shape the record measured with
    curl. `local_generate` against Basalt is NOT measured: the first Hybrid wiring story measures it as an
    acceptance item, and the fence of R34 (c) is unchanged.
  - Ollama keeps embeddings and vision in every selection (`/v1/embeddings` on Basalt: HTTP 501).
  - What is pulled from Ollama on a Basalt selection: the embedding and vision models always; the chat
    models (the `-cc` builds, and for Hybrid the draft model) only with `-WithOllamaModels`. The install
    prints one line saying which was done, after the mode line:
    `ollama: embedding and vision models only - chat models not pulled (-WithOllamaModels pulls them).`
    or `ollama: embedding, vision and chat models pulled (-WithOllamaModels).` With the switch on a
    Hybrid (Basalt) install the draft model is pulled and still not used: `local_generate` stays on
    Basalt (R67 (g)). On an Ollama selection:
    `NOTE: -WithOllamaModels changes nothing on an Ollama selection - the chat models are pulled already.`
- **The same aliases on every server, and a second Basalt model (the owner, 2026-12-14).** A model
  keeps ONE alias whichever server serves it: `quality` is Qwen4-35B-A3B on Ollama (a `-cc` model) and
  on Basalt (a pack); `rebel` is the abliterated Qwen4 on Ollama today and MAY be a second entry of
  Basalt's `models` list. `use-model` with no argument prints the recorded server, then one line per
  alias it serves - `<alias> -> <served name>  <what it is>`, the default marked - then one line
  `not served here (<other server> only): <aliases>`. `use-model <alias>` on Basalt writes the served
  name where Local writes the model today; Basalt loads ONE model at a time and swaps when a request
  names another [S035], so no second server and no re-install is involved. The generated config lists
  every Basalt entry whose pack file exists; an entry whose pack is absent is left out and `use-model`
  names it as `not downloaded`.
  The listing's exact lines (shown to the owner 2026-12-14): `server: Basalt (http://127.0.0.1:8080)`,
  then per alias two spaces, the alias, ` -> `, the served name, two spaces, the entry's `label` (a new
  short manifest field per server model; on Ollama the `-cc` name stands as the served name and the
  first clause of `role` up to ` - ` as the label), and ` [default]` after the server's default model;
  an absent pack prints ` [not downloaded]` in the same place; last, when the other server serves
  aliases this one does not, `not served here (Ollama only): dev, coder, ...` in manifest order - the
  line is omitted when that list is empty, and on an install where Basalt was never named the listing
  is today's output with the `server: Ollama (<baseUrl>)` line added first.
  The `rebel` entry on Basalt is NOT listed until a pack is MEASURED on the owner's machine (R65 (f)):
  no abliterated pack sized for a 16 GB card is published - the five found are NVFP4 packs of about
  32 GiB or more whose experts partly stay in system RAM [S068-S072], and the STQ method of pack A is
  not a published converter [S073]; none is reported on v0.7.3 with Windows and this card. The owner
  downloads the pack (the kit never does); the record names it, its publisher and its speed beside
  pack A's; the entry's role text says what the manifest's Ollama `rebel` entry says today - a
  third-party upload with refusal behaviour reduced, opt-in, never a default, no agent mapped to it -
  and the documents give its purpose in the owner's words: offline work on the owner's own lab
  hardware. A swap's cost (load seconds, and whether Windows can keep the other model parked in
  RAM [S035] - the v0.7.3 zip's own configuration page says `model-cache-mib` is Linux only, which no
  captured source holds yet) is a to-measure item of that record.
- **Thinking level (R66 (c)):** through Claude Code, the server's default; the kit sets none. For
  `local_generate`, off (`reasoning_effort: "none"`).
- **Agent model pins:** the kit relies on no INFERRED behaviour (the record infers that Basalt answered a
  Cloud-pinned name with its loaded model). Every model name the kit writes for a Basalt selection is a
  name the server serves.
- **Invariants (`dad doctor` checks them):** (I1) the mode line is `Cloud`, `Local (Ollama)`,
  `Local (Basalt)`, `Hybrid (Ollama)` or `Hybrid (Basalt)`, read from the installed env; (I2) Local (Basalt):
  `ANTHROPIC_BASE_URL` equals Basalt's `baseUrl`, and the conversation model and
  `ANTHROPIC_SMALL_FAST_MODEL` are served names of that server; Hybrid (Basalt): `LOCALTOOLS_DRAFT_URL`
  equals `<baseUrl>/v1/chat/completions`; (I3) the generated config exists and regenerating it from the
  manifest and env gives the same bytes; (I4) when Basalt is recorded, the install-time check passes and
  the run-time check runs - if `/health` does not answer, the start command is printed (a WARNING, not
  a failure); (I5) Ollama's embedding and vision models are checked as before. Crash rule: an install
  writes the generated config first and the env values last, so an interrupted install is repaired by
  re-running it; a refused install writes nothing.
- **Idempotence:** a second install with the same selection changes no byte of the generated config or
  of the env values.
- **Teardown (R67 (f), R37 (e)):** `uninstall.ps1` removes `DRDAD_LOCAL_SERVER`, `DRDAD_BASALT_DIR`,
  `DRDAD_BASALT_PACK`, `LOCALTOOLS_DRAFT_URL`, the `LOCALTOOLS_DRAFT_MODEL` value the install wrote for
  Basalt, and the generated config (the kit path, or
  `<dir>\drdad_basalt_config.json` if the fallback was used - that one file only). It never removes the
  Basalt folder, its `.venv`, a pack, CUDA or anything else the owner installed. Tested against a sandbox.
- **Worked example:** the `servers` section added to `models.json`:
  ```json
  "_serversComment": "Local model servers. Ollama serves the 'models' list above; Basalt is used only when named at install (C12).",
  "servers": [
    {"id": "ollama", "baseUrl": "http://localhost:11434", "baseUrlEnv": "OLLAMA_HOST",
     "models": "models", "draftPath": "/api/chat"},
    {"id": "basalt", "baseUrl": "http://127.0.0.1:8080", "homeEnv": "DRDAD_BASALT_DIR",
     "exe": "bin\\basalt.exe", "python": ".venv\\Scripts\\python.exe",
     "minVersion": "0.7.3", "measuredVersion": "0.7.3", "health": "/health",
     "draftPath": "/v1/chat/completions", "configFile": "basalt_config.json",
     "startArgs": "serve --config {config} --fit-max-tokens",
     "measured": {"date": "2026-12-14", "record": "docs/measurements/basalt-20261214.md"},
     "defaultModel": "quality",
     "models": [{"alias": "quality", "serverName": "qwen4",
       "pack": "models\\Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt",
       "maxContext": 65536, "kv": "nvfp4", "gpu": 0, "fitMaxTokens": true}]}
  ]
  ```
  Ollama's default model stays the `models` entry marked `"default": true`; `measured` is an evidence
  pointer and nothing branches on it.
  `install.ps1 -LocalBasalt -BasaltDir D:\Basalt` (Basalt v0.7.3 with its `.venv` and pack A in place)
  writes `C:\Users\<you>\.claude\drdad\basalt_config.json`, exactly:
  `{"version":2,"models":[{"model":"D:\\Basalt\\models\\Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt","alias":"qwen4","gpu":0,"kv":"nvfp4","max-context":65536,"fit-max-tokens":true}],"server":{"port":8080}}`
  sets `ANTHROPIC_BASE_URL=http://127.0.0.1:8080`, the model and `ANTHROPIC_SMALL_FAST_MODEL` to `qwen4`,
  `DRDAD_LOCAL_SERVER=basalt`, `DRDAD_BASALT_DIR=D:\Basalt`, exits 0 and prints:
  `mode: Local (Basalt) - Basalt v0.7.3 at http://127.0.0.1:8080, model qwen4 [quality]. Start it: Set-Location "D:\Basalt"; .\bin\basalt.exe serve --config "C:\Users\<you>\.claude\drdad\basalt_config.json" --fit-max-tokens. Context 65536: Claude Code assumes 1M and will not compact before it.`
  Then `install.ps1 -Hybrid -Server Basalt` (the folder is kept; on a machine where Basalt was never
  named, `-BasaltDir` is required here too) writes the SAME config bytes and prints:
  `mode: Hybrid (Basalt) - local_generate answered by Basalt v0.7.3 at http://127.0.0.1:8080/v1/chat/completions, model qwen4. Start it: <the same command>`
  On a fresh machine, `install.ps1 -Local` prints `mode: Local (Ollama) - model devstral-cc [dev].` and
  writes no `DRDAD_*` value.
  Refused: `install.ps1 -LocalBasalt -BasaltDir D:\Basalt` without cuBLAS 13 on `PATH` prints
  `install refused: Basalt not ready - D:\Basalt\bin\basalt.exe --version failed (cuBLAS 13 DLLs on PATH?). Nothing was changed; -Server Ollama selects Ollama.`
  and exits non-zero; the settings and the generated config are as they were.
  Newer version: `INFO: Basalt v0.7.4 is newer than the measured v0.7.3 (docs/measurements/basalt-20261214.md).`
  Run time, `dad doctor` with Basalt recorded and not started: `mode: Local (Basalt)` then
  `WARNING: Basalt not answering at http://127.0.0.1:8080/health - start it: Set-Location "D:\Basalt"; .\bin\basalt.exe serve --config "C:\Users\<you>\.claude\drdad\basalt_config.json" --fit-max-tokens`.
- **UNMEASURED (stated as such wherever the documents mention them):** `local_generate` against Basalt;
  the config-file `fit-max-tokens` switch alone (the CLI flag is measured); a config outside the Basalt
  folder and an absolute pack path; a Claude Code setting that declares the model's context; the thinking
  level through Claude Code (pinned as "the server's default; the kit sets none"); quality between pack A
  and Ollama's q4_K_M; working vision on Basalt (`images=off`; measured 2026-12-16 only as the failure form
  without `--vision`: `API Error: 400 this server was started without image input (--vision), so it cannot read images`);
  pack B (the official NVFP4); `max-running` above 1; Basalt beside an Ollama draft model; any Basalt version but
  v0.7.3; any card but the RTX 5080 16 GB.
- **Out of scope:** the kit installs Basalt, CUDA, Python or a pack, or starts or stops a server; an
  automatic choice of Basalt; Basalt in Cloud mode; embeddings or vision on Basalt; OpenCode (R68, R69).

### C13: R61 web grounding - the search provider, the capture folder, the provenance header, committed, no cache
- Amended 2026-12-18 (human), change restamp-contract-status.
- **Status: DECIDED 2026-12-15 (human, `/design` session; this contract by change
  `web-search-rework-contract`); IMPLEMENTED in S81.**
- **Owner's decisions (2026-12-15):** (a) provider: NONE by default; Exa when the environment variable
  `EXA_API_KEY` is set. (b) ONE capture folder: `docs/sources`. (c) captures are COMMITTED, not ignored.
  (d) NO direct-link cache. Existing captures: pages already under `docs/web` in a project are LEFT IN
  PLACE, still indexed, read-only; only NEW captures go to `docs/sources`.
- **PROPOSED, not decided by the owner:** every string, name and format marked **[P]** below. They are the
  drafter's choice so two developers cannot diverge; the owner approves or edits each one when applying.
- **Evidence:** `docs/sources/S078-exa-api-reference-search-openapi.md` (endpoint, auth, request, response,
  error envelope), `S079-exa-api-reference-error-codes.md` (status handling), `S080-exa-docs-rate-limits-plans.md`
  (free tier, 10 QPS). Fetched 2026-12-15 from Exa's own pages; the pages are undated and "subject to change".
  Today's code: `local-tools\Rag.cs` `WebDir` (`<docs root>\web`), `IngestUrlAsync` (`# Source: <url>` header
  only, a PDF written raw), `WebSearchAsync` (scrapes `https://html.duckduckgo.com/html/`).

- **(a) The provider.**
  - **Selection.** The provider is `exa` when the environment variable `EXA_API_KEY` is set and non-empty, else
    `none`. No other selector exists **[P]** (no provider-name variable). The variable is read at call time and
    held by NAME only: its value is never written to a file, a log, an exception text or a tool answer.
  - **Provider `none` (the default, and always offline-safe).** `web_search` makes NO network call and answers
    exactly this one line **[P]**:
    `web_search: no search provider configured - give a link to ingest_url. (EXA_API_KEY is not set.)`
    The phrase `no search provider configured - give a link to ingest_url` is the pinned part a case matches.
  - **Provider `exa`.** One request per call, no paging:
    `POST <LOCALTOOLS_SEARCH_URL>` with headers `x-api-key: <the value of EXA_API_KEY>` and
    `Content-Type: application/json`, body (compact JSON, this key order)
    `{"query":"<query>","numResults":<k>,"contents":{"highlights":true}}` [S078]. `LOCALTOOLS_SEARCH_URL`
    defaults to `https://api.exa.ai/search`. **The variable is OUR test seam [P]: Exa documents no base-URL
    override** (S078 lists one server), so a case points it at a local `HttpListener` stub; production leaves it
    unset. `k` is the tool's existing `k` (default 5) clamped to 1..10 **[P]** (S078 allows 1..100).
  - **A 200 answer** [S078]: `results[]`, each with `title` and `url` (required) and optional `publishedDate`
    (ISO 8601, estimated) and `highlights` (string array). Every other field is ignored. The tool prints one
    block per result, in the provider's order **[P]**:
    ```
    1. <title> - <url>
       published: <YYYY-MM-DD>            (only when publishedDate is present; the date part only)
       <first highlight, cut at 200 characters, whitespace collapsed>   (only when a highlight is present)
    ```
    No other header or footer. Zero results: `No results for "<query>".` **[P]**.
  - **Errors** (the key's value never appears in any of these). One retry only, for the retryable statuses
    [S079]: 429 waits `Retry-After` seconds when the header is present, capped at 10 s, else 2 s; 500, 503
    and 504 wait 2 s. The retry's failure is final. 400, 401, 402 and 403 are never retried. Answers **[P]**:
    - 400: `web_search: the search provider rejected the request (HTTP 400).`
    - 401, 402, 403: `web_search: the search provider refused the key in EXA_API_KEY (HTTP <code>) - check the key and its credit; meanwhile give a link to ingest_url.`
    - 429: `web_search: the search provider's rate limit was hit (HTTP 429) - try again shortly, or give a link to ingest_url.`
    - 500, 503, 504: `web_search: the search provider failed (HTTP <code>) - try again, or give a link to ingest_url.`
    - not reachable (DNS, connect, timeout): `web_search: could not reach the search provider (are you online?) - give a link to ingest_url.`
    No error answer carries the response body or any request header.
  - **DuckDuckGo is gone.** No source file names `html.duckduckgo.com`. The `web_search` tool description
    **[P]**: `ONLINE ONLY. Search the web through the configured provider (Exa when EXA_API_KEY is set; otherwise it says none is configured). When you know the link, call ingest_url instead.`
  - **Worked example.** `EXA_API_KEY` unset: `web_search("claude code context")` -> the one `none` line above,
    no request sent. `EXA_API_KEY` set, stub answering `{"results":[{"title":"Model configuration","url":"https://code.claude.com/docs/en/model-config","publishedDate":"2026-11-02T10:00:00.000Z","highlights":["Set CLAUDE_CODE_MAX_CONTEXT_TOKENS to the window size"]}]}`
    -> `1. Model configuration - https://code.claude.com/docs/en/model-config` / `   published: 2026-11-02` /
    `   Set CLAUDE_CODE_MAX_CONTEXT_TOKENS to the window size`. Stub answering 429 with `Retry-After: 1`, then 200
    -> the results (one retry after 1 s). Stub answering 401 -> the 401 line with `HTTP 401`, no key text.

- **(b) The capture folder and the provenance header.**
  - **Folder.** Every capture `ingest_url` makes lands in `docs/sources` of the project (the first docs root's
    `sources` folder; today's `WebDir` becomes `<docs root>\sources`). For a corpus root,
    `local-tools.exe --ingest <url> <root>` writes `<root>\sources\<file>` **[P]** (today `<root>\web\`);
    `dad corpus ingest` follows (its own `web\` mention in `corpus.ps1` is updated by S81). `research-agent`
    already writes `docs/sources` and is unchanged.
  - **File name.** The same slug as today: the URL with every run of non-alphanumerics replaced by `-`, then
    `-` and the first 8 hex digits of the URL's hash, then `.md` (or `.pdf`). It starts with the scheme
    (`https---...`), so it can NEVER equal a ledger name `S<nnn>-<slug>`.
  - **A `.md` capture** (an HTML page or any text) begins with exactly these lines, a blank line, then the text:
    ```
    # Source: <the URL as given>
    Fetched: <YYYY-MM-DD>
    ```
    The first line is unchanged from today. `Fetched:` is the UTC date of the fetch, ISO `YYYY-MM-DD` **[P]**.
  - **A `.pdf` capture** is written byte for byte as fetched (a header would corrupt it). Its provenance is a
    SIDECAR file next to it, `<slug>.pdf.source.md`, holding exactly three lines **[P]**:
    ```
    # Source: <the URL as given>
    Fetched: <YYYY-MM-DD>
    File: <slug>.pdf
    ```
    The sidecar is a `.md`, so it is indexed and searchable. (A ledger row was rejected: the ledger is owned by
    `research-agent`; `ingest_url` never writes `docs/SOURCES.md`.)
  - **The answer line** names the new folder: `Ingested <url> -> sources/<file>. <index result>` (today
    `web/<file>`). A fetch failure keeps today's `Could not fetch <url> (are you online?): <reason>`.
  - **`source-stats` (a CONSEQUENCE of this folder - decide it).** Today `source-stats.ps1` WARNs once per file in
    `docs\sources` that is not named `S<nnn>-*`, and ONE aggregated WARN for unnamed pages in `docs\web`. With
    captures landing in `docs\sources`, a page named like the slug above counts into ONE aggregated WARN, never
    a per-file one **[P]**: `<n> capture(s) in docs\sources\ (written by ingest_url) are not named S<nnn>-<slug> so they are not in the ledger - rename the ones you keep and add a row`.
    A file not named `S<nnn>-*` and not starting `https---` keeps today's per-file WARN. The legacy
    `docs\web` rule is unchanged (those pages stay where they are).
  - **Worked example.** `ingest_url("https://code.claude.com/docs/en/model-config")` on 2026-12-15 in a project
    -> `docs/sources/https---code-claude-com-docs-en-model-config-1c56a930.md` starting `# Source: https://code.claude.com/docs/en/model-config`
    / `Fetched: 2026-12-15` / blank line / the text; answer
    `Ingested https://code.claude.com/docs/en/model-config -> sources/https---code-claude-com-docs-en-model-config-1c56a930.md. <index result>`.
    A PDF at `https://example.com/spec.pdf` -> `docs/sources/https---example-com-spec-pdf-<8hex>.pdf` and
    `docs/sources/https---example-com-spec-pdf-<8hex>.pdf.source.md`. Corpus:
    `local-tools.exe --ingest https://example.com/a C:\corp` -> `C:\corp\sources\https---example-com-a-<8hex>.md`.

- **(c) Committed.** Captures in `docs/sources` are COMMITTED (not ignored), as the research captures already
  are. NO `.gitignore` line is added: neither this kit's `.gitignore` nor the one `new-project.ps1` writes
  ignores `docs/sources` today, and that stays true (T81.5 pins it with a case). The secret rules still apply:
  a capture is a public page, never a credential; `scan-secrets.ps1` covers `docs\`.

- **(d) No cache.** There is no link -> answer cache and no cache file. The capture folder is the memory: a page
  already captured is found by `search_datasheets`. A second `ingest_url` of the SAME URL maps to the SAME slug,
  so it OVERWRITES that file (and its sidecar) and refreshes `Fetched:` - never a second file **[P]**.
  Worked example: `ingest_url` of the URL above on 2026-12-15 and again on 2026-12-20 leaves ONE file whose
  `Fetched:` reads `2026-12-20`.

- **Existing captures.** Pages already in a project's `docs/web` are left in place, read-only, still indexed;
  nothing moves or deletes them, and no tool writes there again. `search_datasheets` and `--reindex` keep
  reading every folder under the docs root.

- **Offline.** With no `EXA_API_KEY`, `web_search` makes no request. With the network unreachable, `web_search`
  and `ingest_url` say so (the lines above and today's `Could not fetch`) and the server keeps running; the
  kit works offline exactly as today. Nothing in this contract changes the rule that web tools are the
  `local-tools` ones and not the built-in WebSearch / WebFetch.

- **Cases S81 must hold (stub server, never the real network):** a `none` answer and zero requests; an Exa
  request's method, URL (from `LOCALTOOLS_SEARCH_URL`), headers and body bytes; the 200 rendering; each error
  line and the one retry; no answer or log carries the key's value; `ingest_url` writes ONE file with the two
  header lines, and a PDF its sidecar; a repeat overwrites; the answer line says `sources/`; no `web/` write;
  the advertised tool list names `web_search` and `ingest_url` and no built-in web tool.

### C14: spend journal - raw lines in `_tmp/spend/`, a committed summary in `grades/spend-summary.jsonl`, estimated cost from a price file; counts only, append-only
- Amended 2026-12-18 (human), change restamp-contract-status.
- **Status: IMPLEMENTED in S85 (proposed 2026-12-15, change `spend-log-journal`, amended by change `spend-log-tmp-summary`).**
- **Owner's request (2026-12-15):** record where each token came from and went, keep the raw detail in scratch
  and purge it like `_tmp`, and keep a SUMMARY at each close - tokens in and out by model and backend, plus an
  estimated dollar cost ("as close as we can get; trends matter more than exact values"). **Only the files, their
  line formats and their writers are pinned here; the report / query verb is a LATER story.**
- **PROPOSED, not decided by the owner:** every name, field and rule marked **[P]**.
- **Evidence:** C4a (the transcript's `message.usage` fields and the per-`message.id` MAX counting rule,
  MEASURED 2026-09-30); `local-tools\Rag.cs` `LocalGenerateAsync` (the one place a local call is made; the
  Basalt/OpenAI-compatible answer is expected to carry `usage.prompt_tokens` / `completion_tokens` - UNMEASURED
  here, the first task measures it); `close-unit.ps1`'s `_tmp` sweep (a story close deletes `_tmp` files
  untouched for an hour, never anything git tracks) and `.gitignore` (`_tmp/` is ignored). Nothing in this
  contract changes C4: `dad run-summary` stays read-only and keeps printing its one total.

- **(a) Three files, three jobs [P].**
  1. **Raw journal** - `_tmp/spend/spend-raw.jsonl`: one JSON line per measured cloud message or local call,
     APPENDED only. It is scratch: gitignored, swept with `_tmp`, and nothing may depend on it surviving. A
     missing file is an empty journal.
  2. **Summary** - `grades/spend-summary.jsonl`: one line per CLOSED UNIT and, at a story-level close, one
     line for the STORY. COMMITTED with the project, appended by `close-unit` BEFORE its commit so each unit's
     line lands in that unit's own commit (no dirty tree after a close). Append-only, never rewritten.
  3. **Prices** - `grades/spend-prices.json`: the owner's own price table (USD per million tokens), committed.
     The kit ships it with every price `null` and never invents one (see (e)).
  All three hold COUNTS and NAMES only: never a prompt, a reply, a file path from a prompt, a command line or
  any credential value (CLAUDE.md's secret rules apply; `scan-secrets.ps1` covers `grades\`). UTF-8 without
  BOM, LF, ASCII only.
- **(b) Raw line shapes [P]** (key order as shown; a reader ignores keys it does not know):
  ```
  {"v":1,"ts":"2026-12-15T10:42:07Z","kind":"cloud","session":"<id>","msg":"<message.id>","model":"claude-sonnet-5-5","agent":"main","in":1200,"out":340,"cache_read":98000,"cache_create":0}
  {"v":1,"ts":"2026-12-15T10:43:11Z","kind":"local","model":"qwen4","server":"basalt","ok":true,"in":210,"out":488,"ms":1730}
  ```
  - `ts` is UTC, `Z`, whole seconds. `cloud`: one line per DEDUPED message (C4a's per-`message.id` MAX rule),
    `agent` is the subagent's name when the transcript says which one made the message, `main` for the
    orchestrating session and `unknown` when it cannot be told - whether the transcript carries the subagent
    name is UNMEASURED, so until measured every line says `main` or `unknown`, never a guess.
  - `local`: one line per `local_generate` call, written by the server. `in`/`out` are the answer's token
    counts when it reports them and `null` when it does not (never an estimate from text length). `ok` is
    false when the call failed (then `out` is `null`). `server` is `basalt` or `ollama` from
    `DRDAD_LOCAL_SERVER` (`ollama` when unset).
  - There is NO `unit` in a raw line: attribution is done by the roll-up in (c), from the timestamps.
- **(c) The summary line, and who writes what [P].**
  1. `dad spend-log` (new, `spend-log.ps1`) reads the session transcript the way `dad run-summary` finds it
     (C4b/C4c) and appends one raw `cloud` line for every message whose `msg` id is not already in the raw
     journal. Idempotent by `msg`; never edits a line. A missing transcript or non-Claude-Code harness appends
     nothing and says why on one line (C4a's wording), exit 0. It creates `_tmp/spend/` when `_tmp` exists, and
     does nothing when the project has no `_tmp` folder (a corpus root, a non-kit project).
  2. The `local-tools` server appends the raw `local` line itself, to `<project>\_tmp\spend\spend-raw.jsonl`
     (`<project>` = the parent of the first docs root) ONLY when `<project>\_tmp` already exists; it never
     creates `_tmp`. A failed write is silent to the caller: the draft is still returned.
  3. `close-unit`, for every unit it closes, calls `dad spend-log`, then ROLLS UP: it totals every raw line
     with `ts` later than the previous summary line's `ts` (or all of them, for the first), and appends ONE
     summary line to `grades/spend-summary.jsonl` before its commit. At a story-level close it also appends
     one `"kind":"story"` line summing the story's unit lines. Any failure of this step is a WARN and NEVER
     fails or blocks the close (a journal gap is a warning, not a gate).
  4. The summary line [P]:
     ```
     {"v":1,"ts":"2026-12-15T11:00:00Z","kind":"unit","id":"T81.3","story":"S81","cloud":{"claude-sonnet-5-5":{"msgs":40,"in":48000,"out":13600,"cache_read":3920000,"cache_create":0}},"local":{"basalt/qwen4":{"calls":2,"ok":2,"in":420,"out":900,"ms":3400}},"usd":{"cloud_est":1.23,"local_would_have_cost_est":0.01,"prices_as_of":"2026-12-15"}}
     ```
     `cloud` is keyed by the transcript's model id; `local` by `<server>/<model>`. `in`/`out` of a local entry
     are sums of the non-null values, with `"unknown_calls":<n>` added when any call had `null`. `kind` is
     `unit` or `story`; a `story` line carries `"id":"S81"` and no `story` key.
  No other script or tool writes these files. No hook, gate or finding reads the raw journal to block
  anything; `dad-guard` never counts `_tmp\spend\` or `grades\spend-summary.jsonl` as unverified work.
- **(d) The purge.** The raw journal is scratch: `_tmp` sweeps (an hour, at a story close; `dad tidy`) may
  delete it at any time, and deleting it loses detail, not function. Because the roll-up reads the raw lines
  at EVERY unit close, the summary has already been written for every closed unit before any sweep can reach
  the lines. Only the not-yet-closed unit's raw lines can be lost to a sweep, and then that unit's summary
  line says `"partial":true`.
- **(e) The estimated cost [P].** `grades/spend-prices.json`:
  ```
  {"v":1,"as_of":null,"note":"ESTIMATES - trends matter more than exact values; fill from your own price list","reference_model":null,"models":{"claude-sonnet-5-5":{"in":null,"out":null,"cache_read":null,"cache_create":null}}}
  ```
  Each price is USD per million tokens, or `null` = unknown. The kit ships every price `null` and NEVER fills
  one from memory; the owner enters them. `usd.cloud_est` is the sum over cloud models of tokens x price / 1e6;
  when any needed price is `null` the field is `null` (never a partial sum presented as a total), and a
  `"missing_prices":["<model>", ...]` key names which. `usd.local_would_have_cost_est` prices the LOCAL
  tokens at `reference_model`'s prices - what the cloud would have charged - and is `null` when
  `reference_model` or its prices are `null`. Local compute is counted as $0 (no electricity estimate).
  `prices_as_of` copies `as_of`. A summary line's number is only as good as the owner's table; the file says so.
- **(f) The close documentation [P].** At a story-level close, `close-unit` adds one line to
  `grades/<story>_EVIDENCE.md`: `Spend (estimate, <prices_as_of or "no prices">): cloud in/out <n>/<n> tokens,
  ~$<x or n/a>; local in/out <n>/<n> tokens (<k> calls), would-have-cost ~$<y or n/a>.` taken from the
  story's `grades/spend-summary.jsonl` line.
- **(g) What the later report may rely on.** `kind`, `id`, `story`, the `cloud` and `local` maps and `usd`
  are enough to total by model, by backend (cloud vs Basalt vs Ollama), by task and by story, and to compare
  projects by their `grades/spend-summary.jsonl`. The report is a later story; it must not need a field not
  listed here without a `/change`.
- **(h) Worked example.** Closing T81.3 after 40 new cloud messages and two `local_generate` calls: the raw
  journal holds 42 lines (written as they happened), `close-unit` appends the one unit line above to
  `grades/spend-summary.jsonl` before its commit, so `git status` is clean afterwards. With every price `null`
  the `usd` entry reads `{"cloud_est":null,"local_would_have_cost_est":null,"prices_as_of":null,"missing_prices":["claude-sonnet-5-5"]}`.
  After the owner fills the table the next close shows numbers; earlier lines are not rewritten. With no
  `_tmp` folder, nothing is written raw and the unit line carries empty maps. A raw journal swept to nothing
  between two closes gives a unit line with `"partial":true` and empty maps.
- **(i) Cases the story must hold:** idempotence of `dad spend-log` by `msg`; the MAX-per-`message.id` rule
  gives the same totals `dad run-summary` prints for the same window; the roll-up writes ONE unit line per
  close and none twice; the summary lands in the unit's own commit and the tree is clean after a close; a stub
  server answering with and without `usage`; no `_tmp` means no raw write and no new folder; a failed append
  or roll-up changes neither `local_generate`'s answer nor a close's exit code; no line contains prompt or
  reply text (seed: a prompt string, then search all three files for it); all `null` prices give `null` costs
  and name the missing models; a filled table gives the pinned arithmetic on a fixture; the story-level close
  writes the story line and the EVIDENCE line; files are ASCII, LF, no BOM.
### C15: R68 OpenCode harness admission - the marker test's measured facts, the one limit, the unmeasured boundary
- Amended 2026-12-23 (human), change opencode-mcp-command-form.
- **Status: MEASURED 2026-12-23 against OpenCode v2.6.7 on Windows 11 (change `opencode-harness-contract`; the Basalt route in (h) by change `opencode-basalt-route`;
  the second round - (k) to (n), and what it changed in (b), (e), (f), (g) and (i) - by change `opencode-probe-facts`;
  the forms of the MCP command in (c) - the third round - by change `opencode-mcp-command-form`).**
  The record's verdict is `ADMITTED-WITH-LIMITS no working directory in the payload`. Per R37 (c) every fact
  below is a measurement against that binary, not vendor documentation. **Version stamp: these facts are
  true OF OpenCode v2.6.7.** A reader on any later version runs the procedure again before trusting them.
  **This contract wires nothing:** R68 (d), R68 (e) and R69 are built by later stories, on these facts only.
- **Evidence:** `docs/measurements/opencode-20261223.md` (the owner's run: marker `MK-20261223-C3`, model
  `ollama/qwen3.8-27b-cc:latest`, plugin runtime `Bun 1.4.4`); `docs/measurements/opencode-basalt-20261223.md`
  (the owner's run with Basalt v0.7.3 as the model server: marker `MK-20261223-D1`, model `basalt/qwen4`);
  `docs/measurements/opencode-probe-20261223.md` (the owner's second round, the probe: marker `MK-20261223-P1`,
  model `basalt/qwen4`, one sub-agent pinned to `ollama/qwen3-14b-cc:latest`; its capture is pinned, sanitized,
  under `harness-tests\opencode-probe\fixtures\`); `docs/measurements/opencode-mcp-forms-20261223.md` (the
  owner's third round, the forms of the MCP command: marker `MK-20261223-M1`, model `basalt/qwen4`; its
  capture is pinned, sanitized, under `harness-tests\opencode-probe\fixtures\mcp-forms\`); the procedure
  `docs/measurements/opencode-marker.md`; the capture of 2026-12-22 pinned under
  `harness-tests\opencode-marker\fixtures\` (marker `MK-20261222-B1`, the same version and model, the same
  shape and the same verdict). The machine is R65 (h)'s.
- **Enforced by `test-kit.ps1`** over the pinned capture - no case starts OpenCode or a model: the `T80.3`
  cases (the marker in the child session's refusing hook; lifecycle only; absent), the `T80.4` cases (the
  verdict, each limit, `NOT-RUN`), the `T80.5` cases (the record), `T80.7 S80 AC4 (same run)`, and - over the
  pinned capture of the second round - the five `T82.1 S82 (probe: ...)` cases, and - over the pinned capture
  of the third round - the case `T82.4 S82 (probe: MCP command forms)`.

- **(a) Admission - the marker test passed (R37 (d), R68 (b)).** A NAMED custom sub-agent (`marker-agent`)
  issued the run marker in a tool call, and the marker was seen ARRIVING in the `execute.before` payload
  and in the `evaluate` payload of that call, in the CHILD session, before the call ran. Lifecycle events
  were not counted as proof.
- **(b) Where OpenCode read things from.** MEASURED, all from the folder OpenCode was STARTED in:
  `opencode.json` (the project configuration), `.opencode\agents\<name>.md` (a sub-agent; frontmatter
  `description` and `mode: subagent`, the body is its prompt), `.opencode\plugins\<file>.js` (a plugin),
  and the rules file `CLAUDE.md` (the primary quoted its sentinel line). A run started in another folder
  loaded none of them: its output said `Unknown agent: marker-agent` and no plugin ran (2026-12-23).
  With the environment variable `XDG_CONFIG_HOME` set, the user-level folder was
  `<XDG_CONFIG_HOME>\opencode`: the model named `<XDG_CONFIG_HOME>\opencode\AGENTS.md` and the project's
  `CLAUDE.md` as its instruction files. That is INDIRECT evidence (the model's own reasoning text in the
  log), not a payload field.
  **Second round (measured 2026-12-23).** The user-level folder was measured directly. With `XDG_CONFIG_HOME`
  set, `<XDG_CONFIG_HOME>\opencode\agents\<name>.md`, `...\commands\<name>.md` and `...\plugins\<file>.js` were
  all loaded: the agent was launched by name, the plugin's hooks fired, the command was listed and expanded
  ((l)). With `XDG_CONFIG_HOME` unset, the same three folders under `%USERPROFILE%\.config\opencode` were
  loaded: the agent was launched, the plugin's hooks fired, the command was listed (its expansion was not
  run). A project command is `.opencode\commands\<name>.md` (listed; (l)).
- **(c) The MCP declaration and the tool names.** `local-tools` was declared in `opencode.json` as below
  and was reachable; its tools appear as `<server>_<tool>`, e.g. `local-tools_search_datasheets`.
  ```
  { "mcp": { "servers": { "local-tools": { "type": "local",
      "command": ["<kit>\\local-tools\\bin\\Release\\net8.0\\local-tools.exe"],
      "environment": { "LOCALTOOLS_DOCS_DIR": "docs" },
      "codemode": false } } } }
  ```
  Only this shape was measured (`codemode: false`, one server, a one-element `command`).
  **The form of the command (third round, measured 2026-12-23).** Four runs in one scratch project, each
  with exactly the entry above and a different `command` string; each asked the primary to call
  `local-tools_list_datasheets` once:
  - the absolute path of `local-tools.exe`: STARTED - the primary was offered the `local-tools_<tool>` tools
    and the call succeeded;
  - `{env:DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe`: STARTED, the same way - OpenCode put the
    value of the environment variable `DAD_HOME` of its own process in place of `{env:DAD_HOME}`;
  - `${DAD_HOME}\local-tools\...` (the form a project's `.mcp.json` holds) and `%DAD_HOME%\local-tools\...`:
    NOT started - no `local-tools_` tool was offered, and the model answered that it has no such tool.
  A command OpenCode cannot start gives NO error: all four runs ended with exit code 0 and an empty stderr,
  `ctx.mcp.list()` at `setup` read empty in all four, and the event `mcp.status.changed` carried only the
  server's name. The signs are that the tools are absent, that the event `mcp.resources.changed` appeared only
  in the two runs that started, and that `ctx.mcp.list()` after the first tool call read `connected` there.
  So an `opencode.json` that is tracked in a project holds the `{env:DAD_HOME}` form, never the form of
  `.mcp.json`, and `DAD_HOME` must be set where OpenCode is started. (The absolute run was offered 8
  `local-tools_` tools, the `{env:DAD_HOME}` run 9: `local-tools_local_generate` came and went again, (i) 10.)
- **(d) Launching a named sub-agent.** The primary calls the tool `subagent` with the input fields `agent`
  (the name), `description` and `prompt`. The sub-agent runs in a session of its own: the event
  `session.created` carries `data.parentID` (the primary's session id) and `data.agent` (the name), and the
  child's hook payloads carry the child's `sessionID` and `agent`. One level was measured.
- **(e) The plugin and its hooks.** A plugin is an ES module whose default export is `{ id, setup(ctx) }`.
  Measured in `setup`: `ctx.tool.hook("execute.before", fn)`, `ctx.tool.hook("execute.after", fn)`,
  `ctx.permission.hook("evaluate", fn)` and `ctx.event.subscribe(...)`. The plugin ran under `Bun 1.4.4`
  and started `powershell.exe` from `setup` (`spawnSync`, exit status 0), so a guard can stay PowerShell
  (R37 (a)). Payload fields, as logged verbatim:
  - `execute.before`, `execute.after`: `sessionID`, `agent`, `tool` (the tool name), `input` (the
    arguments), `id` (the call id), `messageID`, `info`, `codemode`; `execute.after` adds `status` and
    `result`.
  - `evaluate`: `sessionID`, `agent`, `action` (the tool name), `resources`, `metadata.input` (the
    arguments; absent for the `subagent` call), `source` (`type`, `messageID`, `id`), `effect`.
  - events: a top-level `type`; `session.tool.called`, `session.tool.success` and `session.tool.failed`
    carry `data.id` (the call id) and `data.sessionID`.
  - **Second round (measured 2026-12-23).** In `setup`, `ctx.location.directory` is the project folder - in
    the project plugin, the user-level plugin and the real-folder plugin alike - and
    `ctx.session.get({ sessionID })` returns the session with `location.directory`. Also measured:
    `ctx.session.hook("prompt", fn)` (payload `sessionID`, `messageID`, `prompt` with `text`, `files`, `agents`
    and `skills`, `metadata`, `delivery`), `ctx.session.hook("context", fn)` (payload `sessionID`, `model`,
    `system`, `messages`, `options`, `agent`, `tools`), `ctx.session.prompt` and `ctx.session.command` ((k),
    (l)), and `list()` on `ctx.agent`, `ctx.command`, `ctx.plugin`, `ctx.skill` and `ctx.mcp`. Events: the
    event `session.tool.input.started` carries `data.name` (the tool name) with the call id, and
    `session.inbox.enqueued` carries the admitted text (`data.item.payload.text`).
  - **Plugin order.** The user-level plugin's `execute.before` ran before the project plugin's. When the
    user-level one threw, none of the project plugin's hooks ran for that call (no `execute.before`, no
    `evaluate`, no `execute.after`); it saw the call only as events, the last of them `session.tool.failed`.
- **(f) Refusing a call.** A `throw` inside the `execute.before` hook stopped the designated call before it
  ran: the event `session.tool.failed` has `executed: false` and the thrown message, the sub-agent received
  that message as the tool's error and did not retry, and there is no `evaluate` and no `execute.after`
  line for that call. The first call of the same sub-agent, not refused, ran.
  **Second round.** A throw from a USER-LEVEL plugin (the scratch folder and the real one) refused its
  designated call the same way. `executed: false` is NOT the mark of a refusal: the same field reads `false`
  on the `session.tool.success` event of calls that ran. What shows the refusal is `session.tool.failed` with
  the thrown message, and no `evaluate` and no `execute.after` line for the call.
- **(g) The limit: no working directory in a hook payload.** Every hook payload carries the session id
  (`sessionID`); NONE carries a working directory. The directory appears only in events, as
  `location.directory` (and `data.location.directory` on `session.created`). The gate log of R38 (b) needs
  both, so an adapter must take the directory from somewhere other than the hook payload. MEASURED in the
  second round (2026-12-23): `ctx.session.get({ sessionID })` returns it as `location.directory`, and
  `ctx.location.directory` holds it for the plugin instance ((e)); both read the project folder in every
  phase, and the directory was also known from events before each hook call. The limit itself stands: no
  hook payload carries it.
- **(h) No person at the keyboard, the Ollama route and the Basalt route (R68 (a), (c)).**
  `opencode run --standalone --format json --auto -m ollama/<tag> "<prompt>"` ran to the end unattended
  and printed JSON LINES (`step_start`, `tool_use`, `text`, `step_finish`, `background_wait`). OpenCode
  listed Ollama's models on its own (`opencode models` shows `ollama/<tag>`), and the hooks fired with the
  Ollama-served model. Without `-m` a run used a cloud default model (2026-12-22). `test-kit.ps1` never
  starts OpenCode; its cases read the pinned capture.
  **Basalt (R68 (c), second half; measured 2026-12-23).** Basalt was declared by hand: with Basalt
  running and the entry below in `opencode.json`, `opencode models` listed `basalt/qwen4` and no other
  Basalt model (whether OpenCode would list one with no entry is (i) 8). The same run with
  `-m basalt/qwen4` gave the same result on every point: the named sub-agent's marker arrived in
  `execute.before` and `evaluate`, the throw refused the designated call, `powershell.exe` started, the
  payloads carry the session id and no working directory. The extra limit `no Ollama route` in that
  record's verdict is the checker's name for a provider other than Ollama, not a finding against Basalt.
  Basalt needed no key (`/health` reads `api_key: false`) and was started by the owner as C12 says.
  ```
  { "providers": { "basalt": { "name": "Basalt (local)",
      "package": "@opencode/ai/providers/openai-compatible",
      "settings": { "baseURL": "http://127.0.0.1:8080/v1" },
      "models": { "qwen4": { "modelID": "qwen4",
          "capabilities": { "tools": true, "input": ["text"], "output": ["text"] },
          "limit": { "context": 65536, "output": 8192 } } } } } }
  ```
- **(i) The UNMEASURED boundary - no story may rely on any of these (R37 (c), R65 (f)).** Each is measured
  with the procedure, and pinned by a change to this contract, before a story builds on it:
  1. A REFUSAL when a turn ends. No `session.idle` event and no turn-end hook appeared in any run; the first
     record reads `turn-end block: NOT-RUN`. What a turn-end gate (`dad-guard.ps1`) can do is in (k): it
     cannot refuse, it can make the session go on. More than one prompt at the end of a turn, and how a gate
     keeps from looping there, are not measured.
  2. A refusal by `effect = "deny"` in `evaluate` alone (the throw came first; `deny-only refusal: NOT-RUN`).
  3. The directory of a session that differs from the plugin instance's location: one project per run was
     measured, and `ctx.location` and `session.get` agreed ((g)).
  4. The precedence between the user-level and the project-level configuration, and between `AGENTS.md`
     and `CLAUDE.md` in one project.
  5. A command typed in the interactive interface; the command frontmatter fields `agent`, `model` and
     `subagent`; the EXPANSION of a project command and of a real-folder command (both were listed; the one
     command expanded was the user-level one of the scratch folder) ((l)).
  6. Sub-agents that launch sub-agents (nesting).
  7. A system configuration in `%ProgramData%\opencode` or under `HKLM\SOFTWARE\Policies\opencode` (both
     absent on the machine). The real user-level folder is measured ((b)); it existed already, and what else
     it held, and how an `opencode.json` there combines with a project's, was not looked at.
  8. On Basalt under OpenCode: any way to reach it without the hand-written entry of (h), the model
     `qwen4-rebel`, a session near the 65536-token window, and the `limit.output` value (8192 was given,
     not tuned). The one Basalt run lasted about 9 seconds; no speed or quality comparison was made.
  9. Any OpenCode version other than v2.6.7, and any operating system other than Windows 11.
  10. What the built-in tools `execute`, `question` and `skill` do; a `#variant` in a model pin and a pin to
      a model the provider does not list; and why one model request listed `local-tools_local_generate` and a
      later one of the same session did not ((n)).
  11. Any other form of the MCP command: a relative path, a bare name found on `PATH`, a wrapper script, a
      `command` of more than one element; `{env:...}` anywhere but in `command`; and what OpenCode does when
      the variable named in `{env:...}` is not set ((c)).
- **(j) Not in this contract.** The `harnesses.json` manifest of R68 (e), the `install.ps1` switch, the
  plugin adapter, teardown in `uninstall.ps1` (R37 (e)) and R69's generated files are not created or shaped
  here.
- **(k) The end of a turn, and going on from there (R68 (d); measured 2026-12-23, second round).** The event
  `session.execution.succeeded` (`data.sessionID`) marks the end of a session's execution. For a primary that
  launched a sub-agent it arrived twice: once while the child session was still open, and again after the
  child's result had come back. A sub-agent's session emits it too; `session.created` with `data.parentID`
  tells the two apart. Nothing measured refuses the end of a turn. A plugin that called
  `ctx.session.prompt({ sessionID, text })` on the final one got the message back (`type: user`,
  `delivery: steer`), a new execution started, and the model's reply to that text is in the output of the
  headless run, which stayed alive for it. That is the route a turn-end gate has under OpenCode: it cannot
  refuse the end, it can make the session go on with its reason. ONE prompt was sent, once.
- **(l) Commands (R69 (a); second round).** A command is a Markdown file `<name>.md` in `.opencode\commands\`
  (project) or in `commands\` of the user-level folder ((b)): frontmatter `description`, and the body is the
  prompt template. `ctx.command.list()` listed the project command, the user-level one and (with
  `XDG_CONFIG_HOME` unset) the real-folder one, each with `name` and `description`. Run through
  `ctx.session.command({ sessionID, name, text })`, the user-level command was admitted with `$ARGUMENTS`,
  `$1` and `$2` filled - the template `args=[$ARGUMENTS] one=[$1] two=[$2]` with the text `gamma delta` was
  admitted as `args=[gamma delta] one=[gamma] two=[delta]` - and the model answered it. The text
  `/<name> <args>` given as the message of `opencode run` was NOT expanded: it was admitted exactly as typed
  (three runs), and `opencode run --help` lists no flag that names a command.
- **(m) Agent frontmatter: the model pin, and a tool list as permission rules (R69 (a); second round).**
  `model: <provider>/<model>` in a sub-agent's frontmatter was honoured: the child session's `data.model`
  read `ollama` / `qwen3-14b-cc:latest` while the primary ran on `basalt/qwen4`. In another sub-agent, a
  `permissions:` list (each rule `action`, `resource`, `effect`) of a deny for everything followed by an
  allow for one tool worked as an allow-list: that sub-agent's model request offered exactly one tool,
  `local-tools_search_datasheets`. No call of another tool could be made, so none was refused; the allowed
  tool ran. The two fields were measured in two agents, shown here together:
  ```
  ---
  description: <one line>
  mode: subagent
  model: ollama/qwen3-14b-cc:latest
  permissions:
    - action: "*"
      resource: "*"
      effect: deny
    - action: local-tools_search_datasheets
      resource: "*"
      effect: allow
  ---
  ```
- **(n) Tool names (R69 (a), (b); second round).** The model request of the primary agent `build`, and of a
  sub-agent with no rules of its own, offered: `edit`, `execute`, `glob`, `grep`, `question`, `read`, `shell`,
  `skill`, `subagent`, `webfetch`, `websearch`, `write`, and the MCP tools as `local-tools_<tool>`
  (`describe_image`, `detect_objects`, `index_datasheets`, `ingest_url`, `list_datasheets`,
  `search_datasheets`, `transcribe_audio`, `web_search`). One request of the primary also listed
  `local-tools_local_generate`. Called in the runs: `subagent`, `read`, `glob`, `shell` and
  `local-tools_search_datasheets`.

## Components

## Components
### local-tools (C# MCP server)
- Behavior: R2. `net8.0`, `RollForward=LatestMajor`. Config via env: `LOCALTOOLS_DOCS_DIR`, `OLLAMA_HOST`,
  `RAG_EMBED_MODEL`, `LOCALTOOLS_AUTO_REINDEX`.
- Acceptance: builds 0 errors; stdio `initialize` + `tools/list` returns the 8 tools; `--reindex` exits 0.

### Installer (install.ps1 / install.cmd)
- Behavior: R8. Sets paths deterministically; safe to re-run; works wherever the folder lives.
- Acceptance: after a run, `%USERPROFILE%\.claude` has `commands\`, `agents\`, and `settings.json` whose
  the `.mcp.json` `command` points at the real install location.

### Modes + agents (global\commands, global\agents)
- Behavior: R5/R6. The design doc's `Status:` header gates which modes may edit (DRAFT) vs implement (LOCKED).

### Templates / stack profiles (templates\)
- Behavior: R7. `new-project.ps1` scaffolds the generic, stack-agnostic base; `/design` applies a stack
  **profile** late. `_common\` holds the shared `.mcp.json` + the `DESIGN.md`/`TEDD.md` design-doc templates.

## Acceptance / validation gate (how we know it works)
- [x] T1: `dotnet build local-tools\local-tools.csproj -c Release` -> 0 errors.
- [x] T2: `settings.json` + all `.mcp.json` parse as JSON.
- [x] T3: all `*.ps1` parse (PS AST); all `*.ps1`/`*.cmd` are ASCII-only.
- [x] T4: `local-tools.exe` handshake returns the 8 tools; `--reindex <empty>` exits 0.
- [x] T5: `install.ps1` rewrites config paths to the install location (idempotent, move-safe).

## Conventions
See `CLAUDE.md` -> "Conventions": ASCII scripts; preserve the dev-path placeholder; no-BOM JSON; a `-cc`
models declared in `models.json` (never hand-written Modelfiles); re-run `install.cmd` after changing
commands/agents/server; one C# MCP server only.

## Stories
See `docs/STORIES.md` for the story backlog (managed by `/stories`). Deliberately NO count or status
summary here: this line used to read "S1-S3, all DONE as of this migration" and was still saying it at
twelve stories, because a hand-written count is only true on the day it is typed. A count is a fact a
script can settle, so `dad doc-stats` settles it (R24) and this line points instead of counting.
This design doc previously embedded the story backlog inline; it now lives in the split-out doc per R7.

## Out of scope
- WSL2 / Linux / macOS ports (Windows-native by design).
- Local-only as the goal. It was the naive starting point; Cloud is the default and Local is a resilience mode
  for a disconnected afternoon (R34, C6). (This bullet used to say "Cloud models as the DEFAULT" was out of
  scope - reversed 2026-10-06, Story S28.)
- Additional Node/Python MCP servers (the single C# server is the design).
- **Handling security - FOUNDATIONAL, permanently out of scope (confirmed by the human 2026-10-01).** The kit
  never authenticates, authorizes, stores, reads, brokers or rotates a credential or a user identity. Auth
  that exists in the loop belongs to something else - a harness's own login (Claude Code, Copilot CLI), a
  cloud provider's key held in the harness's settings (R34), the dummy local-Ollama token - and the kit at
  most passes it through untouched. What the kit DOES ship is hygiene, not handling: the secret scanner
  (`scan-secrets.ps1`) and the by-NAME-only rule keep credentials OUT of the repo and the index. This is why
  `Security review:` is NOT-REQUIRED as a standing fact rather than a waiver to re-argue each release: the
  auth/token/session words doc-stats finds here are LLM token counts (R38c/C4a), harness session ids
  (C3b/C4b, C5), harness logins and the scanner's own detection patterns. A future requirement that would
  make the kit itself handle a credential is not a REQUIRED review - it contradicts this design and needs a
  human decision to change the kit's foundation first.
- Other Copilot surfaces as harness targets - VS Code Copilot Chat, the Agents View, the cloud coding agent.
  R37 covers Copilot CLI only. VS Code Copilot Chat is deliberately deferred and NOT measured: it is the
  surface carrying the live upstream casing defect (microsoft/vscode#335244, camelCase `subagentStart`
  silently ignored), and R37(c) forbids supporting a harness on unmeasured assumptions.
