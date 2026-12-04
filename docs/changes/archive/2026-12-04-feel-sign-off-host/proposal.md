# Change: feel-sign-off-host
Status: APPLIED 2026-12-04 (human)
Design: docs/DESIGN.md
Created: 2026-12-03

## Why
The console check of the feel sign-off stops piped input and standing answers, but an agent with a shell can give a child process a console of its own (`Start-Process powershell -WindowStyle Hidden -Wait`) and the unmodified script then records a sign-off (found by qa on T63.2, finding D3). The owner chose on 2026-12-03 to DETECT, not prevent: keep the check, record where the sign-off was typed in the trailer, report a sign-off typed from a hidden or non-interactive host, and make C9 state the real limit. `source-tier.ps1` and `change-apply` share the check; they are noted here and not changed.

## What changes

### MODIFIED C9
Base: 36e1a68e4858

````
### C9: R55 the feel gate - the tag, the sign-off, what close-unit refuses, what counts as reviewed
- Amended 2026-12-03 (human), change feel-finding-edges.
- Amended 2026-12-03 (human), change feel-sign-off-host.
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
  on a human gate and counts toward the `Human-gate WIP limit` of R46, at which `close-unit` refuses the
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
  of the task map and does not carry it now, so a removal that was committed first is still seen. The
  two bans - removing a `[feel]` tag, adding an exemption - are written into the prompts of the agents
  that write the task map or close units (dev-agent, qa-agent, ui-agent, hygiene-agent, taskmap-agent)
  and into `/build`. A contract "pinned by the owner" is listed as an informational line, not a WARN.
- **Out of scope:** judging the feel - that is the person's; changing `-UxReviewed`, `-Playtested`, the
  `[ux]` and `[playtest]` findings or the playtest of an experience project; a sign-off given in chat, in
  a file or by a standing answer; a blocking form of any finding; PREVENTING a sign-off typed through a
  console an agent opened for itself (the owner chose on 2026-12-03 to detect and record, not prevent);
  changing the console check of `source-tier.ps1` or `dad change-apply`, which share the limit stated
  above.

````

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: C9 (modified)
Stories citing them: none
Tasks citing them: T63.1 (DONE) cites C9, T63.2 (DONE) cites C9, T63.3 (open) cites C9, T63.4 (open) cites C9, T63.5 (open) cites C9, T63.6 (open) cites C9, T63.7 (open) cites C9, T64.1 (open) cites C9, T64.2 (open) cites C9, T64.3 (open) cites C9, T64.4 (open) cites C9, T67.3 (open) cites C9
DONE work to review: T63.1, T63.2
No story covers: none
<!-- change-impact:end -->
