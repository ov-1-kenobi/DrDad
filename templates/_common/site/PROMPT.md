# site/PROMPT.md - the prompt that builds the what / why / how page

A reusable prompt. It produced `site/index.html` for this kit and is written so it works on any project.
Paste everything under the line into Claude Code at the root of the target project, fill the `{{...}}`
fields first (or delete the ones you do not need), and run it.

Like the page, this file is OUTSIDE the design contract until the proposal `docs/changes/site-page/`
is applied. Keep it ASCII with LF line endings.

---------------------------------------------------------------------------------------------------

# Task: build the project's one-page "what / why / how" site

Create `site/index.html` (plus a short `site/README.md`) for **{{PROJECT NAME}}**: one static, fully
self-contained page that a newcomer opens once to understand the project, and a user keeps open as a
cheat sheet. Hand-written, no build step, no framework.

## 1. Ground it in the project's own documents (do this first)

Read these before writing a word: {{LIST: README, guide/docs, CHANGELOG, CLAUDE.md, design doc, command
or CLI reference}}. They are the truth. The page may only state what they state.

- Every number, command name, version and file name on the page is copied from those files, never from
  memory. Put the version in the `<title>` and the meta description.
- If something is not documented, leave it out or ask me. Do not invent features, benchmarks or quotes.
- Refusal, error and log lines shown on the page are REAL lines printed by the project's own tooling.
  Run the tool, or quote its source, and copy them exactly.
- Add an HTML comment at the top naming the source documents and the version the page was written
  against, and saying that those documents win over the page.

## 2. Content - one section per question, in this order

1. `#what` - what it is in ONE sentence, then the single idea behind it. Who it is for.
2. `#why` - each rule, gate or design decision beside the specific failure it was earned from. Real
   evidence (a log of real refusals, a before/after) beats adjectives.
3. `#how` - one unit of work walked through end to end, as an animated diagram, with a text version.
4. `#flow` - the big picture: a playable layered map of the whole process (see 4).
5. `#new` - what the current release changed, from the CHANGELOG, in plain words.
6. `#road` - what is being worked on and what is waiting, with an "as of <date>" stamp.
7. `#sheet` - the cheat sheet: "I want to ... -> run this", one row per command, grouped by phase, each
   command with a copy button.

Tone: plain, specific, no marketing adjectives ("powerful", "seamless", "revolutionary"). Short
paragraphs. A first-time reader should get the idea in under a minute and the whole page in ten.

## 3. Look (the owner's choice - {{LOOK: e.g. "computer terminal drawn like a vector display, near-black
screen, amber line work, green = pass, red = refused, cyan = schematics, faint scanlines, upper-case
monospace labels" | or point at docs/STYLE.md}})

- If the project has a `docs/STYLE.md`, it is the visual contract: palette, type, tone and branding come
  from it, and the page follows its `## Motion` section.
- Define every colour as a CSS custom property in `:root`. Body text contrast at least 4.5:1.
- System font stack only. No web font, no icon font, no raster image: every graphic is inline SVG
  (`fill:none`, thin strokes, one shared base style) or CSS.
- Sticky top bar with the brand and anchor nav, a skip link, visible `:focus-visible` outlines, `lang`
  set, headings in order, `<section>` landmarks, text alternatives for every diagram (a `<title>` or
  `aria-label`, plus the text list in 4).

## 4. Diagrams and the flow map

- Draw the diagrams once (generate the SVG from a small table of pieces and connections with a throwaway
  script in `_tmp/`, then paste the static markup in; do not ship the generator).
- `#how`: one unit travels the pipeline; a gate scan locks on, then PASS (green) or REFUSED (red).
- `#flow`: layered bands (for example you / commands / agents / scripts and gates / documents / VCS) and
  the steps in play order. Each piece sits in its layer, appears at the first step that uses it and then
  stays dimmed; lines show who starts what, who writes which document, what refuses, what is committed.
  Tag every piece and line with `data-s="<steps that use it>"`.
- Controls: a numbered step strip, Restart, Previous, Play / Pause, Next, "Whole map" and "All steps as
  text". Left / Right / Home / End step when the widget has focus. It starts PAUSED; Play advances every
  5 s and stops at the end; `index.html#flow-play` starts it playing.
- Any exact figure on the page is right from the first frame. Never count numbers up.

## 5. Motion rules (hard)

- The BASE state of every graphic is the finished drawing. Animation is added on top, so that
  reduced motion, no JavaScript and print all show the page complete.
- Apply every CSS animation in ONE block, `@media (prefers-reduced-motion: no-preference)`, and also
  switch it off with a `motion-off` class on `<html>` driven by a visible MOTION on/off button.
  With either off: nothing moves, every diagram is complete, Play is disabled, stepping still works.
- JS only enhances: it types the log, drives the flow map, and adds copy buttons. With JS disabled no
  content is hidden (add the `js` class to `<html>` from a one-line inline script and scope any
  JS-dependent hiding under it).
- Nothing flashes more than 3 times a second. No autoplay sound. No parallax.

## 6. Hard constraints

- ONE file, inline CSS / SVG / JS. No network request of any kind (no CDN, font, analytics, or
  tracking); the only outbound links are plain `<a>` links to the repository and source documents.
- Works from `file://`. No server, no build, no dependency.
- ASCII only (use `-`, `->`, straight quotes; HTML entities for anything else) and LF line endings.
- Responsive: no horizontal page scroll at 360, 390, 768 and 1280 px. Wide tables and diagrams scroll
  inside their own box.
- Print stylesheet: black on white, no glow or scanlines, diagrams drawn complete, cheat sheet in two
  columns.
- Copy buttons use the Clipboard API with a `select()` fallback and announce through an `aria-live`
  region.

## 7. Verify before you call it done

Do not say "done" on the strength of reading your own code. Run it:

1. Open it in a real headless browser at 360, 390, 768 and 1280 px; check for page-level horizontal
   overflow; look at screenshots.
2. Load it with scripts disabled and again with the print stylesheet emulated.
3. Confirm the only network request is the page itself.
4. Check motion: {{if the project has it: `dad motion-check site/index.html -ProjectDir .` - expect
   RESULT: MOVING with motion on and "stops" with reduced motion emulated}}, otherwise capture frames a
   few seconds apart with and without `prefers-reduced-motion` and compare.
5. Grep the page for every version number and command name and confirm each exists in the source docs.
6. Keyboard-only pass: every control reachable, focus visible, flow widget steps with the arrow keys.

Write the commands you ran and their results into `site/README.md`, and state plainly what NO tool
checked: whether it looks right. That is my call, not a check's.

## 8. `site/README.md` (short)

Sections, how to open it (just open the file), the look and motion direction and who chose it, how it was
verified (commands + results + date), and the status line: which documents are the truth and that the
page does not update itself.

## Deliver

Write the files, run section 7, then reply with: what you built, the verification results, anything you
could not verify, and any statement on the page you were unsure the documents support (list them for me
to confirm). Do not commit.
