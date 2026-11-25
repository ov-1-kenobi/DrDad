# S004 - OpenSpec validator source (what `openspec validate` enforces on a change's delta specs)

- Title: OpenSpec - src/core/validation/validator.ts (class Validator: validateChangeDeltaSpecs and
  related rules)
- Publisher: Fission-AI/OpenSpec repository (the tool's own source code)
- URL: https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/src/core/validation/validator.ts
- Sibling files also read the same day on the same branch, to resolve constants and call sites:
  - https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/src/core/validation/constants.ts
  - https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/src/core/schemas/change.schema.ts
  - https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/src/commands/validate.ts
  - https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/src/core/parsers/requirement-blocks.ts
    (ONLY the first ~380 lines arrived; the fetch cut off before `parseRemovedNames` and
    `parseRenamedPairs`, so the exact line syntax those two accept was NOT read)
- Fetched: 2026-11-25
- Published: undated (source file, no date or version line)
- Read at: branch `main` on 2026-11-25 (package version 2.2.0 on main; see S008).
- Capture note: this is a structured ASCII summary of the rules in the code, with the tool's own
  message strings quoted where they state a rule. It is NOT a copy of the source file. Typographic
  dashes in messages are written `-`. The fetcher strips angle-bracket tokens, so generic type
  parameters and placeholders in the source arrived empty; none are needed below.

## Severity model

- Issue levels: `ERROR`, `WARNING`, `INFO`.
- Report validity (`createReport`): in normal mode `valid = (errors === 0)`; in strict mode
  `valid = (errors === 0 && warnings === 0)`. INFO never changes the verdict.
- So `--strict` adds no new checks; it promotes every WARNING to a failure.

## Which pass `openspec validate <change>` runs (src/commands/validate.ts)

- A change id is resolved by DIRECTORY existence under the changes dir, "rather than requiring
  `proposal.md`" (code comment, issue #1182).
- For a change, both the single-item path and the bulk path call
  `validator.validateChangeDeltaSpecs(changeDir, { mainSpecsDir: root.specsDir, projectRoot: root.path })`.
- The proposal-level pass `validateChange` (which parses `proposal.md` against `ChangeSchema`) is
  described in a validator.ts comment as being called by "archive's non-blocking warnings". It was
  not seen being called from validate.ts.

## Doc comment on validateChangeDeltaSpecs (source text, ASCII)

    Validate delta-formatted spec files under a change directory.
    Enforces:
    - At least one delta across all files
    - ADDED/MODIFIED: each requirement has at least one scenario; a scenario
      with no WHEN/GIVEN or THEN step is guidance (WARNING) unless strict mode
      is enabled; missing English SHALL/MUST keywords are guidance unless
      strict mode is enabled
    - REMOVED: names only; no scenario/description required
    - RENAMED: pairs well-formed
    - No duplicates within sections; no cross-section conflicts per spec

    When `options.mainSpecsDir` is given, MODIFIED blocks are also checked
    against the current main specs for scenario loss (#1477), and merge
    conflicts are reported as INFO without changing the verdict (#1112).

## File discovery rules

- Delta specs are discovered under `<changeDir>/specs/` as `spec.md` at any depth: both
  `specs/<capability>/spec.md` and a nested `specs/<area>/<capability>/spec.md`.
- ERROR: a regular file `specs/spec.md` directly at the specs root. Message: "Delta spec found at
  specs/spec.md. Delta specs must live under a capability path ... a file at the specs/ root is
  ignored when the change is applied or archived."
- ERROR: delta sections in any other file under specs/ that the merge path does not read. Message:
  "Delta specs must be a spec.md inside a capability folder - this file is ignored when the change
  is applied or archived."

## Section recognition

- The four recognized section titles are exactly `ADDED Requirements`, `MODIFIED Requirements`,
  `REMOVED Requirements`, `RENAMED Requirements`, matched case-insensitively at `## ` level
  (requirement-blocks.ts: `getSectionsCaseInsensitive`, `DELTA_SECTION_TITLES`). A code comment
  notes that a title with doubled interior whitespace (`## ADDED  Requirements`) is NOT recognized.
- Requirement header regex (requirement-blocks.ts): `^###\s*Requirement:\s*(.+)\s*$`, case-insensitive.
- Name normalization: strip an ATX closing run of `#` and trim; matching is case-sensitive. A
  separate case- and whitespace-insensitive "fold" is used only for typo detection.
- A UTF-8 BOM and CRLF line endings are normalized before parsing. Content inside fenced code blocks
  is ignored when detecting structure. A leading frontmatter block is blanked, not parsed.

## Per-file findings

| Condition | Level | Message (tool's wording, abbreviated) |
|-----------|-------|----------------------------------------|
| File has none of the four sections and no entries | ERROR | "No delta sections found. Add headers such as \"## ADDED Requirements\" or move non-delta notes outside specs/." |
| Sections present but nothing parsed | ERROR | "Delta sections ... were found, but no requirement entries parsed. Ensure each section includes at least one \"### Requirement:\" block (REMOVED may use bullet list syntax)." |
| Level-3 header inside ADDED/MODIFIED that is not `### Requirement:` | INFO | "... is not a \"### Requirement:\" header and is ignored by validation." |
| `### Requirement:` block outside every delta section, under a prose section or above the first `## ` | WARNING | "Requirement ... is ..., which is not a delta section, so it is ignored. Move it under \"## ADDED Requirements\", \"## MODIFIED Requirements\", \"## REMOVED Requirements\", or \"## RENAMED Requirements\"." |
| Same, but under an unrecognized `## ... Requirements` header (e.g. `## DEPRECATED Requirements`) | ERROR | same message |
| Authored text the merge never carries (a non-delta `## ` section, text above the first `## `, prose before the first requirement in ADDED/MODIFIED) | WARNING | "... is not carried into the main spec by archive. Move it into a requirement, or into proposal.md or design.md." |

## ADDED rules (per requirement block)

- ERROR: duplicate name within ADDED ("Duplicate requirement in ADDED").
- ERROR: no requirement text in the body ("ADDED \"X\" is missing requirement text"; if SHALL/MUST
  appears only in the header, the message says to move it to the body line).
- WARNING: body text does not contain SHALL or MUST ("should contain SHALL or MUST (RFC 2119 best
  practice for English specs)").
- WARNING: requirement text longer than MAX_REQUIREMENT_TEXT_LENGTH (500 characters).
- ERROR: fewer than one scenario ("must include at least one scenario"; a scenario header with no
  body under it does not count).
- WARNING: a `Scenario:`-labeled block with a body but no WHEN/GIVEN step, or no THEN step.

## MODIFIED rules (per requirement block)

- Same as ADDED for: duplicate (ERROR), missing text (ERROR), missing SHALL/MUST (WARNING), at
  least one scenario (ERROR), scenario steps (WARNING).
- Against the main spec (only when the main spec and the named requirement exist; silent when
  absent, "archive is the gate for it"):
  - ERROR when the MODIFIED block omits scenario(s) the current spec still has. Message: "MODIFIED
    \"X\" omits scenario(s) the current spec still has: ... Copy the omitted scenarios into the
    MODIFIED block (a MODIFIED requirement replaces the whole block, so archive refuses to drop
    them)."
  - WARNING when the replacement text exceeds 500 characters AND is longer than the current text.
- Because archive applies RENAMED before MODIFIED, a MODIFIED naming the new header is compared
  against the renamed block.

## REMOVED rules

- Names only: "no scenario/description required". The parser keeps both the names and, when the
  header form is used, the raw blocks (code comment: names alone would drop the authored
  Reason/Migration text). The bullet-list form is also accepted.
- ERROR: duplicate name within REMOVED.
- The validator does NOT check for the presence of `**Reason**` or `**Migration**` text.

## RENAMED rules

- ERROR: a FROM: or TO: line that never formed a pair. Message: "RENAMED FROM: \"X\" has no matching
  TO: line. Write each rename as a FROM: line followed immediately by its TO: line."
- ERROR: duplicate FROM, or duplicate TO, within RENAMED.

## Cross-section conflicts (within one spec file, all ERROR)

- "Requirement present in both MODIFIED and REMOVED"
- "Requirement present in both MODIFIED and ADDED"
- "Requirement present in both ADDED and REMOVED"
- "MODIFIED references old name from RENAMED. Use new header for ..."
- "RENAMED TO collides with ADDED for ..."
- "Requirement present in both RENAMED and REMOVED" (compared case- and whitespace-insensitively)

## Change-level rules

- ERROR when the total delta count is zero and `.openspec.yaml` does not declare `skip_specs`:
  "Change must have at least one delta" plus guidance.
- INFO when `skip_specs` is declared and specs/ is empty (zero deltas accepted).
- ERROR when `skip_specs` is declared but any file exists under specs/.
- ERROR when `.openspec.yaml` is not valid change metadata while declaring the marker.
- WARNING for unknown top-level keys in `.openspec.yaml`.
- INFO "Archive would refuse this delta: ..." - a dry run of the archive merge builder against the
  main specs; it never changes the verdict (a missing target may belong to a sibling change that has
  not been archived yet).
- Task files (when the project root is known): WARNING for tracked task files with no checkbox, and,
  for the built-in `spec-driven` schema only, WARNING for ambiguous task numbering.

## Constants (src/core/validation/constants.ts)

    MIN_WHY_SECTION_LENGTH = 50
    MIN_PURPOSE_LENGTH = 50
    MAX_WHY_SECTION_LENGTH = 1000
    MAX_REQUIREMENT_TEXT_LENGTH = 500
    MAX_DELTAS_PER_CHANGE = 10

Messages that name required sections:

    CHANGE_WHY_TOO_SHORT: 'Why section must be at least 50 characters'
    CHANGE_WHY_TOO_LONG:  'Why section should not exceed 1000 characters'
    CHANGE_WHAT_EMPTY:    'What Changes section cannot be empty'
    CHANGE_NO_DELTAS:     'Change must have at least one delta'
    CHANGE_TOO_MANY_DELTAS: 'Consider splitting changes with more than 10 deltas'
    GUIDE_MISSING_CHANGE_SECTIONS: 'Missing required sections. Expected headers: "## Why" and
      "## What Changes". Ensure deltas are documented in specs/ using delta headers.'
    GUIDE_MISSING_SPEC_SECTIONS: 'Missing required sections. Expected headers: "## Purpose" and
      "## Requirements". ...'
    GUIDE_SCENARIO_FORMAT: 'Scenarios must use level-4 headers. Convert bullet lists into:
      #### Scenario: Short name / - **WHEN** ... / - **THEN** ... / - **AND** ...'

## ChangeSchema (src/core/schemas/change.schema.ts) - the proposal-level model

    DeltaOperationType = enum ['ADDED', 'MODIFIED', 'REMOVED', 'RENAMED']
    ChangeSchema:
      name:        string, min 1
      why:         string, min 50, max 1000
      whatChanges: string, min 1
      deltas:      array of Delta, min 1, max 10
    Delta: spec (string), operation, description (string), requirement(s) optional,
           rename { from, to } optional

Proposal-level warnings in `applyChangeRules`: delta description shorter than 10 characters
(WARNING); an ADDED or MODIFIED delta with no requirements (WARNING).
