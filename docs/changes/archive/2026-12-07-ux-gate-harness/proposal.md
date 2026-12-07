# Change: ux-gate-harness
Status: APPLIED 2026-12-07 (human)
Design: docs/DESIGN.md
Created: 2026-12-05

## Why
The human gates of a visible surface (`[feel]` R55, `[ui]` and the playtest of step 3b) are run today from a prose protocol that the person follows by hand, and nothing records what was looked at, in what order, for how long, or what the person said - the T67.3 verification run had to be reassembled from pasted outputs, and its contact sheets were swept out of `_tmp\` at the next story close. A scripted, replayable FTUX (first-time user experience) scenario with a step runner and a logger lets the person select and run the steps they want, and leaves evidence a later reader (grade-agent, the owner, a re-check after a regression) can open.

## What changes

### ADDED R60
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

### ADDED C11
````
### C11: R60 dad ux-run - the scenario file, the step verbs, selection, the evidence folder, exit codes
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
````

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: R60 (added), C11 (added)
Stories citing them: none
Tasks citing them: none
DONE work to review: none
No story covers: R60, C11
<!-- change-impact:end -->
