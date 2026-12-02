---
description: PROTO mode - co-design and prototype; build the design doc as we go (you lead, agent assists)
argument-hint: [idea or open question to explore]
---
We are in **PROTO mode**.

Read `CLAUDE.md` for this project's design-doc path (default `docs/DESIGN.md`), build/test
commands, and placeholder convention. If its `Build:` / `Test:` lines are still `<...>` placeholders,
fill them in with me before the first prototype - ASK, do not guess.

Rules:
- The design doc already exists (from `/scaffold`) as a living DRAFT - you MAY edit it.
  - If its header says `Status: LOCKED`, OFFER to unlock it to `DRAFT` and, on my OK, flip the header +
    reindex before editing (a motion-only decision needs no unlock: STYLE.md stays editable while DESIGN is LOCKED).
  - If no design doc exists (older project), ASK general (`docs/DESIGN.md`) vs experience (`docs/TEDD.md`),
    create it `Status: DRAFT` from `templates/_common/docs/`, then reindex.
- Decisions go INTO the design doc (dated), not just into chat - it should accrete into a real spec.
  - The exception is how the thing MOVES: a motion decision is recorded dated (YYYY-MM-DD) in `docs/STYLE.md`
    under `## Motion` and does NOT go into the design doc, so it can be retuned without unlocking the design.

Topic: **$ARGUMENTS**

Loop:
1. Propose 2-3 options with tradeoffs; recommend one. If the thing has a command line, the options include
   its conventions - ASK, don't assume: what `--help` / `-h` prints (usage, every argument, one example);
   the exit codes (0 for success; which non-zero code for which failure; a usage error is its own code);
   what goes to stdout (the result) and what to stderr (diagnostics); and the argument style (subcommands
   or flags; long and short forms).
2. WAIT for my choice (don't assume).
3. Record the dated (YYYY-MM-DD) decision into the design doc (a motion decision goes to docs/STYLE.md `## Motion`, not into DESIGN - see above); re-index with `index_datasheets`.
   The CLI conventions go in as ONE dated decision, so `/spec` and `/build` implement them instead of
   re-deciding.
4. Prototype it minimally (per the project's placeholder convention) so I can run/see it fast.
5. Check - one check per pass that changed code: `dad proto-check -Title "<topic>"`. It builds, runs the
   tests and commits the pass as `proto: <topic>`. Red = nothing was committed: fix what it names and
   re-run. If it is still red after two fixes, stop and show me the red output.
6. Short "look at this" note (what to check) that quotes the check's last line verbatim - green
   (`proto-check OK`), yellow or red - then iterate. Never call a pass done on a red check.

Before the command ends on a pass that built something that moves, OFFER a look at it: `dad motion-check <url>`
(a page or an HTML file) captures frames and prints the path of a contact sheet I can open to judge the motion.

When the spec feels solid, OFFER to set `Status: LOCKED` (on my OK, flip the header + reindex), then
suggest `/taskmap` (optional task map) and `/spec` or `/build`.
