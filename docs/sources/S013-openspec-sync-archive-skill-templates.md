# S013 - OpenSpec shipped skill instructions for sync, archive and bulk archive (package 2.2.0)

- Title: @fission-ai/openspec 2.2.0 - dist/core/templates/workflows/sync-specs.js (skill
  `openspec-sync-specs`), archive-change.js (skill `openspec-archive-change`) and
  bulk-archive-change.js (skill `openspec-bulk-archive-change`)
- Publisher: Fission-AI/OpenSpec, as published in the npm package (these strings are the
  instructions the tool installs for the AI agent)
- URL: https://app.unpkg.com/@fission-ai/openspec@2.2.0/files/dist/core/templates/workflows/sync-specs.js
- Sibling pages folded into this capture (read 2026-11-25):
  - https://app.unpkg.com/@fission-ai/openspec@2.2.0/files/dist/core/templates/workflows/archive-change.js
  - https://app.unpkg.com/@fission-ai/openspec@2.2.0/files/dist/core/templates/workflows/bulk-archive-change.js
  - https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/docs/commands.md
    (the user documentation of `/opsx:apply`, `/opsx:sync`, `/opsx:archive`, `/opsx:bulk-archive`)
  - https://api.github.com/repos/Fission-AI/OpenSpec/contents/src/core/templates/workflows
    (directory listing only, used to find the template names)
  - https://app.unpkg.com/@fission-ai/openspec@2.2.0/files/dist/commands and
    https://app.unpkg.com/@fission-ai/openspec@2.2.0/files/dist/commands/workflow
    (directory listings only, used to look for a CLI sync command)
- Fetched: 2026-11-25
- Published: 2026-11-24. Basis: the files carry NO date; they are files of package version 2.2.0
  (the version is in the URL), and the GitHub release record for v2.2.0 gives 2026-11-24 (S008).
  The npm publish timestamp itself was not read. docs/commands.md is undated.
- Why the package and not the repository: the raw repository route drops angle-bracket
  placeholders and cuts files at HTML-looking text; the package file browser returned these
  templates whole, placeholders included. The TypeScript sources of the same templates on `main`
  (`src/core/templates/workflows/sync-specs.ts`, `archive-change.ts`, `bulk-archive-change.ts`)
  were NOT read, so a difference between `main` and 2.2.0 would not show here.
- Capture note: ASCII rendering. Source excerpts are indented four spaces, with the template's
  escaped backticks written as plain backticks. Typographic dashes and arrows are written `-` and
  `->`; check marks are omitted. Each file holds the same instructions twice (a skill template and
  a legacy command template); the skill template was read. Lines marked "Observation" are the
  capturer's.

## Template names in src/core/templates/workflows (directory listing)

    apply-change.ts, archive-change.ts, bulk-archive-change.ts, continue-change.ts, explore.ts,
    feedback.ts, ff-change.ts, new-change.ts, onboard.ts, project-root.ts, propose.ts, router.ts,
    store-selection.ts, sync-specs.ts, update-change.ts, verify-change.ts

## Skill `openspec-sync-specs` (sync-specs.js)

Description (source text):

    Sync delta specs from an OpenSpec change to main specs. Use when the user wants to update main
    specs with changes from a delta spec, without archiving the change. Also use when the user
    says "openspec sync" or "opsx sync".

Opening of the instructions (source text):

    Sync delta specs from a change to main specs.

    This is an **agent-driven** operation - you will read delta specs and directly edit main specs
    to apply the changes. This allows intelligent merging (e.g., adding a scenario without copying
    the entire requirement).

Steps, summarized:

1. Select the change (given name, inferred, the only active one, or ask).
2. `openspec status --change "<name>" --json`; main specs live under
   `<planningHome.root>/openspec/specs/`.
3. Delta spec paths come ONLY from `artifactPaths.specs.existingOutputPaths` in that JSON. A caller
   may narrow the set to named paths; the skill must never widen it back.
4. Before the first write, fetch the project's spec-writing rules once
   (`openspec instructions specs --change "<name>" --json`); a failed lookup stops the sync
   "before writing any main spec".
   Then, per capability (source text of the merge rules):

        b. Read the main spec ... (may not exist yet)
           If it does not exist yet (a new capability), match what `openspec archive` does:
           only ADDED requirements may be applied - step d creates the spec from them.
           MODIFIED and RENAMED have no requirement to act on, so stop the sync for that
           capability and report that its main spec does not exist and only ADDED is allowed
           for a new spec; never invent the missing requirement. REMOVED has nothing to
           remove - skip it and warn.

        c. Apply changes intelligently:

           ADDED Requirements:
           - If requirement doesn't exist in main spec -> add it
           - If requirement already exists -> update it to match (treat as implicit MODIFIED)

           MODIFIED Requirements:
           - Find the requirement in main spec
           - Apply the changes - this can be:
             - Adding new scenarios the main spec does not have yet
             - Modifying existing scenarios
             - Changing the requirement description
           - Preserve scenarios/content not mentioned in the delta

           REMOVED Requirements:
           - Remove the entire requirement block from main spec
           - Retiring the capability. Delete the whole `spec.md` ... only when ALL of these hold
             (six conditions, including `retire_capabilities: true` in the change's
             `.openspec.yaml`) ... Never write or leave an empty `## Requirements` section.

           RENAMED Requirements:
           - Find the FROM requirement, rename to TO

           `## Purpose` in the delta:
           - The main spec already has one and it is authoritative - leave it alone

        d. Create new main spec if capability doesn't exist yet: only when the delta has ADDED
           requirements ... copy the delta's `## Purpose` body verbatim when it has one ... only
           write a brief TBD placeholder when it does not

5. Run `openspec validate --specs`; "If validation fails, report the problems and do not claim the
   sync succeeded."
6. Summarize what changed per capability.

"Key Principle: Intelligent Merging" (source text):

    Unlike programmatic merging, you merge rather than overwrite:
    - A MODIFIED block carries the whole requirement - body plus every scenario that survives the
      change. `openspec validate` and `openspec archive` both reject one that drops a scenario the
      main spec still has.
    - Keep anything the delta does not mention, in the main spec's existing order
    - Use your judgment to merge changes sensibly

Success output ends (source text): "Main specs are now updated. The change remains active -
archive when implementation is complete."

Guardrails (source text, selected):

    - Read both delta and main specs before making changes
    - Preserve existing content not mentioned in delta
    - Never copy a delta file into a main spec as-is ...
    - If something is unclear, ask for clarification
    - The operation should be idempotent - running twice should give same result

Observations:

- The skill never tells the agent to run `openspec archive` or any merge command; the agent edits
  the main spec files itself. The only CLI gate after the edit is `openspec validate --specs`.
- The instructions say two things about a MODIFIED block: that it "carries the whole requirement"
  (and that the CLI rejects one that drops a scenario), AND that the agent should "Preserve
  scenarios/content not mentioned in the delta" and can add "a scenario without copying the entire
  requirement". An agent following the second sentence merges a partial MODIFIED instead of
  refusing it.
- ADDED-already-exists is treated here as an implicit MODIFIED ("update it to match"); the CLI
  merge (S010) refuses the same case when the content differs.
- The instructions name no step for a MODIFIED, REMOVED or RENAMED-FROM requirement that is absent
  from an EXISTING main spec, beyond "If something is unclear, ask for clarification".
- Nothing instructs the agent to record in the main spec which change altered a requirement.

## Skill `openspec-archive-change` (archive-change.js)

Description (source text): "Archive a completed OpenSpec change in the experimental workflow. Use
when the user wants to finalize and archive a change after implementation is complete."

Steps, summarized, with the source's own wording where it states a rule:

1. Select the change; optionally load project context
   (`openspec instructions archive --change "<name>" --json`; a failure here never blocks).
2. Artifact completion from `openspec status --change "<name>" --json`: artifacts neither `done`
   nor `skipped` -> warn, "Ask the user to confirm they want to proceed", "Proceed if user
   confirms".
3. Task completion from `openspec list --json` (`totalTasks`, `completedTasks`): incomplete tasks
   -> warn and ask for confirmation. If the lookup fails or is inconsistent, "report the problem
   and stop before syncing or archiving". "The CLI counts only `x`/`X` checkbox markers as
   complete".
4. Assess delta spec sync state:
   - Compute the target name first ("use the change name as-is when it already starts with a
     `YYYY-MM-DD-` prefix; otherwise prepend the current date as `YYYY-MM-DD-<change-name>`.
     Never stack a second date"). If `<planningHome.changesDir>/archive/<target-name>` already
     exists, "stop before writing any main spec".
   - Compare each delta with its main spec and decide what would be applied.
   - Prompt options (source text):

         - If any capability is sync-blocked: explain why and offer only "Archive without
           syncing", "Cancel"
         - Otherwise, if changes needed: "Sync now (recommended)", "Archive without syncing"
         - Otherwise, if already synced: "Archive now", "Sync anyway", "Cancel"

   - On a sync choice: run the `openspec-sync-specs` workflow inline (or do the same merge inline
     when that skill is not installed) and WAIT for it; never in the background ("step 5 would
     move `changeRoot` out from under a sync that is still reading it, leaving the change archived
     and the main specs never updated").
   - "If the sync reports any stop or blocking condition, treat the sync as failed. Stop the
     archive immediately."
   - After the sync, verify structure (no delta-style headers left in a main spec; an existing
     `## Purpose` untouched) and re-run the comparison for EVERY capability with a delta: ADDED
     present; "MODIFIED requirements carrying the scenario and description changes named in the
     delta, with their other scenarios intact"; REMOVED gone; RENAMED under the new name and
     absent under the old. "If the sync failed, or any capability does not match, report what
     differs and stop - do not archive."
5. Perform the archive (source text):

        mkdir -p "<planningHome.changesDir>/archive"
        mv "<changeRoot>" "<planningHome.changesDir>/archive/<target-name>"

   with one more existence check immediately before the move.
6. Summary: change name, schema, archive location, whether specs were synced, warnings.

Guardrails (source text, selected):

    - Don't block archive on warnings - just inform and confirm
    - Preserve .openspec.yaml when moving to archive (it moves with the directory)
    - Never archive while a spec sync is still in flight - run the sync inline and verify the
      main specs before moving `changeRoot`

Observations:

- This skill does not call `openspec archive`. Its merge is the agent-driven sync above and its
  move is a shell `mv`. So the transactional guarantees of the CLI command (S011: preview build,
  rebuilt-spec validation before any write, snapshots, rollback, lock file) are not what a skill
  run provides; a skill run that fails after the sync leaves the main specs already edited and
  the change still active ("Nothing has moved, so the user can fix the mismatch or re-run the
  sync").
- "Archive without syncing" is always offered, so a change can be archived with its deltas never
  merged.

## Skill `openspec-bulk-archive-change` (bulk-archive-change.js) - the only cross-change conflict check found

Description (source text): "Archive multiple completed OpenSpec changes at once. Use when
archiving several parallel changes."

Step 4, "Detect spec conflicts" (source text):

    Build a map keyed by `<capability-path>`, the exact path relative to `specs/`:

        identity/user-auth -> [change-a, change-b]  <- CONFLICT (2+ changes)
        billing/user-auth  -> [change-c]            <- OK (different full path)

    A conflict exists when 2+ selected changes have delta specs for the exact same
    `<capability-path>`.

Step 5, "Resolve conflicts agentically" (source text):

    c. Determine resolution:
       - If only one change is actually implemented -> sync that one's specs
       - If both implemented -> apply in chronological order (older first, newer overwrites)
       - If neither implemented -> skip spec sync, warn user

Other rules: every archive target is checked before the first main-spec write ("a collision found
after sync would leave main specs rewritten for an archive that never happened"); one confirmation
for the whole batch; a change whose sync fails is recorded as Failed and left in place while the
batch continues; the target name is computed once ("a batch that runs past midnight would check
one date in step 3 and move to another").

Observations:

- The conflict unit is the CAPABILITY FILE, not the requirement: two changes that touch different
  requirements of one capability are still flagged, and the check exists only inside this batch
  skill, among the changes the user selected. It is carried out by the agent reading files, not by
  the CLI.
- The resolution rule is "newer overwrites"; no refusal is prescribed.

## docs/commands.md (branch main) - how the user documentation words the same three commands

- Command table: "`/opsx:apply` | Implement tasks from the change", "`/opsx:sync` | Merge delta
  specs into main specs", "`/opsx:archive` | Archive a completed change", "`/opsx:bulk-archive` |
  Archive multiple changes at once".
- `/opsx:apply`: "Implement tasks from the change. Works through the task list, writing code and
  checking off items." (In OpenSpec, "apply" means implementing the change in code, not merging
  its deltas into the specs.)
- `/opsx:sync` (source text): "**Optional command.** Merge delta specs from a change into main
  specs. Archive will prompt to sync if needed, so you typically don't need to run this manually."
  What it does: reads delta specs; parses ADDED/MODIFIED/REMOVED/RENAMED sections; merges into
  `openspec/specs/`; "Preserves existing content not mentioned in delta"; "Does not archive the
  change (remains active)". When to use it manually: a long-running change whose specs should
  reach main before archiving; "Multiple parallel changes need the updated base specs"; to review
  the merge separately. Tips: "Sync is intelligent, not copy-paste"; "Can add scenarios to
  existing requirements without duplicating".
- `/opsx:archive` (source text): "Archive a completed change. Finalizes the change and moves it to
  the archive folder." What it does: checks artifact completion; "Checks task completion (warns if
  incomplete)"; "Offers to sync delta specs if not already synced"; moves the change folder to
  `openspec/changes/archive/YYYY-MM-DD-<name>/` (`<name>` is the capturer's stand-in; the token
  arrived empty); "Preserves all artifacts for audit trail". Tips: "Archive won't block on
  incomplete tasks, but will warn"; "Delta specs can be synced during archive or beforehand".
- `/opsx:bulk-archive`: "Detects spec conflicts across changes", "Resolves conflicts by checking
  what's actually implemented", "Archives in chronological order"; tip: "Prompts before
  overwriting spec content".

## CLI sync command: looked for, not found

The 2.2.0 package listings show these command modules: `dist/commands/` holds change, completion,
config, context, doctor, feedback, install-standalone, schema, show, spec, store, validate,
workset (and helpers); `dist/commands/workflow/` holds instructions, new-change, schemas, status,
templates (and helpers). Neither holds a module named sync or apply. The CLI entry file
(`dist/cli/index.js`) was not read, so this is evidence that 2.2.0 has no `openspec sync` CLI
command, not proof.
