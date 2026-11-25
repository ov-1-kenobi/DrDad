# S012 - OpenSpec's own specs for archiving and syncing (cli-archive, specs-sync-skill, opsx-archive-skill)

- Title: CLI Archive Command Specification (openspec/specs/cli-archive/spec.md), with the two skill
  specs kept beside it in the project's own `openspec/specs/` tree
- Publisher: Fission-AI/OpenSpec repository (the project's normative specs about itself)
- URL: https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/openspec/specs/cli-archive/spec.md
- Sibling pages folded into this capture (read 2026-11-25, branch main):
  - https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/openspec/specs/specs-sync-skill/spec.md
  - https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/openspec/specs/opsx-archive-skill/spec.md
  - https://api.github.com/repos/Fission-AI/OpenSpec/contents/openspec/specs
    (directory listing only, used to find the spec names; no file content)
- Fetched: 2026-11-25
- Published: undated (no date or version line in any of the three files)
- Read at: branch `main` on 2026-11-25 (package version 2.2.0 on main; see S008).
- Capture note: ASCII rendering of the requirements that bear on archive and sync. Source excerpts
  are indented four spaces. The typographic arrow the source prints for RENAMED is written `->`.
  The fetcher strips angle-bracket placeholders: `<change-name>`, `<name>` and
  `<capability-path>` below are the capturer's stand-ins for tokens that arrived empty. Lines
  marked "Observation" are the capturer's.

## Directory listing: spec folders whose names concern archive, sync or apply

    cli-archive, cli-archive-instructions, opsx-apply-skill, opsx-archive-skill,
    opsx-bulk-archive-skill, opsx-verify-skill, specs-sync-skill, openspec-conventions

Not read in this pass: cli-archive-instructions, opsx-apply-skill, opsx-bulk-archive-skill,
opsx-verify-skill. There is no folder named cli-sync or cli-apply in the listing.

## cli-archive/spec.md

### Purpose and syntax (source text)

    The archive command moves completed changes from the active changes directory to the archive
    folder with date-based naming, following OpenSpec conventions.

    openspec archive [change-name] [--yes|-y]

    Options:
    - `--yes`, `-y`: Skip confirmation prompts (for automation)

### Requirement: Change Selection

Interactive list when no name is given (excluding archive/); direct use when a name is given,
validated to exist. When no name is given and the prompt cannot be answered: report that a change
name is required, suggest a rerun naming the change with `--yes`, and "exit with a non-zero status
code rather than reporting success for a run that archived nothing".

### Requirement: Task Completion Check

    The command SHALL verify task completion status before archiving to prevent premature archival.

- Incomplete tasks (marked `- [ ]`): display them, "prompt for confirmation to continue", "default
  to \"No\" for safety".
- All tasks complete OR no tasks.md exists: proceed without prompting.

### Requirement: Archive Process (source text of the step list)

    1. Create archive/ directory if it doesn't exist
    2. Generate target name as `YYYY-MM-DD-[change-name]` using current date, keeping the name
       as-is when it already starts with a `YYYY-MM-DD-` prefix
    3. Claim the target and verify that it does not already exist
    4. Prepare and validate spec updates from the active change's delta specs
    5. Apply the spec updates as a rollback-capable transaction
    6. Move the entire change directory to the archive location
    7. If a spec mutation or final move fails before a complete archive is secured, restore the
       spec transaction and leave or return the change at its active path
    8. If a verified fallback copy completes but staged-source cleanup fails, retain the complete
       archive and committed spec state for recovery instead of risking the only complete copy

- Archive already exists: "fail with error message", "do not overwrite existing archive".
- Successful archive: "display success message with archived name and list of updated specs".
- The run removes the temporary claim it created, and never removes a claim whose path identity or
  contents changed.

### Requirement: Spec Update Process

    After claiming the archive destination, the command SHALL apply delta changes to main specs to
    reflect the deployed reality, then move the change to its archive destination. It SHALL
    restore the spec transaction when a mutation or final move fails before a complete archive is
    secured.

Scenarios:

- Applying delta changes: "parse and apply delta changes as defined in openspec-conventions" and
  "validate all operations before applying".
- Validating: "if validation fails, show specific errors and abort".
- Conflict detection: "WHEN applying deltas would create duplicate requirement headers THEN abort
  with error message showing the conflict AND suggest manual resolution".
- Duplicate requirement already in the main spec: "reject the structurally ambiguous main spec
  before applying any delta" and "preserve the main spec and active change unchanged".
- New main spec inherits the delta's `## Purpose` body ("trimmed but otherwise verbatim"); without
  one, "write the TBD placeholder Purpose naming the change to update after archive"; a Purpose
  that would leave the spec unreadable is replaced by the placeholder with a warning and the
  archive completes; a short Purpose is carried with a warning; a delta Purpose for a capability
  that already has a main spec leaves the existing Purpose untouched.

### Requirement: Capability Retirement

    A delta whose REMOVED entries cover every requirement a capability has SHALL retire that
    capability instead of writing a main spec with no requirements, which can never pass
    validation.

Conditions as scenarios: the rebuilt spec's sole validation error is that it has no requirements;
validation was not skipped ("retire nothing, because no verdict was produced to justify a
deletion"); the change declares `retire_capabilities: true`; at least one requirement was removed
by this run; no line the merge cannot name remains. The deletion happens "only after every spec
write has succeeded", and the retirement is recorded in the archive warnings with a Git recovery
command "only when the spec lived in the caller's checkout".

### Requirement: Confirmation Behavior, and Requirement: Non-blocking confirmation

The file carries BOTH of these:

- Confirmation Behavior, scenario "User declines confirmation": "abort the entire archive
  operation", display "Archive cancelled. No changes were made.", "exit with non-zero status code".
  Scenario "Handling confirmation response": default to "Yes"; skip confirmation with `--yes`/`-y`.
  The prompt format it shows lists "NEW specs to be created" and "EXISTING specs to be updated"
  and ends "Proceed with spec updates? (Y/n)".
- Non-blocking confirmation: "The archive operation SHALL proceed when the user declines spec
  updates instead of cancelling the entire operation." Scenario: "skip spec updates", "continue
  with the archive operation", "display a success message indicating specs were not updated".

Observation: these two requirements contradict each other. The code (S011) follows the second:
declining prints "Skipping spec updates. Proceeding with archive."

### Requirement: Skip Specs Option

    The archive command SHALL support a `--skip-specs` flag that skips all spec update operations
    and proceeds directly to archiving.

"skip spec discovery and update confirmation", "display a message indicating specs were skipped".

### Requirement: Display Output (source example, arrow written `->`)

    Applying changes to specs/user-auth/spec.md:
      + 2 added
      ~ 3 modified
      - 1 removed
      -> 1 renamed

### Requirement: Archive Validation

- Pre-archive validation: "validate the change structure first", "only proceed if validation
  passes", "show validation errors if it fails".
- Proposal warnings stay proposal-level and non-blocking; a requirement removed by a REMOVED delta
  "SHALL NOT be reported as missing a scenario".
- Force archive: `openspec archive change-name --no-validate` - "skip validation (unsafe mode)",
  "show warning about skipping validation".

### Requirement: Archive incomplete-task gate SHALL use the tracked-tasks artifact glob

The gate reads task progress through the schema's tracked-tasks artifact (the artifact whose
`generates` equals the schema's `apply.tracks` value, else the artifact with id `tasks`), counting
checkboxes across every matched file; it falls back to a single top-level `tasks.md` when the
schema cannot be resolved. Stated reason: a change whose tasks live in nested files was "read as
having zero tasks, no incomplete work, and is allowed to archive while unfinished".

### Requirement: Local Archive Date

    The archive command SHALL derive the `YYYY-MM-DD` prefix of a new archive target from the
    calendar date in the effective local time zone of the Node.js process executing the CLI.

Example scenario: local zone Asia/Shanghai, instant 2026-07-14T16:30:00.000Z, change `add-auth`
-> the target name begins `2026-07-15-add-auth`.

### "Why These Decisions" (source text, trimmed)

    Date prefixing: Maintains chronological order and prevents naming conflicts; a name that
      already carries a date prefix keeps it, so archived names never stack dates
    No overwrite: Preserves historical archives and prevents data loss
    Claim-first transaction: The destination is claimed before main specs are mutated, spec
      changes are rollback-protected, and the active change is moved only after the spec
      transaction succeeds

Observation: the syntax block at the top of this spec lists only `--yes`; `--skip-specs` and
`--no-validate` appear lower down as requirements. S005 (docs/cli.md) lists all three.

## specs-sync-skill/spec.md (the agent skill that merges deltas WITHOUT archiving)

    The system SHALL provide an `/opsx:sync` skill that syncs delta specs from a change to the
    main specs.

- The agent reads delta specs from `openspec/changes/<name>/specs/`, reads the corresponding main
  specs, and "reconciles main specs to match what the deltas describe".
- Idempotent: running it several times on one change gives the same result; "no duplicate
  requirements are created".

Requirement "Delta Reconciliation Logic" - one scenario per operation:

- ADDED, requirement absent: add it.
- ADDED, requirement with the same name already present: "update the existing requirement to match
  the delta version".
- MODIFIED, requirement present: "replace the requirement in main spec with the delta version".
- REMOVED, requirement present: remove it.
- REMOVED that leaves no requirement: delete the capability's `spec.md` only when every other line
  is accounted for, the spec was not already empty, the change declares
  `retire_capabilities: true`, and the file resolves inside the real specs root; otherwise "do not
  modify the main spec and stop the sync for that capability" and "never write or leave an empty
  `## Requirements` section".
- RENAMED, FROM present: rename to the TO name.
- New capability (delta has ADDED and no MODIFIED or RENAMED): create the main spec, copying the
  delta's `## Purpose` when it has one, "matching what `openspec archive` does".
- MODIFIED or RENAMED against a capability with no main spec: "stop the sync for that capability
  and report that only ADDED requirements are allowed for a new spec"; "never invent the missing
  requirement"; skip REMOVED with a warning.
- Merged main spec keeps one `## Requirements` section and no delta operation headers.

Output: counts of requirements added / modified / removed / renamed per capability; when nothing
differs, "Specs already in sync - no changes needed".

Observation: this spec has NO scenario for a MODIFIED or REMOVED whose requirement is missing from
an existing main spec, none for a RENAMED whose FROM is missing, and none for two changes touching
one requirement.

## opsx-archive-skill/spec.md (the agent skill that archives)

    The system SHALL provide an `/opsx:archive` skill that archives completed changes in the
    experimental workflow.

- Artifact completion check: artifacts not `done` produce a warning and a confirmation prompt;
  "proceed if user confirms".
- Task completion check: from `totalTasks` / `completedTasks` in `openspec list --json`; incomplete
  tasks produce a warning and a confirmation prompt; if the lookup fails, "report the lookup
  problem and stop before syncing or archiving" and "do not treat the missing progress as zero
  tasks".
- Spec Sync Prompt: when delta specs exist, prompt ("This change has delta specs. Would you like
  to sync them to main specs before archiving?"); on yes, "execute `/opsx:sync` logic inline and
  wait for it to complete", then verify EVERY capability that has a delta (ADDED present, MODIFIED
  carrying the named changes, REMOVED absent, RENAMED under the new name and absent under the
  old); "stop without archiving if the sync fails or any capability does not verify"; "archive
  only after verification passes, or when the user explicitly chose to archive without syncing or
  to archive already-synced specs".
- A sync-blocked capability (MODIFIED/RENAMED against a missing main spec, or nothing to put in a
  missing spec) leaves only two choices: "Archive without syncing" and "Cancel".
- Archive Process: create `archive/` if needed; target name `YYYY-MM-DD-<name>` from the current
  date, kept as-is when the name already has a date prefix; "move entire change directory to
  archive location"; "preserve `.openspec.yaml` file in archived change".
- Archive already exists: "fail with error message before writing any main spec"; suggest renaming.
- The skill also loads optional project context and guidance through
  `openspec instructions archive --change "<name>" --json`; a failed lookup never blocks.
