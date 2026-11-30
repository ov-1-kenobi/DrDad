# Change: status-dashboard-page
Status: APPLIED 2026-11-30 (human)
Design: docs/DESIGN.md
Created: 2026-11-30

## Why
`docs/STATUS.md` is accurate but hard for a person to read at a glance, and its history is buried in
markdown diffs. The owner wants every project to show its status as a colored, readable page that every
close regenerates and commits, so the page's own git history is the record of progress (owner, 2026-11-30;
target release 0.64.0).

## What changes

### ADDED R59
- [ ] R59: **Every close regenerates a human-readable status page, and git keeps its history.**
      `dad dashboard [-ProjectDir <dir>]` (`dashboard.ps1` + `dashboard.cmd`, PowerShell only - no Node,
      no Python, no second server) writes ONE self-contained file `_site/dash.html`: inline CSS and at
      most a little inline script, no external URL of any kind (no CDN, font or image fetch), so it opens
      offline from disk. Every figure on it is COMPUTED from the files - the same sources `doc-stats`
      reads (DESIGN `Status:`, STORIES, TASKS, `grades/`, `grades/gates-log.jsonl`, the `doc-stats
      -Findings` lines, git) - and never authored by a model; the one composed part is the narrative of
      `docs/STATUS.md`, shown verbatim under a label that says it is composed, not computed. The page
      shows: the design status; stories and tasks done/total; the next unit; each open story with its
      task progress; the grade per graded story; blockers and the WAITS-FOR-HUMAN / `[human]` items; the
      most recent closes with their commit; the current findings. Color carries state (done / in
      progress / blocked / waiting on the owner) and is never the only carrier - every state also has a
      text label - with a light and a dark palette. Motion is light and CSS-only (for example a progress
      bar that fills on load) and is OFF under `prefers-reduced-motion: reduce`. `close-unit` runs it on
      every close, after the Snapshot step, and the page is committed in the close's own commit; like the
      Snapshot it is never fatal - a failed render prints a WARN and the close goes on. The page is
      DETERMINISTIC: it carries no wall-clock time, only dates and ids taken from the files and the last
      commit, so a re-run of a closed unit leaves the tree clean. `_site/` is tracked, not ignored:
      `new-project` and `upgrade-project` must not add it to `.gitignore`, and the kit repo tracks its
      own `_site/dash.html` the same way. The generator's own text stays ASCII (non-ASCII glyphs on the
      page are written as HTML entities). `dad` with no arguments lists `dashboard`.

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: R59 (added)
Stories citing them: none
Tasks citing them: none
DONE work to review: none
No story covers: R59
<!-- change-impact:end -->
