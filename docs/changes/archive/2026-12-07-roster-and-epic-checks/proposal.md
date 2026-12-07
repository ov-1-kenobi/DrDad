# Change: roster-and-epic-checks
Status: APPLIED 2026-12-07 (human)
Design: docs/DESIGN.md
Created: 2026-12-07

## Why
The applied change `early-versioning-and-epics` added `deploy-agent` (R64) but left the agent roster in R6, R58 and C10 at 18, so the suite and `models.json` cannot go to 19 without contradicting the LOCKED text (S74, T74.4 is blocked on this). R63 (d) also names a `doc-stats` check that cannot be computed - a story's kind is not a field - and R63 (1) names a scaffold value that is unknown at scaffold time; the owner chose on 2026-12-07 to bring R63 into line with S73 (the computable checks, and `0.1.0` as the scaffold's starting value). R62 still lists four decisions as open that the owner took on 2026-12-07 (S75 records them); MODIFIED R62 writes them into the requirement.

## What changes

### MODIFIED R6
Base: 64b1d881e34d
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

### MODIFIED R58
Base: ee118344ee41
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
      Amended 2026-12-03 (human), change tick-built-requirements.

### MODIFIED R63
Base: 168fd13238e3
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
      Added 2026-12-06 (human), change early-versioning-and-epics.

### MODIFIED R62
Base: 7de42fae652f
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
      Added 2026-12-06 (human), change site-page.

### MODIFIED C10
Base: a2b8869b4321
````
### C10: R58 agent model pins - the table in models.json, what install writes, per mode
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
````

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: R6 (modified), R58 (modified), R62 (modified), R63 (modified), C10 (modified)
Stories citing them: S58 (DONE) cites R58, S73 (open) cites R63, S75 (open) cites R62
Tasks citing them: none
DONE work to review: S58
No story covers: none
<!-- change-impact:end -->

## Follow-up
- 2026-12-07 S58: no rework - "record it" (owner, in answer to: T74.4 of S74 already owns the 18 -> 19 move - the deploy-agent file, its models.json row, the uninstall entry and the S58 count cases - so a rework task on S58 would duplicate it).
