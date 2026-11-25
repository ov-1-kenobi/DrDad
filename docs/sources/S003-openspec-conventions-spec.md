# S003 - OpenSpec's own conventions spec (openspec/specs/openspec-conventions/spec.md)

- Title: OpenSpec Conventions Specification (the project's meta-specification, kept in its own
  `openspec/specs/` tree)
- Publisher: Fission-AI/OpenSpec repository
- URL: https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/openspec/specs/openspec-conventions/spec.md
- Fetched: 2026-11-25
- Published: undated (no date or version line in the file)
- Read at: branch `main` on 2026-11-25 (package version 2.2.0 on main; see S008).
- Capture note: ASCII rendering of the requirements that define change storage, header matching,
  renames and the proposal format. Source excerpts are indented four spaces; the directory tree is
  redrawn in ASCII; the typographic arrow in the source is written `->` / `<-` here. The fetcher
  strips angle-bracket placeholders: `<capability>` below is the capturer's stand-in for a token
  that arrived empty. Requirements about CLI verb-noun structure are omitted as off-question.

## Purpose (source text)

    OpenSpec conventions SHALL define how system capabilities are documented, how changes are
    proposed and tracked, and how specifications evolve over time. This meta-specification serves
    as the source of truth for OpenSpec's own conventions.

## Requirement: Structured conventions for specs and changes

Authors SHALL use `### Requirement: ...` followed by at least one `#### Scenario: ...` section.

## Requirement: Project Structure (source tree, redrawn)

    openspec/
      project.md              # Project-specific context
      AGENTS.md               # AI assistant instructions
      specs/                  # Current deployed capabilities
        <capability>/         # One or more directories for a focused capability
          spec.md             # WHAT and WHY
          design.md           # HOW (optional, for established patterns)
      changes/                # Proposed changes
        [change-name]/        # Descriptive change identifier
          proposal.md         # Why, what, and impact
          tasks.md            # Implementation checklist
          design.md           # Technical decisions (optional)
          specs/              # Complete future state
            <capability>/
              spec.md         # Clean markdown (no diff syntax)
        archive/              # Completed changes
          YYYY-MM-DD-[name]/

Observation (the capturer's): this tree still lists `project.md` and `AGENTS.md`, which the 1.0
release removed (S008, S009), and its comments on `changes/[change-name]/specs/` say "Complete
future state", which the "Change Storage Convention" requirement lower in the SAME file
contradicts. The tree reads as an older requirement that was never modified.

## Requirement: Structured Format for Behavioral Specs

- Requirement sections: a level-3 heading `### Requirement: [Name]`, immediately followed by a SHALL
  statement describing core behavior; names descriptive and under 50 characters.
- Scenarios: level-4 headings `#### Scenario: [Description]`, with bullet points using bold
  keywords: **GIVEN** (initial state, optional), **WHEN** (conditions or triggers), **THEN**
  (expected outcomes), **AND** (additional outcomes or conditions).
- Additional detail goes in sub-bullets under the main step.

## Requirement: Header-Based Requirement Identification

    Requirement headers SHALL serve as unique identifiers for programmatic matching between
    current specs and proposed changes.

Scenario "Matching requirements programmatically":

- use the `### Requirement: [Name]` header as the unique identifier
- strip a closing run of `#` characters when a space or tab precedes it and only spaces or tabs
  follow it, then trim surrounding whitespace
- compare normalized requirement names with case-sensitive equality

Scenario "Handling requirement renames" (source text):

    - **WHEN** renaming a requirement
    - **THEN** use a special `## RENAMED Requirements` section
    - **AND** specify both old and new names explicitly:
      ## RENAMED Requirements
      - FROM: `### Requirement: Old Name`
      - TO: `### Requirement: New Name`
    - **AND** if content also changes, include under MODIFIED using the NEW header

Scenario "Validating header uniqueness": no duplicate headers within a spec; validation tools SHALL
flag duplicate headers as errors.

## Requirement: Change Storage Convention

    Change proposals SHALL store only the additions, modifications, and removals to
    specifications, not complete future states.

Scenario "Creating change proposals with additions":

- include only the new requirements under `## ADDED Requirements`
- each requirement SHALL include its complete content
- use the standard structured format for requirements and scenarios

Scenario "Creating change proposals with modifications" (source text):

    - **THEN** include the modified requirements under `## MODIFIED Requirements`
    - **AND** use the same header text as in the current spec (normalized)
    - **AND** include the complete modified requirement (not a diff)
    - **AND** optionally annotate what changed with inline comments like `<- (was X)`

Scenario "Creating change proposals with removals" (source text):

    - **THEN** list them under `## REMOVED Requirements`
    - **AND** use the normalized header text for identification
    - **AND** include reason for removal
    - **AND** document any migration path if applicable

The `changes/[name]/specs/` directory SHALL contain (source list):

- Delta files showing only what changes
- Sections for ADDED, MODIFIED, REMOVED, and RENAMED requirements
- An optional `## Purpose` section on deltas that introduce a new capability
- Normalized header matching for requirement identification
- Complete requirements using the structured format
- Clear indication of change type for each requirement

Scenario "Introducing a new capability": a delta for a capability with no main spec yet MAY open
with `## Purpose`, which SHALL seed the main spec created for it; a delta for a capability that
already has a main spec SHOULD NOT carry `## Purpose` (the delta's is ignored).

Scenario "Using standard output symbols": `+` ADDED (green), `~` MODIFIED (yellow), `-` REMOVED
(red), `->` RENAMED (cyan).

## Requirement: Archive Process Enhancement (recorded here for the follow-up question)

The archive command SHALL: (1) parse RENAMED sections first and apply renames; (2) parse REMOVED
sections and remove by normalized header match; (3) parse MODIFIED sections and replace by
normalized header match (using new names if renamed); (4) parse ADDED sections and append new
requirements. It SHALL validate that all MODIFIED headers exist in the current spec; treat a
REMOVED header that is already absent as already removed (warn and continue); treat an ADDED header
that already exists with identical content as already synced (differing content is a conflict);
treat a RENAMED whose source is gone but target present as already synced. On conflict it SHALL
report specific conflicts and require manual resolution before proceeding.

## Requirement: Proposal Format

    Proposals SHALL explicitly document all changes with clear from/to comparisons.

Scenario "Documenting changes" - the proposal SHALL explicitly describe each change as:

    **[Section or Behavior Name]**
    - From: [current state/requirement]
    - To: [future state/requirement]
    - Reason: [why this change is needed]
    - Impact: [breaking/non-breaking, who's affected]

The file adds: "This explicit format compensates for not having inline diffs and ensures reviewers
understand exactly what will change."

Observation (the capturer's): neither the current proposal template (S002) nor the legacy
instructions (S006) carries this From/To/Reason/Impact block, and the tool's validator (S004) does
not check for it.

## Requirement: Structured Format Adoption

Use `### Requirement:` for requirements and `#### Scenario:` for scenarios with bold WHEN/THEN/AND
keywords.
