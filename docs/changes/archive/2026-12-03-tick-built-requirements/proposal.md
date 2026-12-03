# Change: tick-built-requirements
Status: APPLIED 2026-12-03 (human)
Design: docs/DESIGN.md
Created: 2026-12-03

## Why
Every story that cites R38, R40, R49-R52 or R58 is DONE (S8-S10, S13, S16, S17, S24, S25, S48, S53-S58), but their boxes were never ticked, so the design reads as if that work were open. This ticks those seven boxes; no requirement text changes. R54 waits for T63.6 (the open rework of change feel-finding-edges).

## What changes

### MODIFIED R38
Base: 68d918525209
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

### MODIFIED R40
Base: 0d01ddd7e54f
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

### MODIFIED R49
Base: d99c7b77b835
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

### MODIFIED R50
Base: 0a2cd0de4e5c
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

### MODIFIED R51
Base: a3bebef6f365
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

### MODIFIED R52
Base: d74e87e60890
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

### MODIFIED R58
Base: db63bcc816e2
- [x] R58: **A model is pinned per agent, from ONE table, and the installer writes the pins for the
      mode.** `models.json` is the one source: it gains a table agent -> ALIAS (C10), where the alias
      is one of its own `models` entries and never a model id, and no agent file in the repository
      carries a model id - the files under `global\agents\` stay unpinned. The table, on the kit's
      existing lineup, names 18 agents: `quality` for `architect-agent`, `taskmap-agent`, `grade-agent`,
      `security-agent` and `codebase-analyst`; `oss` for `scribe-agent`, `requirements-agent`,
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

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: R38 (modified), R40 (modified), R49 (modified), R50 (modified), R51 (modified), R52 (modified), R58 (modified)
Stories citing them: S8 (DONE) cites R38, S9 (DONE) cites R38, S10 (DONE) cites R38, S13 (DONE) cites R38, S16 (DONE) cites R40, S17 (DONE) cites R40, S24 (DONE) cites R40, S25 (DONE) cites R40, S48 (DONE) cites R38, S53 (DONE) cites R49, S53 (DONE) cites R50, S53 (DONE) cites R51, S54 (DONE) cites R49, S54 (DONE) cites R50, S54 (DONE) cites R51, S55 (DONE) cites R49, S55 (DONE) cites R50, S55 (DONE) cites R51, S56 (DONE) cites R49, S57 (DONE) cites R52, S58 (DONE) cites R58
Tasks citing them: T46.26 (DONE) cites R58, T46.29 (DONE) cites R51, T46.34 (open) cites R49, T46.34 (open) cites R52, T51.3 (open) cites R40, T63.7 (open) cites R51
DONE work to review: S8, S9, S10, S13, S16, S17, S24, S25, S48, S53, S54, S55, S56, S57, S58, T46.26, T46.29
No story covers: none
<!-- change-impact:end -->

## Follow-up
- 2026-12-03 S8: no rework - the change only ticks R38's box; the text S8 built against is unchanged.
- 2026-12-03 S9: no rework - the change only ticks R38's box; the text S9 built against is unchanged.
- 2026-12-03 S10: no rework - the change only ticks R38's box; the text S10 built against is unchanged.
- 2026-12-03 S13: no rework - the change only ticks R38's box; the text S13 built against is unchanged.
- 2026-12-03 S16: no rework - the change only ticks R40's box; the text S16 built against is unchanged.
- 2026-12-03 S17: no rework - the change only ticks R40's box; the text S17 built against is unchanged.
- 2026-12-03 S24: no rework - the change only ticks R40's box; the text S24 built against is unchanged.
- 2026-12-03 S25: no rework - the change only ticks R40's box; the text S25 built against is unchanged.
- 2026-12-03 S48: no rework - the change only ticks R38's box; the text S48 built against is unchanged.
- 2026-12-03 S53: no rework - the change only ticks the R49-R51 boxes; the text S53 built against is unchanged.
- 2026-12-03 S54: no rework - the change only ticks the R49-R51 boxes; the text S54 built against is unchanged.
- 2026-12-03 S55: no rework - the change only ticks the R49-R51 boxes; the text S55 built against is unchanged.
- 2026-12-03 S56: no rework - the change only ticks R49's box; the text S56 built against is unchanged.
- 2026-12-03 S57: no rework - the change only ticks R52's box; the text S57 built against is unchanged.
- 2026-12-03 S58: no rework - the change only ticks R58's box; the text S58 built against is unchanged.
