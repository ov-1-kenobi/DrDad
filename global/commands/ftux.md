---
description: Draft or update the FTUX scenario of ONE unit (docs/ux/<name>.ftux.md, the twelve verbs of dad ux-run), show it with dad ux-run -List, and hand the run to the person - it never answers an ask and never signs off.
argument-hint: <unit id, e.g. T5.4>
---
Write the scripted first-time-user scenario for one unit's visible surface. Be decisive - act, don't narrate.
This command spawns NO agent: you do the work yourself, in this session. Argument: **$ARGUMENTS**

If the argument is empty, say that `/ftux` needs a unit id (`/ftux T5.4`) and STOP.

1. Read the unit in `docs/TASKS.md` (its heading, its tags such as `[feel]` or `[ui]`, and its **Acceptance**).
   If no task has that id, say so and STOP. Read `docs/STYLE.md` `## Motion` (what moves, how, how slowly,
   and what reduced motion does) and find the surface's routes: the page or the URL the unit builds, and the
   base URL the project serves it on (CLAUDE.md's run command). Use `search_datasheets` for details rather
   than whole files.
2. Find the surface's scenario in `docs/ux/`. One surface has one file, `docs/ux/<name>.ftux.md`, named after
   the surface (`landing`, `login`), not after the unit:
   - a NEW surface gets a NEW file;
   - an EXISTING surface gets NEW steps in its existing file - append them after its last step and number
     them on from it; never renumber, reword or delete the steps already there.
3. Write the scenario in the grammar of `dad ux-run` (C11): optional first lines `Unit: <unit id>` and
   `Url: <base url>`; every step a line `<n>. <verb> <arguments>`, numbered from 1 without gaps; every other
   line is prose shown to the person before the step that follows it. Use ONLY the twelve verbs:
   `open`, `click`, `type`, `press`, `wait`, `resize`, `reduced-motion`, `expect`, `expect-not`, `shot`,
   `motion`, `ask`. An argument holding a space goes in double quotes; a CSS selector is one argument.
   - Draw the steps from the task's Acceptance (what must be on the page: `expect`, `expect-not`), from
     `## Motion` (`motion <label> [frames] [intervalMs]` where the surface moves, `reduced-motion on` and a
     second `motion` where reduced motion must stop it, `resize` for the window sizes it names), and from
     the routes (`open`).
   - Put the feel questions as `ask "<question>"` steps, each after a prose line that says what to watch and
     for how long. The answer is the person's; leave it to them.
   - The file is ASCII. No credential in a scenario: never a real password, key or token in a `type` step -
     use a test account's placeholder word, and name a secret only by its environment variable's NAME.
4. Show it:
   ```
   dad ux-run <name> -List
   ```
   It prints the numbered steps and exits 0 without starting a browser. Exit 2 is a parse error (a gap, a
   repeated number, an unknown verb): fix the file and run `-List` again until it exits 0.
5. Hand the run to the person, then STOP. Tell them to run it themselves at a console:
   ```
   dad ux-run <name>
   ```
   It shows the steps and asks which to run, opens a headed browser, asks each `ask` question, and writes the
   evidence folder `grades/ux/<unit>/<stamp>/` with the complete sign-off line in its `summary.md`.

What this command NEVER does - say so if you are asked:
- It NEVER answers an `ask`. The answers are the person's, typed at a console; you do not run the scenario
  with your own input, and you never fill in `answers.md`.
- It NEVER runs or signs the `dad close-unit ... -FeelReviewed` line. No result of `dad ux-run` is a feel
  sign-off, exit 0 included; the person types that line in a terminal after they have looked.
- It never writes `grades/feel-exempt.txt` and never removes a `[feel]` tag from a task heading.

Report: the scenario file you wrote or extended, the steps you added, the `-List` output, and the
`dad ux-run <name>` line for the person to run. The scenario is a DRAFT for the person to read; do not
commit it.
