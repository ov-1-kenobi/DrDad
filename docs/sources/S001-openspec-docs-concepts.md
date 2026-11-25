# S001 - OpenSpec docs/concepts.md (change folder, artifacts, delta specs)

- Title: OpenSpec - Concepts (docs/concepts.md)
- Publisher: Fission-AI/OpenSpec repository (the project's own documentation)
- URL: https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/docs/concepts.md
- Fetched: 2026-11-25
- Published: undated (the file carries no date or version line)
- Read at: branch `main` on 2026-11-25. `package.json` on main reported version 2.2.0 the same day;
  the GitHub release record for tag v2.2.0 gives commit f1cd852f4edce22b8df9548a4df889172ca8ff25 and
  published_at 2026-11-24 (see S008). The file's own last-commit date was NOT established.
- Capture note: ASCII rendering of the sections that answer "what is a change on disk and what is a
  delta spec". Box-drawing diagrams are redrawn with ASCII; typographic dashes and arrows are replaced
  with `-` and `->`. Source excerpts are indented four spaces. Not the whole page.

## Two areas under openspec/

The page states that `openspec/specs/` is the source of truth (how the system currently behaves) and
`openspec/changes/` holds proposed modifications, one folder per change, containing artifacts plus
deltas; archiving merges the deltas into the specs.

## Specs (source of truth) - layout and format

    openspec/specs/
      auth/
        spec.md
      payments/
        spec.md

Spec format example given by the page:

    # Auth Specification

    ## Purpose
    Authentication and session management for the application.

    ## Requirements

    ### Requirement: User Authentication
    The system SHALL issue a JWT token upon successful login.

    #### Scenario: Valid credentials
    - GIVEN a user with valid credentials
    - WHEN the user submits login form
    - THEN a JWT token is returned
    - AND the user is redirected to dashboard

Key elements table (page's own terms):

| Element | Purpose |
|---------|---------|
| `## Purpose` | High-level description of this spec's domain |
| `### Requirement:` | A specific behavior the system must have |
| `#### Scenario:` | A concrete example of the requirement in action |
| SHALL/MUST/SHOULD | RFC 2119 keywords indicating requirement strength |

## Change structure (the page's own tree, redrawn)

    openspec/changes/add-dark-mode/
      proposal.md           # Why and what
      design.md             # How (technical approach)
      tasks.md              # Implementation checklist
      .openspec.yaml        # Change metadata (optional): schema, created, skip_specs,
                            #   retire_capabilities, plus your own x-* keys
      specs/                # Delta specs
        ui/
          spec.md           # What's changing in ui/spec.md

The page says each change has: Artifacts (documents that capture intent, design, tasks), Delta specs
(what is being added, modified, or removed), and Metadata (optional configuration for the change).
When archived, changes move to `changes/archive/`.

## Artifact flow

    proposal -> specs -> design -> tasks -> implement
    (why + scope) (what changes) (approach) (steps to take)

## Proposal example on THIS page

Note: the section names in this example differ from the tool's own template (see S002).

    # Proposal: Add Dark Mode

    ## Intent
    Users have requested a dark mode option ...

    ## Scope
    In scope:
    - Theme toggle in settings
    ...
    Out of scope:
    - Custom color themes (future work)

    ## Approach
    Use CSS custom properties for theming ...

## Tasks example

    # Tasks

    ## 1. Theme Infrastructure
    - [ ] 1.1 Create ThemeContext with light/dark state
    - [ ] 1.2 Add CSS custom properties for colors

Task guidance on the page: group under headings, hierarchical numbering (1.1, 1.2), state how each
task is verified, check tasks off as completed.

## Delta specs - "The Format" (page's own example)

    # Delta for Auth

    ## ADDED Requirements

    ### Requirement: Two-Factor Authentication
    The system MUST support TOTP-based two-factor authentication.

    #### Scenario: 2FA enrollment
    - GIVEN a user without 2FA enabled
    - WHEN the user enables 2FA in settings
    - THEN a QR code is displayed for authenticator app setup
    - AND the user must verify with a code before activation

    ## MODIFIED Requirements

    ### Requirement: Session Expiration
    The system MUST expire sessions after 15 minutes of inactivity.
    (Previously: 30 minutes)

    #### Scenario: Idle timeout
    - GIVEN an authenticated session
    - WHEN 15 minutes pass without activity
    - THEN the session is invalidated

    ## REMOVED Requirements

    ### Requirement: Remember Me
    (Deprecated in favor of 2FA. Users should re-authenticate each session.)

## Delta sections table (page's own terms)

| Section | Meaning | What Happens on Archive |
|---------|---------|-------------------------|
| `## ADDED Requirements` | New behavior | Appended to main spec |
| `## MODIFIED Requirements` | Changed behavior | Replaces existing requirement |
| `## REMOVED Requirements` | Deprecated behavior | Deleted from main spec; removing the last requirement retires the capability and deletes its spec file, when the change declares `retire_capabilities: true` |
| `## Purpose` | What a brand-new capability is for | Seeds the Purpose of the main spec being created; ignored when the spec already exists |

Observation (the capturer's, not the page's): this table does NOT list `## RENAMED Requirements`,
and the page's REMOVED example gives a parenthetical reason rather than the `**Reason**` /
`**Migration**` fields that S002 requires.

## Schema (artifact dependency graph) as shown on the page

    name: spec-driven
    artifacts:
      - id: proposal   generates: proposal.md      requires: []
      - id: specs      generates: specs/**/*.md    requires: [proposal]
      - id: design     generates: design.md        requires: [proposal]
      - id: tasks      generates: tasks.md         requires: [specs, design]

The page says: "Dependencies are enablers, not gates" - design can be skipped; specs can be written
before or after design.

## Archive (summary of the page's section)

Before: `openspec/changes/add-2fa/` with proposal.md, design.md, tasks.md, specs/auth/spec.md.
After: `openspec/changes/archive/2025-01-24-add-2fa/` with the same files, and
`openspec/specs/auth/spec.md` now including the merged requirements. The page lists three steps:
merge deltas (each ADDED/MODIFIED/REMOVED section applied to the corresponding main spec), move the
folder to `changes/archive/` with a date prefix, preserve all artifacts.

## Flow diagram command names on this page

The page's flow diagram still names the 1.x commands: `/opsx:propose` (core) or `/opsx:new`
(expanded), `/opsx:ff` / `/opsx:continue`, `/opsx:apply`, `/opsx:verify` (optional), archive.
(The repository README on main, read the same day, names the 2.x skills instead:
`/openspec-propose`, `/openspec-apply-change`, `/openspec-archive-change`.)

## Glossary entries relevant here

- Artifact: a document within a change (proposal, design, tasks, or delta specs)
- Change: a proposed modification to the system, packaged as a folder with artifacts
- Delta spec: a spec that describes changes (ADDED/MODIFIED/REMOVED) relative to current specs
- Source of truth: the `openspec/specs/` directory
