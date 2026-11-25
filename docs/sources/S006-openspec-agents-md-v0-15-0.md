# S006 - OpenSpec legacy agent instructions (openspec/AGENTS.md at tag v0.15.0)

- Title: OpenSpec Instructions - openspec/AGENTS.md as shipped at tag v0.15.0 (the pre-1.0
  three-stage workflow: create proposal, implement, archive)
- Publisher: Fission-AI/OpenSpec repository
- URL: https://raw.githubusercontent.com/Fission-AI/OpenSpec/v0.15.0/openspec/AGENTS.md
- Fetched: 2026-11-25
- Published: 2025-11-14. Basis: the URL is pinned to tag v0.15.0, and the GitHub release record for
  that tag (https://api.github.com/repos/Fission-AI/OpenSpec/releases/tags/v0.15.0) gives
  published_at 2025-11-14T05:32:54Z. The file itself carries no date.
- Status of this file today: it does NOT exist on `main` (the same path on main returned HTTP 404
  on 2026-11-25); the 1.0 release removed `openspec/AGENTS.md` (S008, S009). This capture documents
  the LEGACY format, not the current one. v0.15.0 was chosen as a tagged pre-1.0 version; it is not
  the last 0.x release (0.23.0 is, per S008).
- Capture note: ASCII rendering of the sections on change layout, proposal structure and delta
  format. Trees redrawn in ASCII; typographic arrows and marks replaced. The fetcher strips
  angle-bracket placeholders: `<change-id>` and `<capability>` are the capturer's stand-ins for
  tokens that arrived empty. Source excerpts are indented four spaces. Best-practice and
  tool-selection sections are omitted.

## TL;DR Quick Checklist (source text)

    - Search existing work: `openspec spec list --long`, `openspec list`
    - Decide scope: new capability vs modify existing capability
    - Pick a unique `change-id`: kebab-case, verb-led (`add-`, `update-`, `remove-`, `refactor-`)
    - Scaffold: `proposal.md`, `tasks.md`, `design.md` (only if needed), and delta specs per
      affected capability
    - Write deltas: use `## ADDED|MODIFIED|REMOVED|RENAMED Requirements`; include at least one
      `#### Scenario:` per requirement
    - Validate: `openspec validate [change-id] --strict` and fix issues
    - Request approval: Do not start implementation until proposal is approved

## Three-Stage Workflow

Stage 1, Creating Changes - workflow (source text):

    1. Review `openspec/project.md`, `openspec list`, and `openspec list --specs` ...
    2. Choose a unique verb-led `change-id` and scaffold `proposal.md`, `tasks.md`, optional
       `design.md`, and spec deltas under `openspec/changes/<change-id>/`.
    3. Draft spec deltas using `## ADDED|MODIFIED|REMOVED Requirements` with at least one
       `#### Scenario:` per requirement.
    4. Run `openspec validate <change-id> --strict` and resolve any issues before sharing the
       proposal.

Skip a proposal for: bug fixes restoring intended behavior; typos, formatting, comments;
non-breaking dependency updates; configuration changes; tests for existing behavior.

Stage 2, Implementing Changes: read proposal.md, design.md (if it exists), tasks.md; implement
tasks sequentially; after all work is done set every task to `- [x]`; "Approval gate - Do not start
implementation until the proposal is reviewed and approved".

Stage 3, Archiving Changes (source text, arrow in ASCII):

    After deployment, create separate PR to:
    - Move `changes/[name]/` -> `changes/archive/YYYY-MM-DD-[name]/`
    - Update `specs/` if capabilities changed
    - Use `openspec archive <change-id> --skip-specs --yes` for tooling-only changes
    - Run `openspec validate --strict` to confirm the archived change passes checks

## Directory Structure (source tree, redrawn)

    openspec/
      project.md              # Project conventions
      specs/                  # Current truth - what IS built
        [capability]/         # Single focused capability
          spec.md             # Requirements and scenarios
          design.md           # Technical patterns
      changes/                # Proposals - what SHOULD change
        [change-name]/
          proposal.md         # Why, what, impact
          tasks.md            # Implementation checklist
          design.md           # Technical decisions (optional; see criteria)
          specs/              # Delta changes
            [capability]/
              spec.md         # ADDED/MODIFIED/REMOVED
        archive/              # Completed changes

## Proposal Structure (source text)

    1. Create directory: `changes/[change-id]/` (kebab-case, verb-led, unique)

    2. Write proposal.md:

    ## Why
    [1-2 sentences on problem/opportunity]

    ## What Changes
    - [Bullet list of changes]
    - [Mark breaking changes with **BREAKING**]

    ## Impact
    - Affected specs: [list capabilities]
    - Affected code: [key files/systems]

    3. Create spec deltas: `specs/[capability]/spec.md`

    ## ADDED Requirements
    ### Requirement: New Feature
    The system SHALL provide...

    #### Scenario: Success case
    - **WHEN** user performs action
    - **THEN** expected result

    ## MODIFIED Requirements
    ### Requirement: Existing Feature
    [Complete modified requirement]

    ## REMOVED Requirements
    ### Requirement: Old Feature
    **Reason**: [Why removing]
    **Migration**: [How to handle]

The file adds: if multiple capabilities are affected, create multiple delta files under
`changes/[change-id]/specs/<capability>/spec.md`, one per capability.

    4. Create tasks.md:

    ## 1. Implementation
    - [ ] 1.1 Create database schema
    - [ ] 1.2 Implement API endpoint

    5. Create design.md when needed - create it if any of the following apply; otherwise omit it:
    - Cross-cutting change (multiple services/modules) or a new architectural pattern
    - New external dependency or significant data model changes
    - Security, performance, or migration complexity
    - Ambiguity that benefits from technical decisions before coding

Minimal design.md skeleton sections: Context; Goals / Non-Goals; Decisions; Risks / Trade-offs;
Migration Plan; Open Questions.

## Spec File Format

Scenario formatting - correct form:

    #### Scenario: User login success
    - **WHEN** valid credentials provided
    - **THEN** return JWT token

Wrong forms named by the file: a bullet `- **Scenario: User login**`, bold `**Scenario**: User
login`, and a level-3 `### Scenario: User login`. "Every requirement MUST have at least one
scenario." Requirement wording: use SHALL/MUST for normative requirements.

## Delta Operations (source text)

    - `## ADDED Requirements` - New capabilities
    - `## MODIFIED Requirements` - Changed behavior
    - `## REMOVED Requirements` - Deprecated features
    - `## RENAMED Requirements` - Name changes

    Headers matched with `trim(header)` - whitespace ignored.

When to use ADDED vs MODIFIED (source text, lightly trimmed):

    - ADDED: Introduces a new capability or sub-capability that can stand alone as a requirement.
    - MODIFIED: Changes the behavior, scope, or acceptance criteria of an existing requirement.
      Always paste the full, updated requirement content (header + all scenarios). The archiver
      will replace the entire requirement with what you provide here; partial deltas will drop
      previous details.
    - RENAMED: Use when only the name changes. If you also change behavior, use RENAMED (name)
      plus MODIFIED (content) referencing the new name.

    Common pitfall: Using MODIFIED to add a new concern without including the previous text. This
    causes loss of detail at archive time.

Authoring a MODIFIED requirement: locate the existing requirement in
`openspec/specs/<capability>/spec.md`; copy the entire block from `### Requirement: ...` through its
scenarios; paste under `## MODIFIED Requirements` and edit; make the header text match exactly
(whitespace-insensitive) and keep at least one `#### Scenario:`.

Example for RENAMED (source text):

    ## RENAMED Requirements
    - FROM: `### Requirement: Login`
    - TO: `### Requirement: User Authentication`

## Troubleshooting (errors the file names)

- "Change must have at least one delta" - check `changes/[name]/specs/` exists with .md files and
  that files have operation prefixes (`## ADDED Requirements`).
- "Requirement must have at least one scenario" - scenarios must use `#### Scenario:` (4 hashtags).
- Silent scenario parsing failures - exact format required: `#### Scenario: Name`.

## Change ID Naming (source text)

    - Use kebab-case, short and descriptive: `add-two-factor-auth`
    - Prefer verb-led prefixes: `add-`, `update-`, `remove-`, `refactor-`
    - Ensure uniqueness; if taken, append `-2`, `-3`, etc.

## Multi-capability example (source tree, redrawn)

    openspec/changes/add-2fa-notify/
      proposal.md
      tasks.md
      specs/
        auth/
          spec.md   # ADDED: Two-Factor Authentication
        notifications/
          spec.md   # ADDED: OTP email notification

## CLI flags named by the file

`--json`, `--type change|spec`, `--strict` ("Comprehensive validation"), `--no-interactive`,
`--skip-specs` ("Archive without spec updates"), `--yes` / `-y`.
