---
description: DESIGN mode - design-first. Shape the design doc: the STACK (decided FIRST), then requirements and epics. No stories, no code.
argument-hint: [the idea / area to flesh out]
---
We are in **DESIGN mode** - we shape the DESIGN doc (the contract): requirements, epics, and eventually the
stack. We do NOT write stories here (that is `/stories` -> STORIES.md) and we do NOT write code.

**Be decisive - act, don't narrate.** Create/edit files directly; do not ask permission for read-only steps
(Read/Grep/search). Use the `doc-researcher` subagent (Task tool, subagent_type: "doc-researcher" - not a
skill) / `search_datasheets` to ground in existing docs.

Topic: **$ARGUMENTS**

(If I point you at a whiteboard photo / screenshot, run the `describe_image` tool on it first - a local
vision model transcribes it to text - and use that as design input.)

0. **If the topic needs evidence you do not have, STOP and tell me to run `/research` first.** It is the
   mode built for online research (this command goes online only for the step 2b security review); it builds `docs/sources/` with provenance and leaves `[Snnn]`-citable findings for you
   to design from. Cite them here rather than restating them. If `docs/SOURCES.md` has anything under
   `## Open questions` that this design depends on, say so before proceeding.
1. **Open the design doc** - `/scaffold` created it as `Status: DRAFT` (path in CLAUDE.md; `DESIGN.md` for a
   general project, `TEDD.md` for an experience). Use it.
   - If it is `LOCKED`, a change to a requirement or a contract goes through `/change <summary>` (a proposal under `docs/changes/<name>/`; the design stays LOCKED) - say so first. Only for what a proposal cannot reach (the Goal, the security decisions, the epics, the solution architecture), OFFER to unlock to `DRAFT` and, on my OK, flip the header + reindex before editing.
   - If it is missing (older project), ASK general vs experience, create it `Status: DRAFT` from
     `templates/_common/docs/`, then reindex.
2. **Solution architecture - decide the STACK NOW, before anything downstream depends on it:**
   The stack used to be chosen last, on the theory that late commitment keeps options open. In practice it
   blocked everything: CLAUDE.md has no Build/test command until a stack exists, so `/build` Gate 1 refuses
   to start and `close-unit` can verify nothing; the contracts below are stack-flavoured anyway (they name
   real library types); and the library docs cannot be ingested until you know the libraries - which is how
   a project shipped 16 compile errors from guessed API calls. Decide it here.
   - Propose 2-3 architectures/stacks that FIT (let requirements lead - do NOT default to a favorite). Give
     tradeoffs, recommend one, WAIT for my choice.
   - Record the chosen stack + rationale in the doc's "Solution architecture" section.
   - Fill CLAUDE.md's Stack + Build/test/run + Placeholder + Human-in-loop + any hygiene section by copying
     them from the matching **stack profile fragment** `templates/<stack>/PROFILE.md`
     (dotnet | web | avalonia | python | embedded | unity). Copy ONLY those sections - the profile is a fragment
     and deliberately contains nothing else; every other section is kit-owned and already in CLAUDE.md.
   - **The Placeholder convention comes from THIS design, not from the profile's example.** The profile's
     interface names (e.g. `IClock`, `IRepository`) are illustrations only - never copy them verbatim. Write
     the section from the design's own seams (the external/unfinished pieces its contracts and Domain model
     actually name); name a type in backticks only once it exists (before that, describe the seam in plain words).
     `doc-stats` flags a backticked type in that section that is absent from the API surface.
   - **Do not copy version numbers out of a profile.** The profiles tell you to detect the installed
     toolchain (e.g. `dotnet --list-sdks`) and record the chosen version here. Follow that. Also pin the
     toolchain for a clean machine where the ecosystem supports it (e.g. a `global.json` for .NET).
   - **INGEST THE LIBRARY DOCS NOW - do not defer this.** For every third-party library the architecture
     commits to, `web_search` its official API reference and `ingest_url` the pages you will actually need
     (the types/methods the stories touch), then reindex. List what you ingested under "Solution
     architecture". Rationale: a dev-agent that cannot find a signature INVENTS one - a single project shipped
     16 compile errors from guessed Magick.NET calls. Putting the real docs in the corpus at design time is
     the only reliable fix; "remember to look it up later" is not.
   - **GATE - verify CLAUDE.md actually got filled.** Grep it for `<decided in`, `<set in`, `<how to stub`,
     `# Project: <name>`. If ANY remain, the step is NOT done - fill them now. A CLAUDE.md still holding
     placeholders means dev-agent and qa-agent have **no build or test command**, so they improvise their
     own test reporting (that is where stray TEST_RESULTS.md / TEST_SUMMARY.md files come from) and `/build`
     cannot verify anything. Replace the project name too.
2b. **SECURITY REVIEW - ask me, once the stack is known.** The design doc carries a
   `Security review: REQUIRED | NOT-REQUIRED (<why>) | DONE <YYYY-MM-DD>` header. Tell me which you think
   it should be and WAIT:
   - **REQUIRED** (the default) for anything that handles auth, user data, uploads, payments, or is
     internet-facing. A CMS, an API, a web app.
   - **NOT-REQUIRED (<reason>)** for a throwaway POC, a local-only tool, a library with no I/O boundary.
     The reason goes in the header - "poc, no auth, never deployed" - so a later reader knows it was a
     decision and not an omission.
   If REQUIRED, spawn **security-agent** via the **Task tool** (subagent_type: "security-agent" - ONLINE).
   It pins CURRENT (under ~6 months old) framework and security guidance for THIS stack into
   `## Security decisions`, each line citing a dated source in `SOURCES.md`. Relay its findings; I approve;
   then set the header to `DONE <today>`. **You do not flip that header on your own.**
   **If the agent reports it could not search** (every tool it has is an MCP tool - `web_search`,
   `ingest_url`, `search_datasheets` - so an unconnected `local-tools` server leaves it with nothing), say
   so plainly and STOP. Do not relay a security review it produced from memory, and do not quietly leave
   the header REQUIRED with no route forward - `/build` refuses to start on REQUIRED, so that combination
   is a dead end. Give me the three real options: fix the server (`/mcp` to check, `dad-doctor.cmd` to
   diagnose), decide `NOT-REQUIRED (<reason>)` deliberately, or proceed with the framework's own docs if
   they are already in the corpus (`docs-find.ps1 "<question>"`) - and label those decisions as
   corpus-only, not current-as-of-today.
   Do this BEFORE contracts and stories: retrofitting auth and input handling after a dozen stories is how
   the insecure version ships. `/build` refuses to start while the header says REQUIRED.
   Then gate the citations:
   ```
   dad source-stats -StaleDays 180
   ```
   180 days, not the default year: security guidance ages faster than anything else here.

2c. **VISUAL CONTRACT - fill `docs/STYLE.md` for a project with a UI** (skip for a headless service/library;
   note "no UI" in the file and move on). This is where the LOOK is decided, so it stops being reinvented -
   or skipped - every build. Propose defaults FROM THE DOMAIN: a small palette (name each color with a hex),
   a type scale, spacing/density, tone, and any branding. But the aesthetic is MINE - give me 2-3 directions
   with a one-line rationale ("earth-toned + naturalistic" vs "high-contrast + minimal"), recommend one, and
   WAIT for my pick. Write the chosen palette + tone + component conventions into `docs/STYLE.md`. This is
   what makes "complete UI" checkable: `ux-agent` reviews every surface against it, and `doc-stats` WARNs
   `[style]` when the CSS drifts off the palette. Do not LOCK on it - STYLE.md stays editable so I can retune
   the vibe (colors, branding) any time without unlocking DESIGN.
   MOTION is mine to choose too, not the build's: alongside the palette, propose two or three motion
   directions for how the UI moves - a one-line rationale each ("parallax conveyor": things drift across
   the screen at speeds tied to depth; "slow sway with fade swaps": a gentle sway, items fade in and out;
   "static": nothing moves) - recommend one, and WAIT for my pick, exactly as for the visual direction.
   With the chosen direction, write the `## Motion` section of `docs/STYLE.md` - the `- Kind:` line first,
   then depth (how speed, blur, size, opacity and haze vary), cycling, how an item enters and leaves,
   reduced motion, and a worked example in plain words - and propose the `Motion check minimum` line that
   `dad motion-check` reads (for example `- Motion check minimum: 2%` where travel across the screen was
   chosen). A static UI gets the line `- Kind: no motion`. The DESIGN does not pin the motion: no formula,
   easing, timing or coordinate goes into a requirement or a contract. STYLE.md stays editable while the
   design is LOCKED, so I can retune the motion any time without an unlock.

2d. **RELEASE REVIEW - ask me, after the security review and the visual contract, before requirements.** The
   design doc carries a `Release review: REQUIRED | NOT-REQUIRED (<why>) | DONE <YYYY-MM-DD>` header. Suggest
   which it should be FROM THE PROJECT KIND, then WAIT for my answer (a suggestion is never applied without it):
   - **NOT-REQUIRED (<reason>)** for a local-only script or tool, a library published nowhere, a throwaway
     proof of concept. The reason goes in the header so a later reader knows it was a decision.
   - **REQUIRED** for a web app or service, a published package, anything with an artifact someone else
     installs.
   If I answer NOT-REQUIRED, set the header to `NOT-REQUIRED (<reason>)` and spawn nothing.
   If REQUIRED, ASK ME for the deployment target (a platform, a host, a registry) - the agent never chooses it
   - then spawn **deploy-agent** via the **Task tool** (subagent_type: "deploy-agent" - ONLINE). It pins
   CURRENT (under ~6 months old) CI/CD, release, versioning and artifact guidance for THIS stack and target
   into `## Release decisions`, each line citing a dated source in `SOURCES.md`, and returns three things:
   the decisions, a BOILERPLATE LIST (the files the target needs, each with a one-line purpose) and a
   RESEARCH LIST (questions and documents the corpus lacks). Relay all three to me. Nothing on the research
   list is fetched until I approve it. Keep the boilerplate list: step 4 spawns the **architect-agent** for
   the E0 Foundation proposal, and you pass the list to it then. I approve; then set the header to
   `DONE <today>`. **You do not flip that header on your own.**
   **If the agent reports it could not search** (every tool it has is an MCP tool, so an unconnected
   `local-tools` server leaves it with nothing), say so plainly and STOP. Do not relay a release review it
   produced from memory. Give me the three real options, as in step 2b: fix the server (`/mcp` to check,
   `dad-doctor.cmd` to diagnose), decide `NOT-REQUIRED (<reason>)` deliberately, or proceed with the
   platform's own docs if they are already in the corpus (`docs-find.ps1 "<question>"`) - and label those
   decisions as corpus-only, not current-as-of-today.
   The header WARNs in `dad doc-stats` and NEVER blocks `/build` (unlike the security review). Then gate the
   citations:
   ```
   dad source-stats -StaleDays 180
   ```
   180 days, not the default year: pipeline guidance ages fast.

3. **Capture requirements** under `## Requirements` (numbered, testable - WHAT, not HOW; the stack is now
   known, so name real types where it sharpens a requirement). For open questions, propose 2-3 options with
   tradeoffs, recommend one, WAIT for my choice. Reindex after edits.
3b. **Keep the design readable - compact it while it is DRAFT.** If `dad doc-stats -Findings` reports that
   the design has grown too large (size, `amended` stamps, or a long Security decisions section), PROPOSE a
   compaction before adding more: fold each dated amendment into the text it amends, so the doc states what
   is true now; keep ONE entry per security decision; move the superseded wording and the amendment history,
   verbatim, to `docs/archive/DESIGN-history.md` (kept and committed, not indexed). Show me the proposed
   change as a diff and WAIT - the design is the contract, so nothing in it is compacted without my approval,
   and requirement, contract and epic ids never change.
4. **Group into epics** under `## Epics` - the epic layout is the **architect-agent**'s job (its section
   `## 4. EPIC LAYOUT and VERSIONING`; follow it rather than restating it here). Spawn it via the **Task
   tool** (subagent_type: "architect-agent" - an AGENT, not a skill) to propose the layout: **E0 Foundation**
   from its checklist (repository and ignore rules, build and test commands, secrets by name and
   `.env.example`, configuration, logging and error baseline, the version file and changelog, and where the
   project has them CI, deployment, a UI shell, a data store), with every checklist item it leaves out named
   with its reason; then **E1 MVP**, then E2 onward. Pass it step 2d's boilerplate list when there is one. A subagent cannot talk to me, so relay its proposal to me
   and WAIT for my confirmation of EACH epic; the agent then writes only the confirmed epics into
   `## Epics`. 4a and 4b below apply to EVERY epic, E0 included. A design that already has numbered epics
   adopts the rule forward only: epics are never renumbered, an E0 is added, and a line
   `- E1-equivalent: E<n>` names the first feature epic. A small project may have few epics; these are what
   `/stories` expands into stories.
4a. **Check EVERY new epic against `## Goal` - before writing it.** Read the Goal section and find the clause
   the epic serves. In a TEDD project, `## Experience vision` is the Goal. Show me the epic and that clause,
   QUOTED exactly, and WAIT for my confirmation. Then the architect-agent (step 4) writes the epic with
   `- Serves: "<the quoted clause>"` - pass it the confirmed epic and the quoted clause.
   If no clause of the Goal covers it, say so plainly and give me the two choices - do NOT stretch a clause
   to fit, and do not add the epic on your own:
     1. I AMEND the Goal: you add a dated line under `## Goal`
        (`- Amended <YYYY-MM-DD> (human): <new clause> - <why>`) in my words, then the epic may cite it; or
     2. the epic goes under `## Deferred (outside the Goal - recorded, not built)` with one line of why.
   A design whose first brief was a small proof of concept once grew to fifteen epics this way, a third of
   them inside the brief, with no point at which anyone was asked. `doc-stats -Findings` reports an epic with
   no `Serves:` line, and one whose quoted clause is not in the Goal. (An older design with no `Serves:` lines
   and no `## Deferred` section is not flagged; add both the next time it is unlocked.)
4b. **Pricing ask - before moving on from a newly added requirement/epic that has no stories yet, say so and
   WAIT.** When step 3 adds a new requirement or step 4 adds a new epic grouping, count ONLY what currently
   exists (the requirements/epics/stories already in the doc) - there is no real story/task count for the
   thing just added until `/stories` expands it, so do NOT fabricate one. Fill `{unit}`/`{unit-plural}` from
   whatever grouping THIS project's own `docs\DESIGN.md` actually uses: "epic"/"epics" if the doc has an
   `## Epics` section, otherwise "requirement"/"requirements" (this kit's own `docs/DESIGN.md` is the
   no-epics case - S1-S6 above are tagged by Requirement id `R8`/`R35`/`R36`, never an epic id). Never
   hardcode the literal word "epic" here:
   ```
   "Adding {unit} {id} ({feature list}) brings the design to {unitCount} {unit-plural}. Its stories aren't
   priced yet - /stories will show the real story/task count when it expands this {unit}. Add it now, or
   build the {currentStoryCount} stories already scoped first?"
   ```
   WAIT for my explicit answer before continuing to the next requirement/epic or on to contracts.
4c. **Versioning - at the end of step 4, once the epics exist.** Spawn the **architect-agent** via the **Task
   tool** again to draft the four lines of `## Versioning` (scheme, version file, what a bump means, when it
   bumps) from the epics, and to propose semantic versioning or calendar versioning for this kind of project.
   Relay the draft to me and WAIT for MY choice of scheme - there is no default and the agent never fixes
   one. Once I choose, the version file is set to the scheme's starting value. A project with no stories
   drafts the same `## Versioning` section directly in `/design` with me, no epics needed.
5. **Contracts - pin the load-bearing decisions (the step that keeps local dev models from improvising):**
   spawn the **architect-agent** via the **Task tool** (subagent_type: "architect-agent" - an AGENT, not a
   skill). It hunts UNDERSPECIFIED contracts (data formats, core-function semantics like "what exactly does
   apply/replay/merge do", invariants), proposes options, and - after MY choice per contract - pins each
   into the doc's `## Contracts` section WITH a worked example. Relay its options to me and WAIT for my
   picks. (Best run on `quality`/Qwen4 or a frontier model - it is rare and one-shot; you can also run JUST
   this step online, then build on any backend.)
   - Retrofit mode: `/design contracts` runs ONLY this step on an existing design (unlock first if LOCKED).
6. When requirements + epics + CONTRACTS + architecture are set, FIRST run `dad source-stats -LockCheck`.
   If it exits non-zero, do NOT offer to lock: a source the design cites has no tier set by me. Show me its
   list; I tier them with `dad source-tier` in my terminal, then you run the check again. When it passes,
   OFFER to set `Status: LOCKED` and, on my
   OK, flip the header + reindex. Do NOT offer to lock while a load-bearing contract is unpinned (the
   architect-agent reports lock-readiness). Then tell me: run `/stories` to break the epics into stories
   (STORIES.md), then `/taskmap` for tasks, then `/spec` or `/build`.
