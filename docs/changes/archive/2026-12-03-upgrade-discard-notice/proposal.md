# Change: upgrade-discard-notice
Status: APPLIED 2026-12-03 (human)
Design: docs/DESIGN.md
Created: 2026-12-03

## Why
Upgrading gdn1 to 0.64.0 silently deleted a project-local note that sat inside a kit-owned CLAUDE.md section; it was only noticed because the project is in git. The upgrade must say what a refresh discards and keep a copy (S68). The list of kit-owned sections is also brought up to date with the code (Secrets and Hybrid were added after R15 was written).

## What changes

### MODIFIED R15
Base: d33c57e81db9
- [ ] R15: Project upgrade path: `upgrade-project.ps1`/`.cmd` retrofits an EXISTING project to the current
      kit deterministically - adds missing `docs/STATUS.md`/`RECIPES.md`, git safety net if absent, and
      refreshes CLAUDE.md's kit-owned sections (Modes/Design doc/Proven recipes/Secrets/Web / grounding/
      Hybrid/Working agreement) by header-prefix splice while preserving user sections (Stack/Build/test/
      Placeholder/Human-in-loop). Run after kit updates; a stale project CLAUDE.md makes local models improvise.
      Amended 2026-11-24 (human), S50: when the project's CLAUDE.md has no `Human-gate WIP limit` line the
      upgrade adds `- Human-gate WIP limit: 10` (R46a); a line that is already there - a number, or `off` to
      decline - is never changed.
      A refresh never discards a line SILENTLY (S68): before a kit-owned section is replaced, every
      non-blank line of the project's section that is not in the template's section (compared trimmed,
      line endings ignored) is project-local content. The upgrade prints a WARN per such section naming
      it and quoting those lines, says that project rules belong under a heading the kit does not own,
      and writes the full discarded text to `_tmp\upgrade-discarded-<yyyymmdd-hhmmss>.md` (path printed)
      BEFORE the replacement. The replacement itself is unchanged - the kit section wins; nothing is
      merged or kept in place. A project with nothing to discard gets no WARN and no file; a failure to
      write the copy is a WARN, never fatal.

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: R15 (modified)
Stories citing them: S26 (DONE) cites R15, S27 (DONE) cites R15, S50 (DONE) cites R15, S68 (open) cites R15
Tasks citing them: none
DONE work to review: S26, S27, S50
No story covers: none
<!-- change-impact:end -->

## Follow-up
- 2026-12-03 S26: no rework - S26's refusal of a kit checkout is untouched by the amendment; the new notice is S68's.
- 2026-12-03 S27: no rework - S27's line-ending rule still holds; S68 AC5 re-checks it through a discarding run.
