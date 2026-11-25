# S011 - OpenSpec archive command source (what `openspec archive` checks, in what order, and how it rolls back)

- Title: OpenSpec - src/core/archive.ts (class ArchiveCommand and its helpers)
- Publisher: Fission-AI/OpenSpec repository (the tool's own source code)
- URL: https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/src/core/archive.ts
- Fetched: 2026-11-25
- Published: undated (source file, no date or version line)
- Read at: branch `main` on 2026-11-25 (package version 2.2.0 on main; see S008). The whole file
  arrived (about 2420 lines).
- Capture note: this is a structured ASCII RENDERING of the control flow, not a copy of the source.
  Message strings are quoted as the code builds them, with `${...}` template slots written as
  `<change>`, `<spec>`, `<n>`, `<archiveName>`, `<path>` (the capturer's stand-ins). The fetcher
  strips angle-bracket tokens, so generic type parameters and a few placeholders inside suggested
  commands arrived empty; none is needed below. Typographic dashes, arrows, check marks and
  warning glyphs in console output are written `-`, `->` or omitted. Lines marked "Observation"
  are the capturer's reading, not source text.

## Options the command accepts (interface ArchiveOptions)

    yes, skipSpecs, noValidate / validate, json, store, storePath

`skipValidation` is true when `validate === false` or `noValidate === true`. In JSON mode nothing
is ever prompted: every decision point that would prompt throws a blocked error instead, and the
process exit code is set to 1.

## Flow of ArchiveCommand.run, in the order the code runs it

### A. Locate the change (no file is touched)

1. The openspec, changes, archive and specs directories must sit inside the selected root:
   code `archive_path_outside_root`, "Refusing to archive through a path outside the OpenSpec
   root: <dir>".
2. No change name given: human mode shows a picker (needs a real terminal); JSON mode refuses with
   `archive_change_name_required`, "A change name is required: archive --json is
   non-interactive." Picker with nothing chosen: "No change selected. Aborting."
3. Name shape check (`folderStyleNameProblem`): code `archive_change_name_invalid`.
4. The change directory must be a real directory:
   `archive_change_symlink`, "Change '<change>' is a symbolic link. Replace it with a real
   directory before archiving."
   `archive_change_not_found`, "Change '<change>' not found. Available changes: a, b" or
   "Change '<change>' not found. No active changes exist in this root."
5. A folder that only contains other changes is refused: `archive_change_is_namespace_folder`,
   "Cannot archive '<change>': ..." (code comment: archiving it would move an unfinished change
   into the archive "and never applies its deltas. That is silent data loss").
6. Unknown top-level keys in `.openspec.yaml` produce a warning only.

### B. Validation (skipped entirely under --no-validate)

1. proposal.md - INFORMATIVE ONLY, human mode only. If `proposal.md` exists it is run through
   `validator.validateChange`; issues that belong to requirements are filtered out; what remains
   prints under "Proposal warnings in proposal.md (non-blocking):". Code comment: "Proposal
   validation is informative only (do not block archive)." A missing proposal.md is skipped
   silently. In JSON mode this pass does not run at all.
2. Delta specs - BLOCKING. `validator.validateChangeDeltaSpecs(changeDir)` runs when ANY of these
   holds: a regular file `specs/spec.md` sits at the specs root; some other file under `specs/`
   carries delta sections the merge would not read; the `skip_specs` marker is declared while
   files exist under `specs/`, or is present but cannot be honored; or any discovered
   `specs/.../spec.md` contains a `## ADDED|MODIFIED|REMOVED|RENAMED Requirements` header
   (case-insensitive). The validator is constructed without strict mode and is called WITHOUT the
   main specs directory (code comment: the scenario-loss check "is the same one buildUpdatedSpec
   enforces a few steps later, and reporting it here would relabel that failure").
   On an invalid report: "Validation errors in change delta specs:" with each ERROR and WARNING,
   then "Validation failed. Please fix the errors before archiving." and "To skip validation (not
   recommended), use --no-validate flag."; exit code 1; nothing is changed. JSON:
   `archive_validation_failed`, "Validation failed for change '<change>'."
3. Stated gap (code comment, source text): "An UNMARKED zero-delta change still archives with only
   non-blocking proposal warnings - a gap that predates the marker and is left unchanged here."
4. Under --no-validate: confirmation is required unless --yes. Human prompt: "WARNING: Skipping
   validation may archive invalid specs. Continue? (y/N)" (default No); declining prints "Archive
   cancelled." JSON without --yes: `archive_confirmation_required`, "Skipping validation requires
   confirmation: rerun with --yes." The run then logs "[<ISO timestamp>] Validation skipped for
   change: <change>" and "Affected files: <changeDir>".

### C. Task check (a warning with a confirmation, never a hard block)

- Prints "Task status: <status>". Progress comes from `getTaskProgressForChange` (the schema's
  tracked task files, not only a top-level tasks.md; see S012).
- Incomplete tasks > 0:
  - human, no --yes: prompt "Warning: <n> incomplete task(s) found. Continue?" (default No);
    declining prints "Archive cancelled." and nothing is changed;
  - --yes: "Warning: <n> incomplete task(s) found. Continuing due to --yes flag.";
  - JSON without --yes: `archive_tasks_incomplete`, "<n> incomplete task(s) found for change
    '<change>'.", fix "Complete the tasks or rerun with --yes."
- When no answer can be read from stdin the prompt becomes a blocked error naming the rerun
  command, which carries the caller's own flags (--skip-specs, --no-validate) plus --yes.

### D. Settle the archive name BEFORE touching any spec

- `archiveName` = the change name unchanged when it already starts with `YYYY-MM-DD-`
  (pattern `/^\d{4}-\d{2}-\d{2}-/`), otherwise `<formatLocalDate()>-<change>`.
  `archivePath` = `<archiveDir>/<archiveName>`.
- Code comment: "Settle the archive destination BEFORE touching any spec. ... a collision is
  routine (archiving twice in a day, a restored change), so discovering it after the merge would
  leave specs rewritten - or a capability retired - for an archive that never happened."
- Existing destination: `archive_target_exists`, "Archive '<archiveName>' already exists."
  Nothing is overwritten.
- The `retire_capabilities` marker is read once here and fingerprinted.

### E. Spec updates (skipped under --skip-specs)

--skip-specs prints "Skipping spec updates (--skip-specs flag provided)." and goes to step G.

Otherwise:

1. `findSpecUpdates` (S010). With zero delta specs there is no prompt and the flow goes to step G.
2. Prints "Specs to update:" and one line per capability, "<spec>: update" or "<spec>: create".
3. PREVIEW BUILD: `buildUpdatedSpec` (S010) runs for EVERY delta spec before anything is asked or
   written. Source and target are fingerprinted before and after each build ("Spec inputs for
   '<spec>' changed while archive was preparing the preview."). A build error is HELD, not raised
   yet (code comment: "A user may still decline spec updates and archive the change, as before
   this preview existed. Defer the error until they accept."). Merge warnings are printed.
4. CONFIRMATION, unless --yes: "Proceed with spec updates?" (default Yes). JSON without --yes:
   `archive_confirmation_required`, "Updating <n> spec(s) requires confirmation: rerun with
   --yes." DECLINING DOES NOT CANCEL THE ARCHIVE: it prints "Skipping spec updates. Proceeding
   with archive." and goes to step G with no spec changed.
5. On acceptance, everything is rebuilt and compared with the preview, so a main spec or delta
   edited while the prompt was open is refused: "Spec inputs for '<spec>' changed while archive
   was awaiting confirmation. No files were changed; review the new content and rerun." / "Main
   spec '<spec>' changed while archive was awaiting confirmation. No files were changed; review
   the new content and rerun." / "The change specs changed while archive was awaiting
   confirmation."
6. A held or new build error now stops the run: the message is printed, then "Aborted. No files
   were changed."; exit code 1. JSON: `archive_spec_update_failed`, fix "Fix the change delta specs
   and rerun. No files were changed."
7. REBUILT-SPEC VALIDATION (not under --no-validate): every rebuilt spec is run through
   `validateSpecContent` before ANY is written (code comment: "Validate every rebuilt spec before
   writing any of them, so a late validation failure really does leave all targets unchanged.").
   On failure: "Validation errors in rebuilt spec for <spec> (will not write changes):", the
   issues, then "Aborted. No files were changed."; exit code 1. JSON:
   `archive_spec_validation_failed`, "Rebuilt spec for '<spec>' failed validation. No files were
   changed." When the only error is that no requirement is left, the abort explains capability
   retirement and names the `retire_capabilities: true` marker.
8. CLAIM: an exclusive lock file `.openspec-archive.lock` is created in the archive directory
   (holding the process id and a random nonce). If it exists: `archive_target_exists`, "Archive
   '<archiveName>' is already being created. If no archive process is running, remove the stale
   claim at <path> and rerun." The destination is re-checked before and after the claim.
9. Two deltas that resolve to one target file are refused: "Spec updates for '<a>' and '<b>'
   resolve to the same target <id>. Replace the capability alias or combine the deltas before
   archiving." Inputs are fingerprinted once more: "Spec inputs for '<spec>' changed before
   archive could apply them. No files were changed; review the new content and rerun."
10. SNAPSHOT: the current content, mode and link target of every spec about to change is captured
    for rollback.
11. WRITE: each spec whose counts are non-zero is written with `writeUpdatedSpec` (S010). A spec
    whose every operation was already in place is not rewritten (code comment: "Every operation
    was already synced: rewriting the file would only churn normalization differences into it.").
12. RETIREMENTS run only after every write has succeeded (see "Capability retirement" below).
13. Prints "Totals: + <added>, ~ <modified>, - <removed>, -> <renamed>" and then "Specs updated
    successfully." or "Specs already in sync; no files changed."

### F. Move the change, inside the same try block

- The delta files are fingerprinted again ("The delta for '<spec>' changed before the change could
  be archived.").
- `moveDirectory(changeDir, archivePath)`: a plain rename; when rename fails with EPERM or EXDEV
  (the code comment names Windows and cross-device moves) it renames the source to a private
  sibling `.openspec-move-<uuid>`, copies, verifies by SHA-256 fingerprint of the whole tree, and
  removes the source entry by entry. A destination that appeared meanwhile is reported as
  `archive_target_exists`.
- After the move the archived delta files are compared with the fingerprints taken before the merge
  ("The archived delta for '<spec>' changed during the final move.").

ON ANY FAILURE in E.11 - F (steps E.8 - E.10 fail before any write): the snapshots are restored for every spec the run had started to
change, and a change already moved is moved back. Restoring refuses to overwrite a file that no
longer holds what archive wrote or snapshotted: "Archive rollback would overwrite a concurrent
change at <path>." If the rollback itself fails the error reads "<original> Rollback also failed:
<details>". One deliberate exception: when the fallback copy completed and verified but the source
could not be fully removed, the archive copy and the written specs are KEPT ("Copied <src> to
<dest>, but could not remove the source at <src> completely (...). The complete destination was
retained for recovery.").

### G. Move without spec updates (--skip-specs, declined updates, or no delta specs)

Destination re-checked, claim taken, `moveDirectory(changeDir, archivePath)`.

### H. Result

- Prints "Change '<change>' archived as '<archiveName>'."
- JSON result fields: `change`, `archivedAs`, `path`, `specsUpdated`, `totals` (when specs were
  processed), `warnings` (merge warnings and the unknown-metadata warning).
- The claim file is released in a `finally` block.

## Capability retirement (a delta that removes a capability's last requirement)

- Only when ALL hold: the change's `.openspec.yaml` declares `retire_capabilities: true`;
  validation was not skipped; the rebuilt spec has no requirement blocks; every other non-blank
  line of the file is accounted for (title, Purpose, Requirements header, a requirement's own
  parts); the validator's only error on the rebuilt text is "Spec must have at least one
  requirement"; the main spec exists; and this run actually removed something.
- Then the capability's `spec.md` is DELETED instead of written, after all writes succeeded, with
  the marker file re-checked ("The .openspec.yaml retirement authorization changed before archive
  could complete."). The run records a warning naming the deleted path and, when the file lived in
  the caller's checkout, the line "If it was committed, restore it with: git checkout HEAD --
  <path>".
- Without the marker the rebuilt spec fails validation and the abort names the marker as the fix.
- Under --no-validate nothing is ever retired (code comment: "the author opted out of the check
  that makes this safe").

## Observations (the capturer's, from reading the whole file)

- The file imports `fs`, `crypto`, `path`, the validator, the merge builder and prompt helpers. It
  imports no process-spawning module and runs no git command; the only mention of git is the
  recovery line it PRINTS after a retirement. Archive does not commit.
- Nothing in the flow adds a file to the archived folder or writes the change name or a date into
  a main spec. The folder is moved as it is; the date exists only in the folder name.
- --no-validate skips steps B.1, B.2 and E.7 and disables retirement. It does NOT skip
  `buildUpdatedSpec`, so every refusal listed in S010 still stops the run.
- --yes answers three different prompts at once: skip-validation, incomplete tasks, and the spec
  update confirmation.
- There is no check that compares this change's delta with the deltas of OTHER active changes.
  The concurrency guards (fingerprints, the lock file, the rollback refusal) protect one archive
  run against files changing underneath it, not two changes against each other.
- The delta validation in B.2 is not strict (warnings do not block; see S004 for the severity
  model).
