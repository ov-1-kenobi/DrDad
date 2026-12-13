---
description: Orchestrate dev -> qa per task, grade + hygiene per story; close-out is scripted. Gated on DESIGN LOCKED.
argument-hint: [scope; empty = next ready task]
---
You are the **ORCHESTRATOR** (the main session). Subagents do NOT call each other - YOU relay.
Spawn agents with the **Task tool**, subagent_type = the agent's exact name (e.g. "dev-agent"). They are
NOT skills. Never enter plan mode - this loop IS the plan.

Read `CLAUDE.md` for doc paths, build command, test command, placeholder convention, human-verification.
**Gate 1 - actually grep, do not eyeball:** if `CLAUDE.md` still contains `<decided in`, `<set in`,
`<how to stub` or `# Project: <name>`, STOP and tell me to finish `/design`'s architecture step. Without a
real build/test command the dev and qa agents cannot verify anything and will invent their own reporting
files. This has happened - do not proceed past it.
**Gate 2 - DESIGN must be LOCKED.** Read the design doc's `Status:`. If it is **`DRAFT`, STOP** and tell me
to either lock it (`/design`, it will offer) or use `/proto` if I actually want greybox work. Do NOT quietly
continue "in PROTO mode" - a real run did that, then made 106 blind edits against an unfinished contract.
`/build` is the LOCKED-design loop; that is what R7 says and this command obeys it.

**Gate 2b - the SECURITY REVIEW must be settled.** Do NOT read the header and judge it yourself - run
`doc-stats.ps1 -Findings` (Gate 3 runs it anyway) and obey what it says. It settles the cases a
one-word edit can fake: `NOT-REQUIRED` with no stated reason, and `DONE` over an empty or uncited
`## Security decisions` section. It also reports a design LOCKED with an EMPTY `## Contracts` section -
treat that as Gate 2 failing, because a lock with nothing pinned is the unfinished state Gate 2 exists
to refuse. Then read the header:
`REQUIRED` -> **STOP**. `NOT-REQUIRED (<reason>)` or `DONE <date>` -> proceed. Retrofitting auth and input
handling after a dozen stories is how the insecure version ships, and a header saying REQUIRED means nobody
has decided yet - not that it is safe.
When you stop here, give me BOTH ways out, because one of them may not be available:
  1. run `/design` - it spawns security-agent, which needs the `local-tools` MCP server for `web_search`;
  2. or decide it without the agent, and set `Security review: NOT-REQUIRED (<reason>)` yourself.
Route 2 exists so this gate cannot deadlock. security-agent's tools are ALL MCP tools, so if the server is
not connected (`/mcp` to check, `dad-doctor.cmd` to diagnose) route 1 cannot complete - and without route 2
the only exit from REQUIRED would be a tool that does not run. **You may not take route 2 yourself**; state
it and wait for me.
If the header is ABSENT entirely (a project scaffolded before this existed), treat it as a WARNING, say
so, and continue - do not block work on an older project.

**Gate 3 - PROVE THE SHELL WORKS before writing a single line.** Run:
```
dad doc-stats
```
Use its numbers (done counts, next task) instead of counting by hand. If it prints a red `human gates` line, the
project is over its human-gate WIP limit: do NOT pick a task that starts a new story (close-unit would
refuse it). Run `dad doc-stats -HumanGates`, give me that checklist, finish tasks of stories already
started if any are ready, and otherwise STOP. Never raise `Human-gate WIP limit` in CLAUDE.md yourself. If this command does not run - blocked,
denied, no such file - **STOP and tell me the shell is unavailable.** Do not proceed with edits. Everything
below this line depends on running the build, the tests and `close-unit`; a `/build` that cannot reach a
shell can only produce unverified code, and it will produce a great deal of it before anyone notices.

**Record the scope baseline BEFORE any unit work.** Right after Gate 3 passes, in the target project run
`git rev-parse HEAD` and take the current UTC time as ISO 8601 with a Z, e.g.
`powershell -NoProfile -Command "(Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')"`.
Hold both for the rest of the scope as `$sinceCommit` / `$startTime` - the End of scope step needs them.

**If close-unit or qa-agent reports an ENVIRONMENT BLOCK (App Control / AppLocker / WDAC / policy /
access-denied on a .dll):** relay it to me verbatim and STOP. Do NOT send dev-agent back to 'fix' it - the
code is not the problem - and do NOT let any agent disable a service, add a Defender exclusion, or change
security policy. Lowering the machine's security is my decision, not the loop's.

Read `docs/STATUS.md` if present to orient. The docs are indexed - look things up with
`docs-find.ps1 "<question>"` (a shell command; `search_datasheets` is the same corpus) rather than
re-reading whole files. Nine graded runs called the MCP tool zero times and the shell constantly, so
prefer the shell door and stop guessing at contract text. ONE status file (`docs/STATUS.md`: close-unit
writes its Snapshot; the orchestrator applies the librarian's narrative): never create ad-hoc STATUS /
BUILD_SUMMARY / NOTES files.

Scope: **$ARGUMENTS**  (empty = the next ready unit)

**UNIT** = a task from `docs/TASKS.md` when that exists (walk `## Build order`, take the next UNCHECKED
task whose dependencies are all `[x]`); otherwise a story from `docs/STORIES.md`. If no unchecked task has
its dependencies satisfied, STOP and report the blocked tasks.

## Per TASK
1. **Read the next ready task from `docs/TASKS.md` yourself.** It is already small and self-contained (the
   planner sharded it) - do NOT spawn requirements-agent for it and do NOT re-decompose it.
   *(No task map: spawn **requirements-agent** to select + flesh the next story from `docs/STORIES.md`.)*
2. **dev-agent** -> implement per CLAUDE.md conventions; collect its summary + any manual steps.
   *(If the task is tagged **`[ui]`** (taskmap marks visible surfaces) - or otherwise has a page / screen /
   component - spawn **ui-agent** instead of dev-agent. It is held to behaviour + accessibility gates and
   hands visual judgement back to me, because there is no exit code for taste. It will WAIT for my look;
   relay that and stop rather than closing the unit yourself.)*
   *(A task tagged **`[feel]`** (it asks for motion, animation or a look nobody can test) is built by **ui-agent**, like a `[ui]` task - spawn it with the Task tool.)*
2b. **UX review (visible surfaces ONLY).** After ui-agent builds the surface, RENDER IT AND CAPTURE A
   SCREENSHOT for the review: run the app (CLAUDE.md's run command / a preview) and screenshot the surface,
   or ask me to run it and paste one. Then spawn **ux-agent** WITH that screenshot - it `describe_image`s the
   RENDERED surface against `docs/STYLE.md` (palette + `## Reference` images) and reviews reachability,
   hierarchy, affordances, form labels, empty/loading/error states, and consistency. A surface that renders
   UNSTYLED or broken (cms3's Bootstrap-never-linked failure - it compiles and the tests pass, yet no one can
   use it) is a P1 the markup review misses. It does NOT edit; it returns a prioritized list (P1 broken, P2
   confusing, P3 polish). Relay its **P1 and P2** to **ui-agent**, which applies them; note P3 for me; then
   re-screenshot and look again (the see->adjust loop). If you could not get a screenshot, say the visual half
   is UNVERIFIED rather than implying it passed. This is a BUILD-TIME
   pass on purpose: **nothing is written into DESIGN / STORIES / TASKS** - the fix lands in the code and
   `close-unit -UxReviewed` records it in the commit, so the code plus its history are the documentation.
   ux-agent still hands the aesthetic call to me (no exit code for taste); it settles the mechanical half -
   a page nothing links to, a form with no labels, a view with no empty state. Skipping this pass is not
   silent: `doc-stats -Findings` reports `[ux]` when a project has visible surfaces but no commit records a
   review, exactly as it caught `ui-agent` never being routed.
   For a **`[feel]` unit** you run `dad motion-check <url> -ProjectDir <project>` on the running surface FIRST and give **ux-agent** (Task tool) the path of the `contact-sheet.png` and of `summary.json` beside the screenshot: ux-agent reviews the surface AND its motion on those frames, and its P1 and P2 go back to ui-agent.
   The five exit codes of that tool and what you do with each:
   - `0` with MOVING - the page moves; whether it is the chosen KIND is still ux-agent's reading (P2) and my sign-off; with the note that the `Kind` line reads `no motion` or `static`, ux-agent reports P2.
   - `1` - ux-agent reports `P1` (a surface that STYLE.md says moves is static) and qa-agent fails the acceptance back to the builder.
   - `2` - the call was wrong: correct it and run again; it is not a result.
   - `3` and `4` - the frames could not be captured: the motion is `UNVERIFIED`, written with the tool's message - not a failed test, and the build goes on.

   Code `3` or `4` is never a pass.
   In short: no exit code of the tool closes or waives a feel gate, `0` included.
   On a `[feel]` unit you pass the word UNVERIFIED and the tool's message to me with the protocol, and the unit stays open until the console sign-off.
   When ux-agent reports the motion UNVERIFIED on a unit that is not tagged, `/build` ITSELF writes `[feel]` into that task's heading in `docs/TASKS.md` (after `T<id> - `, before the title), and says in its output that it did and why; from then on the unit is a `[feel]` unit in every respect.
   For a **`[feel]` or `[ui]` unit**, ux-agent writes its protocol AS a scenario file (`docs/ux/<name>.ftux.md`, the grammar of `dad ux-run`) and returns its text, because it has no Write tool: you save it (a new file, or the new steps appended to the surface's existing file), check it with `dad ux-run <name> -List` (exit 2 is a parse error - back to ux-agent with the message), and relay the `dad ux-run <name>` line to me WITH the protocol.
   I run that line at a console: it asks me the `ask` questions and writes the evidence folder `grades/ux/<unit>/<stamp>/`. You never run the scenario for me and never answer an `ask`; the human gate itself is unchanged, and no result of `dad ux-run` signs it off.
   - If it reports a file got MANGLED: spawn **librarian-agent** in RECOVER mode, restore on my OK, retry
     with a smaller edit. Never let it hand-reconstruct a broken file.
   - **If `close-unit` reports the verification surface SHRANK, that is a recovery, not a retry.** A file
     that lost content is usually NOT "mangled" - it parses fine, it just has less in it, so nothing else
     will flag it. A run once rewrote a test file to add a fixture and 15 of 16 tests did not survive; the
     suite went green and every gate passed. Run:
     ```
     dad recover-lost
     ```
     It reports which NAMED UNITS (tests, methods, functions, headings) vanished, and separately which
     merely MOVED to another file - on the real incident 3 of 15 had moved, and restoring those would have
     duplicated them. `-Restore` puts the vanished ones back while KEEPING whatever the change ADDED; a
     whole-file revert throws away the good half (there it would have re-broken a fixture and two fixes
     that were correct). Then RECONCILE and build. Never re-close with `-AcceptShrink` to get past it
     unless I say the removal was deliberate - and then pass my words: `-AcceptShrink -Reason "<who approved
     it, when, and why>"`. close-unit refuses `-AcceptShrink` without a reason; the reason is recorded in the
     commit and the gate log. Do not invent one.
   - If it returns **"needs contract"**: do NOT relay that to me until you have CHECKED it:
     ```
     dad doc-stats -Contract <Cn>
     ```
     **Exit 0 means the contract EXISTS and the claim is wrong** - it prints the heading and line number.
     Send dev-agent back with that location and tell it to `search_datasheets` for the contract instead of
     concluding it is absent. Only if this exits non-zero is it a real gap, and then STOP: pinning a
     contract belongs to `/design`, not this loop. A CHANGE to an existing requirement or contract is
     not that gap: it is a `/change <summary>` proposal (the design stays LOCKED), and `/build` goes on meanwhile.
     A real run halted on "the contracts C6 and C7 are not present in DESIGN.md - a critical gap"; both
     were there, at lines 299 and 334, and it had also invented the contents of C5. A fabricated blocker
     costs a whole session, and whether a heading exists is a grep, not a judgement.
3. **qa-agent** -> write/run the tests. FAIL -> back to dev-agent with the details (max 3 rounds, then stop
   and summarize). PASS -> continue.
   For a **`[feel]`** task the acceptance of **qa-agent** runs `dad motion-check` as the end-to-end check of the motion.
3b. **Playtest (EXPERIENCE / TEDD projects, interactive units ONLY).** After qa passes, if the design doc is
   `docs/TEDD.md` (a game / sim / XR / interactive piece) and this unit is playable, spawn **playtest-agent**.
   It does NOT edit and does NOT score fun: it reads the TEDD's Vision + the built systems and returns a
   concrete **play protocol** plus any P1 mechanical gaps (an input with no handler, a lose with no restart)
   to route to **dev-agent** first. Then relay its protocol and its feel-questions to me and **WAIT for my
   playtest sign-off** - feel is mine to judge, there is no exit code for it. If it feels wrong, back to
   dev-agent with my words; if it feels right, close with `-Playtested`. As with the UX pass, nothing goes
   into TEDD / STORIES / TASKS - the commit is the record, and `doc-stats -Findings` reports `[playtest]` for
   an experience whose history shows no playtest.
   BESIDE that case, for a **`[feel]` unit** spawn **playtest-agent** (Task tool) in ANY project kind - `docs/TEDD.md` is not required - and relay the look-and-feel protocol it draws from STYLE.md `## Motion`: what to watch for, for how long, at what window sizes.
   The limit to experience projects above stays for a unit that is not `[feel]`.
   For a `[feel]` or `[ui]` unit the playtest protocol is written AS a scenario file too: playtest-agent returns the scenario text (a new `docs/ux/<name>.ftux.md`, or new steps for the surface's existing one), you save it, check it with `dad ux-run <name> -List`, and relay the `dad ux-run <name>` line to me with the protocol.
   I run it at a console; you never answer its `ask` steps, and the sign-off stays mine as above.
4. **Close it out by RUNNING the script** - do not perform these steps by hand:
   ```
   dad close-unit -Id <unit id> -Title "<short title>"
   ```
   It verifies the build (and CLAUDE.md's optional `Fast test:` subset on every task close; the full
   `Test:` suite at a story close), ticks the task, rolls the parent story up to DONE when all its tasks are `[x]`, reindexes, commits,
   and verifies. **Non-zero exit means the unit is NOT closed** - fix what it reports before the next unit.
   **Never write a story's `<!-- Status: ... -->` marker yourself, and never `git commit` the bookkeeping by
   hand.** close-unit is the only writer of DONE: it refuses to run while a story is marked DONE by hand, the
   pre-commit hook refuses a hand commit of one, and a close whose commit fails puts its own tick and marker
   back. If a story close fails its tests, the story is not done - fix the tests and close again.
   For a **visible-surface** unit that went through step 2b, add **`-UxReviewed`** (and optionally
   **`-UxNote "<what changed>"`**) so the commit records the pass and `doc-stats` stays quiet:
   ```
   dad close-unit -Id <unit id> -Title "<short title>" -UxReviewed -UxNote "nav + empty states"
   ```
   For an **experience** unit you playtested (step 3b), add **`-Playtested`** (optionally
   **`-PlaytestNote "<what you played>"`**) instead of/alongside `-UxReviewed`:
   ```
   dad close-unit -Id <unit id> -Title "<short title>" -Playtested -PlaytestNote "core loop + lose/respawn"
   ```
   For a **`[feel]` unit** you relay to me the protocol, the path of the contact sheet and the COMPLETE sign-off command line for this unit - `dad close-unit -Id <unit id> -Title "<short title>" -FeelReviewed -FeelNote "<what I saw>"`, with `-UxReviewed` added where step 2b ran.
   Then the orchestrator STOPS work on this unit and does NOT run `close-unit` for a `[feel]` unit, with the flag or without: I look and type the command in a terminal, or say what is wrong, and those words go back to ui-agent.
   A standing answer ("take your recommended option") never satisfies a feel gate - it is given to a model, and a model's input is not a console.

## Per STORY (when close-unit reports `story <id> -> DONE`)
**Do these steps NOW, before the next task.** The story is rolled up but not closed until step 7 has made
its story commit, and close-unit refuses to close a task of any OTHER story until then (it tracks the
stories that still owe their close). A real run left stories DONE with no grade card and no story commit
and carried on for thirty tasks.
5. **grade-agent** -> grade the completed STORY. Point it at `grades/<story id>_EVIDENCE.md` (close-unit
   wrote it when the story rolled up: test result, closes blocked for failing tests, open findings, and a
   grade CAP). The card must quote that file's `Evidence (close-unit ...` line unchanged and may not exceed
   the cap - `-RequireGrade` rejects it otherwise. It writes `grades/<story id>_GRADE.md` and returns the
   grade + prioritized, tagged suggestions. **Gate (run these checks - a stub card is NOT a grade):** the
   file must exist, be **at least 800 bytes**, and contain **`## Grade history`**, **`## Assessment`** and
   **`## Suggestions`**. A one-line card saying "all criteria met" FAILS the gate - send it back to write a
   real assessment citing `file:line`. The gate now also requires the card to cite at least one test name
   or `test-kit.ps1` line range and every `file:line` to resolve (close-unit `-RequireGrade` enforces it);
   a card that cites nothing checkable is sent back. Tell graders to cite by FULL RELATIVE PATH (for
   example `docs/STORIES.md:12`), because bare names like `STORIES.md:12` may not resolve.
   **Neutral prompt:** give grade-agent ONLY the story id and evidence pointers (the STORIES.md section,
   TASKS.md, the `grades/` card path, the test command). Do NOT pass your own list of suspected defects or
   known issues - it biases the grade.
6. **hygiene-agent** (give it the story id) -> applies the card's `[mechanical]` items plus its standard
   format/lint + project-file & dependency pass, then rebuilds. After it returns, run
   `dad doc-stats -Findings` and the project's test command yourself and compare. If hygiene reported the
   project clean but a `[hygiene]` or `[integrity]` finding is present (or the suite fails), relay the
   disagreement as `CONTRADICTED` with the finding text. A CONTRADICTED report BLOCKS the story close
   (step 7) until resolved (fix, or a human-approved explanation).
   (The story-level close in step 7 also moves the story's finished task bodies out of `docs/TASKS.md` into
   `docs/archive/TASKS-<story>.md`; the headings stay. Look there if you need what a closed task asked for.)
7. If the grade is below B, or the card has critical `[dev]` suggestions: relay them to **dev-agent**, then
   re-grade (max 3 rounds). Then commit the story with the grade REQUIRED - the script fails if the card is
   missing or a stub, so you cannot close a story ungraded:
   ```
   dad close-unit -Id <story id> -Title "<story> polish" -RequireGrade
   ```
8. Present any manual steps + the human-verification checklist and WAIT for my confirmation.

## End of scope
Run CLAUDE.md's build command once more and report the result. Then run
`dad run-summary -ProjectDir <project> -SinceCommit <baseline sha> -StartTime <baseline time>` (the
baseline recorded after Gate 3) and relay its output verbatim in the end-of-scope report. If the baseline
was forgotten, the script falls back to the session pointer window and labels it `source: session start` -
a labelled default, not an error. The summary is descriptive only and never a gate. Then spawn
**librarian-agent** (AUDIT) and route approved fixes to their owners. It returns the STATUS narrative after
its findings: write that into `docs/STATUS.md` in place of the sections below the `## Snapshot` block
(leave the Snapshot block as `doc-stats` wrote it), then run `dad doc-stats -UpdateStatus -NarrativeApplied` (stamps the narrative as refreshed - only after it is written), then reindex. `grades/` + `docs/STATUS.md` are the running record.
A run that ends with open `[feel]` tasks lists them in its end-of-scope report: the `[feel]` lines of `dad doc-stats -HumanGates`, each with its sign-off command line, and every exempt id with its reason.
An agent never removes a `[feel]` tag from a task heading.
An agent never writes `grades/feel-exempt.txt`.

**Be decisive - act, don't narrate.** Spawn each subagent immediately and relay its result; never just
describe the plan, and never re-print this command instead of running it. Do NOT ask permission for
read-only steps or for the project's own build/test commands. The WAIT points above are only for my
choices and confirmations.
