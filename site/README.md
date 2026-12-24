# site/ - the DrDad what / why / how page and cheat sheet

One static page, `index.html`, for a newcomer to open once and for a user to keep open. Its sections:

1. `#what` - what the kit is, in one sentence, and the single idea behind it (the hero with the globe).
2. `#new` - what 0.67 adds, rolled up: OpenCode as an opt-in third harness (S82) and its end-to-end run, the
   measurement rounds before it (S80, probe rounds 2 and 3), Local on Basalt (S79) and S87, the two fixes, then
   "What it runs on": the harness table (from the README), the three modes and the two local model servers.
   The Basalt part of 0.66 (Dr. Fubbs, the measured numbers, the tests, the outcomes) is kept inside it as
   `#basalt`. Moved here, below the intro, on the owner's request of 2026-12-24.
3. `#why` - each gate and the failure it was earned from; a gate log of real refusal lines.
4. `#how` (`#how-map`) - the close-up: one unit at a time through the `close-unit` gate.
5. `#flow` - the big picture: a playable, layered map of the whole process (below).
6. `#agents` - the 19 sub-agents (added 2026-12-24 on the owner's request; below).
7. `#feel` - the feel gate: motion and feel are judged by a person.
8. `#road` - the roadmap as of 2026-12-24: what waits for the owner, what was done since 0.66.3, the direction.
9. `#sheet` - the cheat sheet: which command when.

### The agents (`#agents`)

A group panel on the left lists the 19 agents in five groups (design and research, planning, building, review
and judgement, existing code and knowledge), each name a link to `#ag-<name>`; ONLINE marks the four that go
online. Selecting a name opens that agent's card in the details panel on the right, in four tabs: Character,
Origin, Use, Tools.

- Character is this page's one-line summary of the agent's own file in `global/agents/`, followed by one or two
  lines quoted from it. The generator checked every quote against the file (whitespace, `**` and backticks
  ignored). Origin is the earliest CHANGELOG entry that names the agent (requirements-agent is not named in the
  CHANGELOG, and its card says so). Use is drawn from the agent's description and the commands that name it.
  Tools is the agent's `tools:` line, with online / offline and writes files / read-only derived from it.
- Keys: Left / Right (and Home / End) move between the tabs; the selected tab is the only one in the Tab order.
  A link such as `index.html#ag-qa-agent` opens with that agent selected; selecting a name puts focus on the
  card's heading and updates the address.
- No JavaScript: every card is shown in full, one after another, each tab under its own heading. Print: the
  same, without the group panel.
### The flow map (`#flow`)

Six layers as bands - you, the commands, the agents, the scripts and gates, the documents, git - and 15
steps in play order: 13 numbered steps from `/scaffold` to the release, plus `/proto` and `/spec` as two
branches (dashed, marked ALT). Each piece sits in its layer, appears the first time a step uses it and
stays, dimmed, afterwards; lines show who starts what, which agent writes which document, which script
checks or refuses, and what is committed. Step 08 is the refusal: the line toward the commit turns red and
stops.

- Controls: a numbered step strip, Restart, Previous, Play / Pause, Next, "Whole map" (fit the map to the
  width) and "All steps as text". Left / Right (and Home / End) step when the widget has focus. It starts
  PAUSED; Play advances every 5 seconds and stops at the last step. The link `index.html#flow-play` starts
  it playing.
- Reduced motion, or the MOTION button off: stepping still works, changes are instant, Play is disabled.
- No JavaScript: the complete map is drawn, followed by the 15 steps as a text list. Print: the same.
- The map's SVG was generated once from a table of pieces and connections and pasted in as static markup;
  each piece and line carries `data-s`, the steps that use it. The captions are the text of that list.

## Status: held by R62 and Story S75

This folder is not a kit feature. It is not installed by `install.cmd` and nothing in the kit reads it.
Its mechanical rules (one file, ASCII, LF, no resource leaves the page, `@media print`, a `Written against:`
line, reduced motion, a MOTION control) are requirement R62 in `docs/DESIGN.md` and Story S75, and
`dad site-check site/index.html` is the check of them. The look and the motion stay the owner's call, held
by `dad motion-check` and a person.

Two consequences:

- The page is written from `README.md`, `CHEATSHEET.md`, `docs/GUIDE.md`, `CLAUDE.md`, `CHANGELOG.md`,
  `docs/STATUS.md`, `docs/TASKS.md` and the files in `global/agents/`, as they stood at 0.67.0 (2026-12-24). Those files are the truth. When they change, this page does not
  follow by itself - update it by hand, or delete it.
- The suite holds the page's mechanical rules (the T75.3 case runs `site-check.ps1` on it) and its general
  sweeps read this README like any other kit markdown (ASCII-only text, line endings, script names that
  must exist). It does not hold the page's content or look. Keep both files ASCII with LF line endings.

## How to open it

Open `site/index.html` in a browser, straight from the folder. It is one file with inline CSS, SVG and
JavaScript. It needs no server and makes no network request; the only links that leave the page are plain
links to the repository and to the source documents beside it.

## The direction (the owner's choice, 2026-12-02)

- Look: a computer-terminal page drawn like a vector display - a near-black screen, thin glowing line work
  in amber, green for PASS, red for REFUSED, cyan for schematics, a faint scanline texture, upper-case
  monospace labels. Every graphic is inline SVG. No raster image, no icon font, no web font.
- Motion: dynamic SVG animation - line work that draws itself, units that travel the pipeline, a gate scan
  with a bracket lock-on, a typed gate log, a rotating wireframe, a drifting grid, and in the flow map pieces that draw in and dots
  that travel the connection lines. The exact figures on the page never count up: they are right from the
  first frame.
- Reduced motion: with `prefers-reduced-motion: reduce`, or with the MOTION button off, every animation
  stops and every diagram is shown complete. With JavaScript disabled no content is hidden.
- Print: black on white, no glow, the diagrams drawn, the cheat sheet in two columns.

The look and the motion were chosen by the owner. Whether they are right is the owner's judgement, not a
check's.

## How it was verified (2026-12-02, Edge 158)

The kit's own tool, from the repository root:

```
dad motion-check site/index.html -ProjectDir .
```

Result of the last run: exit 0, `RESULT: MOVING`; pair scores 5.5262%, 5.3283% and 4.185% against the
default minimum of 0.05% (3 of 3 pairs reach it, 2 needed); `reduced motion: 0% - stops (the page saw the
emulation: yes)`. The scores differ a little from run to run. The frames and the contact sheet are written
under `_tmp\motion-check\`, which is not committed.

The same tool on the page scrolled to a diagram (`file:///<path>/site/index.html#how-map`, with
`-Frames 8 -IntervalMs 3000` to cover the 24 second loop) reported MOVING on 7 of 7 pairs and reduced
motion `stops`.

The flow map while it plays (`file:///<path>/site/index.html#flow-play -Frames 8 -IntervalMs 3000`, about
four steps): exit 0, MOVING on 6 of 7 pairs (0.01% within a step, up to 15.7% across a step change), reduced
motion `stops` - playing halts and the Play button is disabled. Do not combine `-Selector` with a `#fragment`
URL: on a scrolled page that gave blank frames and a false STATIC.

Also checked in a headless Edge: no horizontal page scroll at 360, 390, 768 and 1280 px; the page with
scripts disabled; the page with the print stylesheet. The only request the page makes is for itself.

What no tool checked: whether it looks right. That needs a person.

## If this becomes a kit feature (a later /change)

Today the page is a one-off. Making it part of the kit is a change to the LOCKED design and goes through
`/change`. A proposal would have to pin:

- **The requirement.** Every project gets a generated what / why / how page with a cheat sheet - who
  generates it, when, and where it is written.
- **Where its content comes from.** The project's own documents (its README and guide, or its design doc,
  stories and task map) - named exactly, so the page cannot state something the documents do not.
- **The motion rules.** The page follows the project's `docs/STYLE.md` `## Motion` section; reduced motion
  shows everything complete and still; `dad motion-check` is its check, with the exit code that counts as a
  pass.
- **Who chooses the look.** The look and the motion stay the owner's choice per project. A contract pins
  what must hold (self-contained, accessible, printable), not the feel.
- **What stays out.** No network request, no installed asset, no second server, nothing copied into
  `%USERPROFILE%\.claude\`.

## Refresh 2026-12-16 (against 0.66.2, in progress)

Changed: version stamps; #new now also covers 0.65.0 and 0.66.2 (from CHANGELOG); #basalt status lines
(Hybrid on Basalt and the Qwen4 entry are built); #road rewritten (78 of 82 stories, last full suite
953 passed / 0 failed / 2 skipped, the open human gates); the suite stat is now "more than 930"; cheat sheet
gains `dad spend-log` and `dad change-view` and the run-summary row mentions subagent tokens.
NOT refreshed: #what, #why, #how, #flow diagrams (still the 0.64.3 drawings) and the Basalt measurement
panels (still 2026-12-14). The page stamp stays "Written against: 0.65.0" (the last dated release; T75.3 requires
a dated one) and is restamped at the release. site/PROMPT.md is not kept in the kit root (T75.4); `/site` needs it
briefly, so copy it from templates/_common/site/ for a run and do not commit it.

Ran, 2026-12-16:
- `dad site-check` -> exit 0, all 8 rules PASS.
- `dad motion-check site/index.html -ProjectDir .` -> exit 0, RESULT: MOVING (3 of 3 pairs, 3.5-5.4%),
  reduced motion 0% - stops (Edge 159).
- Headless Edge `--dump-dom` with a probe: scrollWidth equals clientWidth at 477 (the smallest window this
  Edge opens, so 360 and 390 were NOT tested at their own width), 729 and 1241: no page-level overflow.
- Print to PDF worked (548 KB). A no-JS screenshot was NOT captured (the screenshot call wrote no file).
- Not run: a network-request capture and a keyboard-only pass.
What no tool checked: whether it looks right.

## Refresh 2026-12-16 (0.66.2)

- Removed the "Biznatch" catchphrase from the Dr. Fubbs speech bubble and its text alternative (bubble now reads "BASALT, MEASURED").
- Restamped `Written against: 0.66.2`; the suite figure now follows docs/STATUS.md (929 tests, 0 failed, S85 close).
- `dad site-check` -> all rules PASS. `dad motion-check site/index.html -ProjectDir .` -> exit 0, RESULT: MOVING, reduced motion 0% (stops).
- NOT re-run this refresh: the headless width / scripts-off / print / keyboard passes of 2026-12-02 (only one text string and the stamp changed).
- No tool checked whether it looks right; that is the owner's call.

## Refresh 2026-12-17 (against 0.66.3, in progress)

Changed: version stamps (title, meta description, topbar say 0.66.3; the "Written against:" line stays 0.66.2, the last dated release, because T75.3 requires a dated one, so doc-stats keeps its [site] note until the 0.66.3 release); #new heading and source note (0.66.2 is
dated and tagged, 0.66.3 is open); #road rewritten from docs/STATUS.md and `dad doc-stats` (79 of 82 stories,
S79 measured results, S81 moved to done, four stale contract status lines, DESIGN.md 342 KB).
NOT refreshed: #what, #why, #how, #flow, the Basalt measurement panels and the cheat sheet.
The prompt was read straight from templates/_common/site/PROMPT.md; no copy was made in the kit root
(the T75.4 case requires site/PROMPT.md to be absent from it).

Ran, 2026-12-17:
- `dad site-check` -> exit 0, all 8 rules PASS.
- `dad motion-check site/index.html -ProjectDir .` -> exit 0, RESULT: MOVING (3 of 3 pairs), reduced motion 0% - stops (Edge 159).
- Not run: widths 360 / 390 / 768 / 1280, scripts off, print, a network capture and a keyboard pass (this refresh edited text only).
What no tool checked: whether it looks right.

## Refresh 2026-12-17, second pass (0.66.3 released)

Changed: the Basalt section moved to the top as "01 Recently added" and gained two screenshots of pages the
model built (Fishtank, and the PhotoWall upload panel with the owner's photos cropped out); the "Since 0.64.x /
0.65 / 0.66.2" lists were removed and folded into a "What the kit covers today" list under #what; the old
"New since 0.64" section is now "06 The feel gate" (same incident, diagram and four panels); sections renumbered;
the stamp is `Written against: 0.66.3` (dated 2026-12-17).
The two screenshots are JPEGs embedded as base64 in an SVG `<image>` (about 22 KB each). site-check allows a data:
URI and has no rule against `<image>`, but site/PROMPT.md says "no raster image", so this page departs from its own
prompt on purpose, at the owner's request; the template is unchanged.
Ran: `dad site-check` exit 0 (8 PASS); `dad motion-check` MOVING, reduced motion stops; 44 filtered suite cases
(parse, ASCII, line endings, version, site, T75, CHANGELOG, T85.6) 0 failed. Headless Edge screenshots at 1280 and
at a 420 window (Edge clamps small windows, so 360 / 390 were NOT tested at their own width). Not run: a network
capture, a keyboard-only pass, print.
What no tool checked: whether it looks right.

## Refresh 2026-12-18 (against 0.67.0, in progress)

Changed (text only): the version stamps in the title, meta description and top bar now say 0.67.0; the "Written
against:" line stays 0.66.3, the last dated release, because T75.3 requires a dated one (so `dad doc-stats` keeps its
[site] note until the 0.67.0 release). The Basalt panel and status note now record the 2026-12-17 sub-agent
session, the plain-install caveat, the --vision limit and S79 closed (A-); #road gives 80 of 82 stories and
364 of 382 tasks (dad doc-stats, 2026-12-18), S79 as done, the restamp-contract-status proposal as applied (2026-12-18, follow-up recorded), and the
DESIGN size / Versioning note as it now stands.
NOT refreshed: #what, #why, #how, #flow, #feel, the Basalt measurement panels' figures and the cheat sheet.
The prompt was read from templates/_common/site/PROMPT.md; no copy was made in the kit root (T75.4).

Ran, 2026-12-18:
- `dad site-check` -> exit 0, all 8 rules PASS.
- `dad motion-check site/index.html -ProjectDir .` -> exit 0, RESULT: MOVING (3 of 3 pairs), reduced motion 0% - stops (Edge 159).
- Not run: widths 360 / 390 / 768 / 1280, scripts off, print, a network capture and a keyboard pass (text edits only).
What no tool checked: whether it looks right.

## Refresh of 2026-12-18 (second, after S87)
Changed: #road gives 81 of 83 stories and 366 of 384 tasks (dad doc-stats), and a "Done since 0.65.0" panel for S87 (use-model refuses a missing Basalt pack, graded A-; refuse-over-warn still the owner's to confirm). The "Written against:" line stays 0.66.3 (T75.3 needs a dated release).
Ran: `dad site-check` -> exit 0, all 8 rules PASS; `dad motion-check site/index.html -ProjectDir .` -> exit 0, RESULT: MOVING (3 of 3 pairs), reduced motion 0% - stops (Edge 159). Not run: widths, scripts off, print, network, keyboard (text edits only).
Dashboard: `dad doc-stats -UpdateStatus` (Snapshot already current: 81/83, 366/384, next T80.2) and `dad dashboard` (regenerated _site/dash.html).

## Refresh of 2026-12-24 (0.67.0): the new section below the intro, and the agents

On the owner's request: the new-release section moved below the intro (`#new`, now 02) and rolled up to
0.67.0 with a "What it runs on" support table; the 0.66 Basalt part is kept inside it as `#basalt`; a new
`#agents` section (06); the `#what` figures (more than 990 checks, 20 commands, 19 sub-agents) and its Reach
line; `#road` rewritten to the state of 2026-12-24 (83 of 83 stories, 384 of 384 tasks, nothing ready, what
waits for the owner); the footer and the header comment at 0.67.0. Below 520 px, inline `code` now wraps:
the 0.66.3 page already scrolled sideways at 360 and 390 px on one long path, which no earlier check saw
(Edge would not open a window that narrow).

Ran, with the results:

- `dad site-check` -> exit 0, all 8 rules PASS.
- `dad motion-check site/index.html -ProjectDir .` -> exit 0, RESULT: MOVING (3 of 3 pairs, 4.2-5.4%), reduced
  motion 0% - stops (Edge 159). It notes that `docs/STYLE.md` has no `## Motion` section (the kit repo has none).
- Widths: headless Edge loaded the page in iframes 360, 390, 768 and 1280 px wide (a probe page, run with
  `--allow-file-access-from-files --dump-dom`): scrollWidth equals clientWidth at all four after the wrap rule;
  before it, 360 and 390 overflowed (scrollWidth 501).
- The agents panel, by script in the same probe: 19 cards, 19 names, 19 tab lists, 76 tabs; a link to
  `#ag-qa-agent` opens with that card; clicking a name shows its card, puts focus on the card's heading, sets
  `aria-current` and the address; clicking a tab shows its panel; Right / Left wrap, Home / End jump; only the
  selected tab is in the Tab order. No in-page link points at a missing id; no id repeats.
- Network: the page requested no resource (the Resource Timing list was empty).
- Screenshots at 1280 of `#agents` (grade-agent selected) and `#new`: looked at in this session.
- Print: Edge printed the page to PDF (814 KB); the pages were NOT looked at (no PDF renderer on this machine).
- NOT run: a screenshot with scripts off (Edge wrote no file, as on 2026-12-02); the no-JS state of `#agents`
  rests on the CSS (every hiding rule is under `html.js`); a real keyboard-only pass (the keys were sent by
  script); a screen reader.
