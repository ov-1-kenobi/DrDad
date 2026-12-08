# Design - <project>

Status: DRAFT
<!-- DRAFT = /design is shaping requirements / architecture / epics. LOCKED = the design is the CONTRACT;
     /spec and /build implement against it. Stories live in STORIES.md and tasks in TASKS.md - those stay
     editable even while this is LOCKED (they implement the design, they do not redefine it). Flip DRAFT
     <-> LOCKED with /design or /proto on your confirmation. -->

Security review: REQUIRED
<!-- REQUIRED | NOT-REQUIRED (<why>) | DONE <YYYY-MM-DD>
     /design decides this once the STACK is known, and ASKS you. Default REQUIRED; a throwaway POC or a
     local-only tool can be NOT-REQUIRED with a stated reason. Anything that handles auth, user data,
     uploads, payments or is internet-facing stays REQUIRED.
     /build REFUSES to start while this says REQUIRED - because retrofitting auth and input handling after
     a dozen stories is how the insecure version ships. security-agent turns it into DONE by pinning
     CURRENT (<6 months old) framework and security guidance into "## Security decisions", with cited
     sources in SOURCES.md. -->

Release review: REQUIRED
<!-- REQUIRED | NOT-REQUIRED (<why>) | DONE <YYYY-MM-DD>
     /design (step 2d) asks you once the STACK is known. Default REQUIRED; a project that is never released
     or deployed can be NOT-REQUIRED with a stated reason. deploy-agent turns it into DONE by pinning
     CURRENT, cited release and deployment guidance into "## Release decisions". doc-stats WARNs on it;
     it NEVER blocks /build. -->

## Goal
<one paragraph: what this builds and why>
<!-- The Goal is the yardstick for SCOPE. Every epic below names the Goal clause it serves ("Serves:").
     An epic that serves no clause is not added quietly: either the human AMENDS the Goal here, as a dated
     line ("- Amended YYYY-MM-DD (human): <new clause> - <why>"), or the epic goes to "## Deferred". -->

## Security decisions
<!-- Written by security-agent (via /design) once the stack is known; each decision cites a source in
     SOURCES.md with its fetch date. Recency matters here more than anywhere else - guidance older than
     ~6 months may name a deprecated API or a library that has since had a CVE. Empty is fine ONLY when
     the header above says NOT-REQUIRED.
     ONE entry per decision: a later pass EDITS the entry it changes and moves the old wording to
     docs/archive/SECURITY-history.md. This section is what is in force now, not a log of reviews. -->

- <decision, the library/pattern chosen, and why - with [Snnn]>

## Release decisions
<!-- Written by deploy-agent via /design. One dated [Snnn] citation per decision; secrets by NAME only.
     A secret, credential, permission or pinning decision is CITED from "## Security decisions", not
     restated here. -->

## Requirements
<!-- What the system must do + constraints. Numbered, testable where possible. Stack-agnostic (describe
     WHAT, not the tech). New requirements always come back here (via /design), not into STORIES.md. -->
- R1: <requirement>

## Epics  (lightweight - coarse feature groups; optional for small projects)
<!-- Each epic is a chunk of work. Stories in STORIES.md trace to an epic by tag, e.g. "(Epic E1)".
     A small project can use a single epic or skip them. /stories expands epics into stories. -->
<!-- E0 is Foundation (boilerplate and system concerns, built first). E1 is the MVP (the smallest set of
     features that does the project's one job end to end). E2 onward come after E1. -->
### E1: <epic title>
- Scope: <one or two lines - what this epic covers>
- Serves: "<the exact words of the Goal clause this epic serves, in double quotes>"

## Deferred (outside the Goal - recorded, not built)
<!-- Ideas and epics that do not serve the Goal as written. Parking them here is a decision, and it is
     cheaper than a design that grows one reasonable-sounding epic at a time. To build one, amend the Goal
     first (a dated human line under "## Goal") and move it up into "## Epics". -->
- <idea or epic> - <why it is outside the Goal> (YYYY-MM-DD)

## Versioning (the strategy - required before lock)
<!-- The architect-agent drafts this in /design step 4c; it is required before lock. Replace each
     value in angle brackets with the real one. -->
- Scheme: <semantic versioning or calendar versioning>
- Version file: <the single file that holds the current version>
- A bump means: <what a major, a minor and a patch are>
- Bumped when: <when the version is bumped and the changelog entry opened>

## Contracts (pin BEFORE locking - the architect-agent writes these)
<!-- The load-bearing decisions: data formats, core-function semantics, invariants. The test: "could two
     reasonable devs implement this differently?" - then it MUST be pinned here, each with a WORKED
     EXAMPLE (dev models implement from examples; qa turns each example into the first unit test).
     A design with unpinned load-bearing contracts is NOT lock-ready. -->
### C1: <name>
- **Decision:** <chosen option>
- **Format / signature:** <exact data shape / byte layout / function signature + pre/post>
- **Invariant(s):** <what must always hold; crash-recovery rule>
- **Worked example:** <concrete input values -> operation -> exact expected output>
- **Out of scope:** <what this deliberately does not cover>

## Domain model (the shared nouns - pin BEFORE locking, the architect-agent writes these)
<!-- The entities the WHOLE system shares, pinned ONCE so every story builds the SAME shape instead of a
     dev-agent re-inventing "Page" per task. dev-agent builds against this; doc-stats -Findings cross-checks
     each pinned entity against what actually got built (the [domain] finding - COARSE and informative: a
     WARN, names only for now, so the detail is here to be USED, not forced). Keep it lean: the core
     entities, their fields, and the rules that must hold. Give each a `### <Name>` heading (that name is what
     the check looks for in the built surface). A pure CLI / algorithm with no persisted state: replace the
     entity below with exactly `None (no persisted domain).` and move on. -->
### <Entity>   (e.g. Page)
- **Fields:** <name: type, ...>   (e.g. Id: int, Slug: string, Title: string, Content: string, Status: Draft|Published)
- **Invariants:** <what must always hold>   (e.g. Slug is unique + lowercase + URL-safe; Content is sanitized HTML)
- **States:** <lifecycle, if any>   (e.g. Draft -> Published -> Archived)
- **Relates to:** <other entities>   (e.g. authored by a User; has many Image)

## Solution architecture (decided FIRST - /design step 2, before requirements and contracts)
<!-- Filled in /design STEP 2, before requirements and contracts. Not because early commitment is ideal,
     but because everything downstream needs it: CLAUDE.md has no Build/test command until a stack exists,
     so /build Gate 1 refuses to start and close-unit can verify nothing; the contracts above name real
     library types anyway; and the library docs cannot be ingested until the libraries are known - which
     is how one project shipped 16 compile errors from guessed API calls. /design proposes 2-3
     architectures that FIT the requirements (it must not default to a favorite), YOU choose, and the
     choice + rationale go here. Then fill CLAUDE.md's stack + build/test/run + placeholder +
     human-in-loop from the matching stack profile (templates/<stack>). -->- Chosen stack: <TBD>
- Rationale: <why it fits>
- Build / test / run: <filled from the chosen stack profile>

## Out of scope (for now)
- <explicitly not building yet>

<!-- Stories -> STORIES.md (managed by /stories).  Tasks -> TASKS.md (managed by /taskmap). -->
