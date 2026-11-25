# S005 - OpenSpec docs/cli.md (validate, new change, change metadata)

- Title: OpenSpec - CLI reference (docs/cli.md): `openspec validate`, `openspec new change`,
  `openspec archive` option tables
- Publisher: Fission-AI/OpenSpec repository (the project's own documentation)
- URL: https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/docs/cli.md
- Fetched: 2026-11-25
- Published: undated (no date or version line in the file)
- Read at: branch `main` on 2026-11-25 (package version 2.2.0 on main; see S008).
- Capture note: ASCII rendering of three command sections only (the file is a long reference; the
  rest was not read closely). Typographic dashes replaced with `-`. The fetcher strips
  angle-bracket placeholders; `<name>`, `<type>`, `<n>`, `<text>`, `<id>` below are the capturer's
  stand-ins for tokens that arrived empty. Source excerpts are indented four spaces.

## `openspec validate`

    Validate changes and specs for structural issues, and check a change's MODIFIED requirements
    against the main specs they would replace.

    openspec validate [item-name] [options]

    A change with zero spec deltas fails validation unless its `.openspec.yaml` declares
    `skip_specs: true` (for pure refactors, tooling, or docs work ...).

Argument: `item-name` - not required; the specific item to validate (prompts if omitted).

| Option | Description |
|--------|-------------|
| `--all` | Validate all changes and specs |
| `--changes` | Validate all changes |
| `--specs` | Validate all specs |
| `--archived` | Validate that archived changes have all tasks completed (for pre-commit linting) |
| `--type <type>` | Specify type when name is ambiguous: `change` or `spec` |
| `--strict` | Enable strict validation mode |
| `--json` | Output as JSON |
| `--concurrency <n>` | Max parallel validations (default: 6, or `OPENSPEC_CONCURRENCY` env) |
| `--no-interactive` | Disable prompts |

The page says `--archived` is its own scope: it does not validate spec deltas (already applied at
archive time); it verifies that every change under `changes/archive/` has all of its `tasks.md`
checkboxes ticked, exiting non-zero if any are unchecked.

Examples from the page:

    openspec validate add-dark-mode
    openspec validate --changes
    openspec validate --all --json
    openspec validate --all --strict --concurrency 12
    openspec validate --archived

The page does not define what `--strict` changes beyond "Enable strict validation mode"; S004 (the
validator source) shows it makes any WARNING fail the report.

## `openspec new change`

    Create a change directory and optional checked-in metadata in the resolved OpenSpec root.

    openspec new change <name> [options]

    Change names must use lowercase kebab-case: lowercase letters, numbers, and single hyphens.
    They cannot contain spaces, underscores, uppercase letters, consecutive hyphens, or
    leading/trailing hyphens. A leading number is allowed, so you can prefix names to order or
    tier changes, for example `100-add-feature` or `00001-add-auth`.

| Option | Description |
|--------|-------------|
| `--description <text>` | Description to add to `README.md` |
| `--goal <text>` | Optional goal metadata to store with the change |
| `--schema <name>` | Workflow schema to use |
| `--store <id>` | Store id to use as the OpenSpec root |
| `--json` | Output JSON |

Example: `openspec new change add-billing-api`

The page describes these as commands that "support the artifact-driven OPSX workflow".

## Change metadata file `.openspec.yaml` (as it appears in the archive section)

    # openspec/changes/retire-legacy/.openspec.yaml
    schema: spec-driven
    retire_capabilities: true

    # openspec/changes/add-dark-mode/.openspec.yaml
    schema: spec-driven
    x-tracker: SB-5497
    x-jiraKey: ABC-1

Keys named on the page: `schema`, `skip_specs`, `retire_capabilities`, and user-owned top-level
keys starting with a lowercase `x-` (never read, written or reported by OpenSpec; any other
unrecognized top-level key is reported as having no effect).

## `openspec archive` (options only; the merge behaviour belongs to the follow-up question)

    openspec archive [change-name] [options]

| Option | Description |
|--------|-------------|
| `-y, --yes` | Skip confirmation prompts |
| `--skip-specs` | Skip spec updates for one archive run. A change that permanently has no spec deltas should declare `skip_specs: true` in its `.openspec.yaml` instead |
| `--no-validate` | Skip validation (requires confirmation). Also disables capability retirement |

The page's "What it does" list: validates the change (unless `--no-validate`); prompts for
confirmation (unless `--yes`); claims the archive destination before changing any main spec;
validates and merges the active delta specs into `openspec/specs/`; moves the change folder to
`openspec/changes/archive/YYYY-MM-DD-<name>/`; restores the specs and leaves or returns the change
at its active path if a spec mutation or the final move fails.
