# S009 - OpenSpec docs/migration-guide.md ("Migrating to OPSX": legacy workflow to the artifact-based one)

- Title: OpenSpec - Migrating to OPSX (docs/migration-guide.md)
- Publisher: Fission-AI/OpenSpec repository (the project's own documentation)
- URL: https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/docs/migration-guide.md
- Fetched: 2026-11-25
- Published: undated (no date or version line in the file). It describes the transition that
  shipped as 1.0.0 (released 2026-01-26, see S008) and still uses the 1.x `/opsx:*` command names;
  2.0.0 replaced those command files with skills of the same content (S008).
- Read at: branch `main` on 2026-11-25 (package version 2.2.0 on main).
- Capture note: ASCII rendering of the parts that say what changed between the legacy flow and
  OPSX and what happened to existing changes. Box diagrams redrawn or summarized; typographic
  dashes and arrows replaced. Source excerpts are indented four spaces. The config.yaml tutorial
  and troubleshooting sections are summarized only.

## What's Changing (source table, ASCII)

| Aspect | Legacy | OPSX |
|--------|--------|------|
| Commands | `/openspec:proposal`, `/openspec:apply`, `/openspec:archive` | Default: `/opsx:propose`, `/opsx:explore`, `/opsx:apply`, `/opsx:update`, `/opsx:sync`, `/opsx:archive` (expanded workflow commands optional) |
| Workflow | Create all artifacts at once | Create incrementally or all at once - your choice |
| Going back | Awkward phase gates | Natural - update any artifact anytime |
| Customization | Fixed structure | Schema-driven, fully hackable |
| Configuration | `CLAUDE.md` with markers + `project.md` | Clean config in `openspec/config.yaml` |

## Your Existing Work Is Safe (source text)

    - Active changes in `openspec/changes/` - Completely preserved. You can continue them with
      OPSX commands.
    - Archived changes - Untouched. Your history remains intact.
    - Main specs in `openspec/specs/` - Untouched. These are your source of truth.
    - Your content in CLAUDE.md, AGENTS.md, etc. - Preserved. Only the OpenSpec marker blocks are
      removed; everything you wrote stays.

Under "Continuing Existing Changes" the page says an active change from the legacy workflow can be
continued with `/opsx:apply <change>` ("OPSX reads the existing artifacts and continues from where
you left off") and extended with `/opsx:continue <change>`.

## What Gets Removed

| What | Why |
|------|-----|
| Legacy slash command directories/files | Replaced by the new skills system |
| `openspec/AGENTS.md` | Obsolete workflow trigger |
| OpenSpec markers in `CLAUDE.md`, `AGENTS.md`, etc. | No longer needed |

`openspec/project.md` is NOT deleted automatically; its useful content is to be moved by hand into
`openspec/config.yaml`.

## Command Mapping from Legacy (source table)

| Legacy | OPSX Equivalent |
|--------|-----------------|
| `/openspec:proposal` | `/opsx:propose` (default) or `/opsx:new` then `/opsx:ff` (expanded) |
| `/openspec:apply` | `/opsx:apply` |
| `/openspec:archive` | `/opsx:archive` |

Default (`core` profile) commands: `/opsx:propose` (create a change and generate planning artifacts
in one step), `/opsx:explore`, `/opsx:apply`, `/opsx:update`, `/opsx:sync` (merge delta specs into
main specs), `/opsx:archive`. Expanded: `/opsx:new`, `/opsx:continue`, `/opsx:ff`, `/opsx:verify`,
`/opsx:bulk-archive`, `/opsx:onboard`.

## From Phase-Locked to Fluid (summary)

Legacy: PLANNING PHASE -> IMPLEMENTING PHASE -> ARCHIVING PHASE, with phase gates. OPSX: "actions,
not phases" - new, continue, apply, archive in any order. Artifacts form a dependency graph
(proposal is the root; specs and design each require proposal; tasks requires specs and design);
"Dependencies are enablers, not gates".

## Skills vs Commands (source trees, redrawn)

    Legacy:
    .claude/commands/openspec/
      proposal.md
      apply.md
      archive.md

    OPSX:
    .claude/skills/
      openspec-explore/SKILL.md
      openspec-new-change/SKILL.md
      openspec-continue-change/SKILL.md
      openspec-apply-change/SKILL.md
      ...

## Config and schema resolution

`openspec/config.yaml`: `schema: spec-driven` (required: default schema for new changes),
`context:` (optional, injected into all artifact instructions), `rules:` keyed by artifact id
(`proposal`, `specs`, `design`, `tasks`).

Schema resolution order (source text):

    1. CLI flag: `--schema <name>` (highest priority)
    2. Change metadata: `.openspec.yaml` in the change directory
    3. Project config: `openspec/config.yaml`
    4. Default: `spec-driven`

(`<name>` and `<change>` are the capturer's stand-ins for placeholders the fetcher stripped.)

## Files After Migration (source tree, redrawn)

    project/
      openspec/
        specs/                    # Unchanged
        changes/                  # Unchanged
          archive/                # Unchanged
        config.yaml               # NEW: Project configuration
      .claude/
        skills/                   # NEW: OPSX skills
