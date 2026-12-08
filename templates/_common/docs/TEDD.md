# Technical Experience Design (TEDD) - <experience>

Status: DRAFT
Security review: REQUIRED
<!-- REQUIRED | NOT-REQUIRED (<why>) | DONE <YYYY-MM-DD>. Decided in /design once the STACK is known;
     /design spawns security-agent when REQUIRED. /build REFUSES to start while this says REQUIRED.
     An experience is often legitimately NOT-REQUIRED - "local-only, no network, no user data" - but that
     is a DECISION with a reason, not an omission. It becomes REQUIRED the moment there is a leaderboard,
     an account, an upload, telemetry, or anything served over a network. -->
Release review: REQUIRED
<!-- REQUIRED | NOT-REQUIRED (<why>) | DONE <YYYY-MM-DD>
     /design (step 2d) asks you once the STACK is known. Default REQUIRED; an experience that is never
     released or deployed can be NOT-REQUIRED with a stated reason. deploy-agent turns it into DONE by
     pinning CURRENT, cited release and deployment guidance into "## Release decisions". doc-stats WARNs
     on it; it NEVER blocks /build. -->
<!-- For experiences: interactive / game / XR / infographic / simulation. DRAFT = /design is shaping the
     vision / requirements / architecture / epics. LOCKED = the design is the CONTRACT; /spec and /build
     implement it. Stories live in STORIES.md and tasks in TASKS.md - editable even while this is LOCKED.
     Flip DRAFT <-> LOCKED with /design or /proto on your confirmation. -->

## Experience vision
<what the experience is, the feel, the audience, the core interaction or loop - NOT the tech>
<!-- The vision is the yardstick for SCOPE. Every epic below names the vision clause it serves ("Serves:").
     An epic that serves no clause is not added quietly: either the human AMENDS the vision here, as a dated
     line ("- Amended YYYY-MM-DD (human): <new clause> - <why>"), or the epic goes to "## Deferred". -->

## Release decisions
<!-- Written by deploy-agent via /design. One dated [Snnn] citation per decision; secrets by NAME only.
     A secret, credential, permission or pinning decision is CITED from "## Security decisions", not
     restated here. -->

## Requirements
<!-- What the experience must deliver + constraints (platforms, input, performance feel). Stack-agnostic.
     New requirements come back here (via /design), not into STORIES.md. -->
- R1: <requirement>

## Epics  (lightweight - coarse feature groups; optional for small projects)
<!-- Each epic is a chunk of the experience (a mode, a system, a level-family). Stories in STORIES.md
     trace to an epic by tag, e.g. "(Epic E1)". /stories expands epics into stories. -->
<!-- E0 is Foundation (boilerplate and system concerns, built first). E1 is the MVP (the smallest set of
     features that does the project's one job end to end). E2 onward come after E1. -->
### E1: <epic title>
- Scope: <one or two lines>
- Serves: "<the exact words of the vision clause this epic serves, in double quotes>"

## Deferred (outside the Goal - recorded, not built)
<!-- Ideas and epics that do not serve the vision as written. Parking them here is a decision, and it is
     cheaper than an experience that grows one reasonable-sounding epic at a time. To build one, amend the
     vision first (a dated human line under "## Experience vision") and move it up into "## Epics". -->
- <idea or epic> - <why it is outside the vision> (YYYY-MM-DD)

## Versioning (the strategy - required before lock)
<!-- The architect-agent drafts this in /design step 4c; it is required before lock. Replace each
     value in angle brackets with the real one. -->
- Scheme: <semantic versioning or calendar versioning>
- Version file: <the single file that holds the current version>
- A bump means: <what a major, a minor and a patch are>
- Bumped when: <when the version is bumped and the changelog entry opened>

## Contracts (pin BEFORE locking - the architect-agent writes these)
<!-- The load-bearing decisions: data/state formats, core mechanic semantics (damage formulas, save-file
     layout, interaction rules), invariants. If two devs could implement it differently, pin it here -
     each with a WORKED EXAMPLE (concrete inputs -> exact expected outcome). -->
### C1: <name>
- **Decision:** <chosen option>
- **Format / signature:** <exact data shape / formula / rule>
- **Invariant(s):** <what must always hold>
- **Worked example:** <concrete values -> exact expected outcome>
- **Out of scope:** <deliberately not covered>

## Solution architecture (decided FIRST - /design step 2, before requirements and contracts)
<!-- Filled in /design STEP 2, before requirements and contracts: CLAUDE.md has no build/run command until
     an engine is chosen, so /build cannot verify anything, and the engine's docs cannot be ingested until
     it is known. /design proposes 2-3 engines/frameworks/platforms that FIT (it must not default to a
     favorite), YOU choose, and the choice + rationale go here. Then fill CLAUDE.md from the matching
     stack profile. -->- Chosen stack: <TBD>
- Rationale: <why it fits>
- Build / test / run: <filled from the chosen stack profile>

## Out of scope
- <not now>

<!-- Stories -> STORIES.md (managed by /stories).  Tasks -> TASKS.md (managed by /taskmap). -->
