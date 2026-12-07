# Change: site-page
Status: APPLIED 2026-12-06 (human)
Design: docs/DESIGN.md
Created: 2026-12-06

## Why
`site/index.html` (a one-page what / why / how with a playable flow map and a cheat sheet) was written by hand for this kit and sits OUTSIDE the design contract (`site/README.md`): no requirement, story or task, and nothing reads it. The owner wants the same page available to every project the kit builds, and the prompt that produced it is already reusable (`site/PROMPT.md`). This proposal carries the requirement only; who runs it, when, and where the output lands are decisions for `/design` (see the open decisions in R62).

## What changes

### ADDED R62
- [ ] R62: **A project can generate a self-contained what / why / how page from its own documents.**
      A kit command (name to be decided in `/design`; working title `/site`) runs the page prompt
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
      OPEN, to be decided in `/design` before any build: (a) the command name and whether it is a
      skill or a `dad` verb; (b) whether the prompt is a template file the command reads or text
      embedded in the command; (c) whether the page is regenerated on release (`close-unit`) or only on
      request; (d) whether a suite case pins the page's invariants (ASCII, no `http` requests, the
      reduced-motion block) and how.

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: R62 (added)
Stories citing them: none
Tasks citing them: none
DONE work to review: none
No story covers: R62
<!-- change-impact:end -->
