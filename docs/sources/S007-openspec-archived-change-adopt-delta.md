# S007 - OpenSpec archived change "adopt-delta-based-changes" (a real change, and the origin of the delta format)

- Title: OpenSpec archived change 2025-08-19-adopt-delta-based-changes - proposal.md ("Adopt
  Delta-Based Changes for Specifications") and its delta spec for `openspec-conventions`
- Publisher: Fission-AI/OpenSpec repository (the project's own change history, under
  `openspec/changes/archive/`)
- URL: https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/openspec/changes/archive/2025-08-19-adopt-delta-based-changes/proposal.md
- Sibling file of the same change, also read:
  https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/openspec/changes/archive/2025-08-19-adopt-delta-based-changes/specs/openspec-conventions/spec.md
- Fetched: 2026-11-25
- Published: 2025-08-19. Basis: the archive folder name in the URL carries the date prefix
  `2025-08-19-` (the archive step names folders `YYYY-MM-DD-[name]`, per S003/S006). The files
  themselves carry no date. This is the date the change was archived, not necessarily the date the
  proposal was written.
- Read at: branch `main` on 2026-11-25.
- Whether the change folder also holds tasks.md or design.md was NOT checked (only these two files
  were fetched).
- Capture note: ASCII rendering. Source excerpts are indented four spaces. Typographic arrows are
  written `->` / `<-`; the output symbol the source prints for RENAMED is an arrow glyph, written
  `->` here; one em-dash in a quoted message is written `-`.

## proposal.md - section headings, in order

    # Adopt Delta-Based Changes for Specifications
    ## Why
    ## What Changes
    ## Impact
    ## Example
    ## Conflict Resolution
    ## Decisions and Product Guidelines

So a real proposal in the project's own history uses `## Why`, `## What Changes`, `## Impact`, plus
free extra sections.

## Why (summary)

Storing complete future states in change proposals made reviews poor: reviewers saw whole spec
files (often 100+ lines) as added, and could not see what actually changed. With the structured
format adopted, clear section boundaries allow storing only additions and modifications.

## What Changes (source text)

    Store only the requirements that actually change, not complete future states:

    - **ADDED Requirements**: New capabilities being introduced
    - **MODIFIED Requirements**: Existing requirements being changed (must match current header)
    - **REMOVED Requirements**: Deprecated capabilities
    - **RENAMED Requirements**: Explicit header changes (e.g., `FROM: Old Name` -> `TO: New Name`)

    The archive command will programmatically apply these deltas using normalized header matching
    (trim leading/trailing whitespace) instead of manually copying entire files.

## Impact (source text, trimmed)

    **Affected specs**: openspec-conventions, cli-archive, cli-diff

    **Format**: Delta format only - all changes must use ADDED/MODIFIED/REMOVED sections.

## Example (source text)

    # User Authentication - Changes

    ## ADDED Requirements

    ### Requirement: OAuth Support
    Users SHALL authenticate via OAuth providers including Google and GitHub.

    #### Scenario: OAuth login flow
    - **WHEN** user selects OAuth provider
    - **THEN** redirect to provider authorization
    - **AND** exchange authorization code for tokens

    ## MODIFIED Requirements

    ### Requirement: Session Management
    Sessions SHALL expire after 30 minutes of inactivity.

    #### Scenario: Inactive session timeout
    - **WHEN** no activity for 30 minutes <- (was 60 minutes)
    - **THEN** invalidate session token
    - **AND** require re-authentication

    ## RENAMED Requirements
    - FROM: `### Requirement: Basic Authentication`
    - TO: `### Requirement: Email Authentication`

## Decisions and Product Guidelines (summary of the listed decisions)

- New spec creation: when the target spec does not exist, auto-generate a minimal skeleton
  (`# [Spec Name] Specification`, `## Purpose` with a "TBD - created by archiving change
  [change-name]. Update Purpose after archive." placeholder, `## Requirements`) and insert ADDED
  requirements only. If a non-existent spec includes MODIFIED/REMOVED/RENAMED, abort with guidance.
- Requirement identification: match by exact header `### Requirement: [Name]` with trim-only
  normalization and case-sensitive comparison; the extractor captures full content including
  scenarios.
- Application order and atomicity: apply deltas in order RENAMED -> REMOVED -> MODIFIED -> ADDED;
  validate all operations first, apply in memory, write each spec once; on any validation failure
  abort without writing partial results. Totals line: `Totals: + A, ~ M, - R, -> N`.
- Validation matrix (source text): "Enforce that MODIFIED/REMOVED exist; ADDED do not exist;
  RENAMED FROM exists and TO does not; no duplicates after all operations; and no cross-section
  conflicts (e.g., same item in MODIFIED and REMOVED). When a rename and modify apply to the same
  item, MODIFIED must reference the NEW header."
- Idempotency: v1 aborts on precondition failures (e.g. ADDED already exists); no no-op detection.
- Error messaging: `[spec] [operation] failed for header "### Requirement: X" - reason`; on abort
  state `Aborted. No files were changed.`
- Subsections under a requirement (e.g. `#### Scenario: ...`) are preserved verbatim.
- Backward compatibility: reject full future-state spec copies for existing specs with guidance to
  convert to deltas; brand-new specs may be created via ADDED-only deltas.
- Dry-run: deferred for v1.

Note (the capturer's): these are the decisions as proposed in August 2025. S003 (the conventions
spec on main today) has since relaxed several of them - an already-absent REMOVED, an identical
already-present ADDED and an already-applied RENAMED are now treated as already synced rather than
aborting.

## The change's delta spec (specs/openspec-conventions/spec.md) - shape

    # OpenSpec Conventions - Changes

    ## MODIFIED Requirements

    ### Requirement: Header-Based Requirement Identification
    (full requirement text, then three `#### Scenario:` blocks in full)

    ### Requirement: Change Storage Convention
    (full requirement text, then its `#### Scenario:` blocks in full)

    ### Requirement: Archive Process Enhancement
    (full requirement text, then its `#### Scenario:` blocks in full)

Observations (the capturer's): the file has a level-1 title, then exactly one delta section; every
MODIFIED requirement is written out whole, with all its scenarios, not as a diff. Its scenario
"Creating change proposals with modifications" reads, in the source's words: "include the complete
modified requirement (not a diff)" and "optionally annotate what changed with inline comments like
`<- (was X)`". Its scenario for removals reads: "list them under `## REMOVED Requirements`",
"include reason for removal", "document any migration path if applicable".
