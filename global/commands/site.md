---
description: Write or refresh the project's one-page what / why / how site (site/index.html) from site/PROMPT.md, run its checks, and stop - a DRAFT for the owner to review.
argument-hint: [optional - "check" runs only the two checks; empty = write the page, then check it]
---
Build the project's one-page site from its own documents. Be decisive - act, don't narrate.
This command spawns NO agent: you do the work yourself, in this session. Argument: **$ARGUMENTS**

If the argument is `check`, skip steps 1-4 and run ONLY the two checks of step 5: report both results and
what no tool checked, change NOTHING (no fixing, no writing), and STOP. Otherwise:

1. Read `site/PROMPT.md`. If it is missing, say so, tell me to run `dad upgrade-project` (it adds the
   prompt without touching anything else), and STOP. Never improvise a prompt.
2. Read the documents the prompt names: README, the guide, CHANGELOG, `CLAUDE.md`, and DESIGN / STORIES /
   TASKS where they exist. Read `docs/STYLE.md` too: its palette and its `## Motion` section are the look
   and the motion rules the page follows. Use `search_datasheets` for details rather than whole files.
3. Write `site/index.html` and `site/README.md` IN THIS PROJECT, following the prompt's sections 1-6.
   The page states only what those documents state. Its opening HTML comment carries
   `Written against: <version>` (the project's VERSION) and lists the documents you read. Anything the
   documents do not support is left out, or listed for me to confirm.
4. Run the browser checks the prompt's section 7 names (widths, scripts off, print, network, keyboard)
   and report each result plainly. If no headless browser is available, say which checks you could not run.
5. Run the two mechanical checks and report both results:
   ```
   dad site-check
   dad motion-check site/index.html -ProjectDir .
   ```
   When you wrote the page in this run, fix it and re-run until `dad site-check` passes; report
   `dad motion-check` as it printed. In `check` mode only report, and fix nothing.
   When you wrote the page in this run, record the commands of steps 4 and 5 and their results in
   `site/README.md` (the prompt's section 7 asks for that record).
6. Report: what you built, the check results, what NO tool checked (whether it looks right - that is my
   call), and any statement you were unsure the documents support. Then STOP.

The output is a DRAFT. Do NOT commit it, and do not stage it: I review the page first. The page does not
update itself; run `/site` again when the documents change (`dad doc-stats -Findings` says when the page
was written against an older version).
