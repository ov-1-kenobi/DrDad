# S002 - OpenSpec built-in `spec-driven` schema (authoring rules the tool hands to the agent)

- Title: OpenSpec - schemas/spec-driven/schema.yaml (default workflow schema: proposal, specs, design, tasks)
- Publisher: Fission-AI/OpenSpec repository (shipped inside the npm package; `package.json` lists
  `schemas` under `files`)
- URL: https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/schemas/spec-driven/schema.yaml
- Sibling file also read (same fetch date, same branch):
  https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/schemas/spec-driven/templates/proposal.md
- Fetched: 2026-11-25
- Published: undated (the file has `version: 1`, which is the schema's own version, not a date)
- Read at: branch `main` on 2026-11-25 (package version 2.2.0 on main; see S008 for release dates).
- Capture note: ASCII rendering of the parts that define the proposal sections and the delta-spec
  rules. Source text is indented four spaces. The tasks/design instructions are summarized, not
  reproduced. Typographic arrows replaced with `->`.
- Fetch defect to know about: the fetcher strips anything in angle brackets, so every placeholder in
  the source arrived empty (for example the source's path arrived as `specs//spec.md`). Wherever
  this capture shows `<name>`, `<capability>`, `<description>` or `<root>`, that token is the
  capturer's stand-in for a stripped placeholder, NOT the source's literal spelling. `<root>` stands
  for the store-aware planning root the source calls `planningHome.root`. Check the original before
  quoting a placeholder name.

## Header

    name: spec-driven
    version: 1
    description: Default OpenSpec workflow - proposal -> specs -> design -> tasks

## Artifact list (ids, outputs, dependencies)

| id | generates | template | requires |
|----|-----------|----------|----------|
| proposal | `proposal.md` | proposal.md | (none) |
| specs | `specs/**/*.md` | spec.md | proposal |
| design | `design.md` | design.md | proposal |
| tasks | `tasks.md` | tasks.md | specs, design |

Apply block: `requires: [tasks]`, `tracks: tasks.md`.

## proposal - instruction (sections)

    Sections:
    - **Why**: 1-2 sentences on the problem or opportunity. What problem does this solve? Why now?
    - **What Changes**: Bullet list of changes. Be specific about new capabilities, modifications,
      or removals. Mark breaking changes with **BREAKING**.
    - **Capabilities**: Identify which specs will be created or modified:
      - **New Capabilities**: List capabilities being introduced. Each becomes a new
        `specs/<name>/spec.md`. Name each capability for a durable system behavior (for example,
        `user-auth`), not the work in this change (for example, `add-login-endpoint`). ... Use
        kebab-case for path segments you introduce ...
      - **Modified Capabilities**: List existing capabilities whose REQUIREMENTS are changing.
        Only include if spec-level behavior changes (not just implementation details). Each needs
        a delta spec file. Use the exact existing path under `openspec/specs/`. Leave empty if no
        requirement changes.
    - **Impact**: Affected code, APIs, dependencies, or systems.

Further statements in the proposal instruction (paraphrased closely):

- The Capabilities section "creates the contract between proposal and specs phases"; each capability
  listed needs a corresponding spec file.
- Every change must either declare at least one capability (new or modified) or explicitly opt out:
  `openspec validate` rejects a change with zero deltas unless the change's `.openspec.yaml` sets
  `skip_specs: true`. Use that only when no spec-level behavior changes (pure refactor, tooling,
  docs). "Do not invent a requirement just to satisfy validation."
- Keep it concise (1-2 pages); focus on the why, not the how (how belongs in design.md).

## proposal template (sibling file templates/proposal.md, complete)

    # Proposal

    ## Why

    ## What Changes

    ## Capabilities

    ### New Capabilities

    - `<name>`: <description>

    ### Modified Capabilities

    - `<name>`: <description>

    ## Impact

(The fetch stripped the template's angle-bracket placeholders and HTML comments; the two list items
arrived as an empty code span followed by a colon. `<name>` / `<description>` above are the
capturer's stand-ins for the stripped placeholders, not the source's literal text.)

## specs - instruction (delta rules)

File placement:

- One spec file per capability listed in the proposal's Capabilities section.
- New capabilities: `specs/<capability>/spec.md` using the exact path from the proposal; newly
  introduced path segments must be kebab-case.
- Modified capabilities: the exact existing path from `openspec/specs/<capability>/` when creating
  the delta at `specs/<capability>/spec.md`. "Do not move or rename the capability."
- There must be at least one spec file unless `.openspec.yaml` sets `skip_specs: true`.

Delta operations (source text):

    Delta operations (use ## headers):
    - **ADDED Requirements**: New capabilities
    - **MODIFIED Requirements**: Changed behavior - MUST include full updated content
    - **REMOVED Requirements**: Deprecated features - MUST include **Reason** and **Migration**
    - **RENAMED Requirements**: Name changes only - use FROM:/TO: format

Format requirements (source text, lightly trimmed):

    - Each requirement: `### Requirement: <name>` followed by description
    - Use SHALL/MUST for normative requirements (avoid should/may)
    - Each scenario: `#### Scenario: <name>` with WHEN/THEN format
    - **CRITICAL**: Scenarios MUST use exactly 4 hashtags (`####`). Using 3 hashtags or bullets
      will fail silently.
    - Every requirement MUST have at least one scenario.
    - Every scenario MUST have a WHEN/GIVEN step (its trigger) and a THEN step (its outcome). A
      scenario with only AND lines or plain prose still counts as a scenario, but
      `openspec validate` flags it as a warning: normal validation still passes, but
      `openspec validate --strict` fails on it.
    - Keep each requirement's description (the text between `### Requirement:` and its first
      scenario) to 500 characters or fewer. `openspec validate` flags longer descriptions in ADDED
      requirements and in the main spec. This is a warning: normal validation still passes, but
      `openspec validate --strict` fails on it. ... Under MODIFIED, keep the existing requirement
      block whole; never split, trim or rewrite existing text just to meet the length.

(`<name>` in the two header formats is again a stand-in for a placeholder the fetch stripped.)

`## Purpose` on a delta (paraphrased closely):

- New capabilities only: the delta's first section is `## Purpose`, one or two sentences (50+
  characters, or `openspec validate --strict` reports it as too brief). Archive copies it into the
  main spec it creates; without it the new main spec gets a `TBD ... Update Purpose after archive`
  placeholder.
- Do NOT add `## Purpose` to a delta for an existing capability; the existing one is authoritative
  and the delta's is ignored. To change an existing Purpose, edit the main spec directly.

MODIFIED requirements workflow (source text):

    MODIFIED requirements workflow:
    1. Locate the existing requirement in <root>/openspec/specs/<capability>/spec.md
    2. Copy the ENTIRE requirement block (from `### Requirement:` through all scenarios)
    3. Paste under `## MODIFIED Requirements` and edit to reflect new behavior
    4. Ensure header text matches exactly (whitespace-insensitive)

    Common pitfall: Using MODIFIED with partial content loses detail at archive time.
    If adding new concerns without changing existing behavior, use ADDED instead.

Example given by the schema (a new capability, so its first section is `## Purpose`):

    # Spec Delta

    ## Purpose

    Lets users take their data out of the product in a portable format.

    ## ADDED Requirements

    ### Requirement: User can export data
    The system SHALL allow users to export their data in CSV format.

    #### Scenario: Successful export
    - **WHEN** user clicks "Export" button
    - **THEN** system downloads a CSV file with all user data

    ## REMOVED Requirements

    ### Requirement: Legacy export
    **Reason**: Replaced by new export system
    **Migration**: Use new export endpoint at /api/v2/export

## design - instruction (summary)

Create `design.md` only if any apply: cross-cutting change or new architectural pattern; new
external dependency or significant data-model change; security, performance, or migration
complexity; ambiguity that benefits from technical decisions before coding. Sections: Context,
Goals / Non-Goals, Decisions, Risks / Trade-offs, Migration Plan, Open Questions.

## tasks - instruction (summary)

Tracked tasks are checkboxes `- [ ] X.Y Task description` grouped under `##` numbered headings; a
box holding only `x` (any case, any spacing) counts as done; every other marker reads as
unfinished; a line with no checkbox is not tracked. Each task must state how completion is
verified. Example:

    # Tasks

    ## 1. Setup

    - [ ] 1.1 Create new module structure and verify expected files are present
    - [ ] 1.2 Add dependencies to package.json and verify package installation succeeds
