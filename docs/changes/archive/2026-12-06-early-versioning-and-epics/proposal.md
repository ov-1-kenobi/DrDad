# Change: early-versioning-and-epics
Status: APPLIED 2026-12-06 (human)
Design: docs/DESIGN.md
Created: 2026-12-06

## Why
A project the kit scaffolds can reach `/stories` with no versioning strategy and with epics numbered and ordered by whatever the first design session produced. The cost shows later: the first release has no agreed version scheme (this kit's own CHANGELOG / VERSION / README banner rule had to be retro-fitted on 2026-11-25), and the boilerplate and system work (repo, build and test commands, CI, deployment, secrets handling, config, logging, the version file) is either forgotten or scattered through feature epics, so the first feature story lands on a project that cannot yet build, test or release. Fixing the shape early costs one section and two epics; fixing it late costs a re-numbering of STORIES and TASKS.

Two owners are named by the requester (2026-12-06): the `architect-agent` leads the layout of epics and stories and uses that layout to plan versioning, and a NEW CI/CD deployment agent, built like `security-agent` (online, dated cited sources, pinned decisions), handles the boilerplate and tells `/research` and `/corpus` what to gather for deployment. This proposal carries the requirements only; the scheme, the contents of E0, the agent's name and the enforcement points were settled with the owner on 2026-12-06 (see the DECIDED lines in R63 and R64).

## What changes

### ADDED R63
- [ ] R63: **A project sets its versioning strategy early, and when stories are used its epics start with E0 and E1, laid out by the architect.**
      Two rules, both for a project the kit scaffolds (this kit's own, already-numbered epics are
      untouched).
      (1) VERSIONING. Before the design can be locked, `/design` records a versioning strategy in DESIGN:
      the scheme (for example semantic versioning, or calendar versioning), the single file that holds
      the current version, what a bump means (what is a major, a minor, a patch), and when the version
      is bumped and the changelog entry is opened (the first story of a release, as in this kit's own
      CHANGELOG rule). The `architect-agent` DRAFTS it from the epic layout in rule (2) - E1 is the first
      release the scheme must name, later epics are the release train - and the owner chooses; the
      agent never fixes a scheme on its own. `/scaffold` creates the version file at the scheme's
      starting value and an empty changelog, so a version exists from the first commit.
      (2) EPICS. When a project uses stories (`docs/STORIES.md`), the `architect-agent` LEADS the epic
      layout - it proposes the epics and their order, the owner confirms each (the existing Goal check
      and pricing ask still apply), and `/stories` then expands them. Epics are numbered from zero.
      **E0 - Foundation (boilerplate and system concerns) always exists and is always built first**:
      the work every project needs before a feature can be built or released - repository and ignore
      rules, the real build and test commands in CLAUDE.md, secrets by name and `.env.example`,
      configuration, a logging and error baseline, the version file and changelog of rule (1), and the
      CI and deployment pieces that R64 pins. **E1 - MVP is the first epic that implements features**:
      the smallest set of features that makes the project do its one job end to end. Later epics (E2
      onward) come after E1. No feature story is written under E0, and no foundation story under E1
      onward. `/stories` refuses to expand a feature epic while E0 or E1 is missing from DESIGN, and
      says which one.
      DECIDED 2026-12-06 (owner): (a) there is NO default scheme - the architect proposes semver or
      calver from the project kind and the owner chooses for every project, recorded in DESIGN's
      versioning section; (d) the rule is enforced by `/stories` (it refuses to expand a feature epic
      while E0 or E1 is missing and names which) AND by `doc-stats` (a WARN for a missing E0 or E1, and
      for a feature story under E0 or a foundation story under E1 onward); `close-unit` is not changed.
      (b) there is NO fixed E0 list: the architect proposes E0 for each project from its design and the
      owner approves each E0 story; the architect works from a checklist (repository and ignore rules,
      build and test commands, secrets by name, configuration, logging and error baseline, version file
      and changelog, and where the project has them CI, deployment, a UI shell, a data store) and a
      checklist item left out is stated with its reason, so an omission is a recorded decision.
      (c) E0 is written by `/design` with the architect only; `/scaffold` creates just the version file
      and changelog stubs (rule 1) and no epic, since E0 depends on the stack, the security review and
      the release review, none of which exist at scaffold time.
      (e) every project, with or without stories, records its versioning strategy in one
      `## Versioning` section of DESIGN, required before lock: four lines - scheme, version file, what a
      bump means, when it bumps. With stories the architect drafts it from the epics; without them
      `/design` drafts it with the owner directly.
      (f) an existing project (brownfield, `/document`, or epics already numbered) adopts the
      rule FORWARD ONLY and is never renumbered: its epics keep their ids and order, the architect adds
      an E0 for the foundation work still missing, and a one-line note in DESIGN names which existing
      epic is the E1-equivalent; `doc-stats` accepts that note as satisfying the rule. Nothing already
      DONE is touched. The `## Versioning` section is still required before the project's next lock.
      (g) the order in `/design` is: stack (2), security review (2b), visual contract (2c), a NEW step 2d
      for R64's release review, requirements (3), then step 4 where the `architect-agent` lays out
      the epics and proposes E0 from the pinned security and release decisions, with the Goal check
      (4a) on every epic as today; the `## Versioning` section is drafted at the end of step 4, once
      E1 and the later epics exist; contracts (5) follow.
      All of R63's decisions are now taken; nothing is left OPEN for R63.

### ADDED R64
- [ ] R64: **A deployment agent pins current CI/CD guidance for the chosen stack, seeds E0, and says what to research.**
      A new agent (`deploy-agent`) is built on the
      pattern of `security-agent`: ONLINE (`web_search`, `ingest_url`, `search_datasheets`,
      `index_datasheets`), run by `/design` once the stack is known, before the epics are laid out. For
      THIS stack and THIS project's deployment target it finds the CURRENT (under about six months old)
      CI/CD and deployment conventions - the build and test pipeline the platform's own documentation
      now recommends, release and versioning automation, artifact and container handling, environment
      and secret injection (by NAME only, as the Secrets rule requires), and what is no longer
      recommended - and pins each as a dated, cited decision (a `[Snnn]` in `docs/SOURCES.md`) in a
      new DESIGN section, `## Release decisions`. It does not decide the target: whether the project
      deploys at all, and to where, is the owner's answer, asked once like the security review and
      recorded in a header line of the same kind (`Release review: REQUIRED | NOT-REQUIRED (<why>) |
      DONE <date>`; a header name and its gate are `/design` decisions). Its outputs are three, and it
      writes no application code: (1) the pinned decisions; (2) the BOILERPLATE LIST that seeds E0 - the
      pipeline file, the release script, the ignore and environment files - handed to the
      `architect-agent`, which turns it into E0 stories (the agent does not write stories); (3) a
      RESEARCH LIST - the specific questions and library or platform documents the corpus lacks for
      deployment, each phrased so `/research` can run it or `/corpus` can ingest it - which the owner
      approves before anything is fetched. If the agent cannot search (the `local-tools` server is not
      connected) it says so plainly and stops, exactly as `security-agent` does; it never relays
      deployment guidance written from memory.
      DECIDED 2026-12-06 (owner): (a) the agent is named `deploy-agent`; (c) `/build` does NOT refuse
      while the `Release review:` header says REQUIRED - `doc-stats` reports REQUIRED-and-not-done as a WARN
      only, because deployment is often settled after the first features exist.
      (a2) its model alias in `models.json` is `quality`, like `security-agent` (R58 pins every
      agent from one table, so the new agent is a row there).
      (b) the header is `Release review: REQUIRED | NOT-REQUIRED (<why>) | DONE <date>` and the section is
      `## Release decisions` (the owner chose the word Release over Deployment, because versioning and
      release automation are part of the agent's job; the agent stays `deploy-agent`). A new project
      starts REQUIRED, as security does; `doc-stats` WARNs when it is DONE with no cited sources and
      when it is REQUIRED and not done.
      (d) ownership is split by subject: `security-agent` owns every decision about a secret, a
      credential, a permission or the pinning of a third-party action or image, including how a
      pipeline receives them; `deploy-agent` owns the pipeline's shape (build, test, release,
      artifacts, environments) and CITES the `## Security decisions` entry instead of restating it. If
      no such entry exists, `deploy-agent` records a question for the owner and does not decide it.
      (e) which projects skip it: `/design` step 2d SUGGESTS per project kind and the owner confirms.
      A local-only script or tool, a library published nowhere and a throwaway proof of concept are
      suggested `NOT-REQUIRED (<why>)`; a web app or service, a published library or package, and
      anything with an artifact someone else installs are suggested REQUIRED. The suggestion is carried
      by the kind templates and is never applied without the owner's answer.
      (f) at apply time the R6 agent list and the R58 table each gain `deploy-agent` (a MODIFIED of
      each; the R58 count of agents goes from 18 to 19).
      (g) its citations are gated at `dad source-stats -StaleDays 180`, as security's are.
      All of R64's decisions are now taken; nothing is left OPEN for R64.

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: R63 (added), R64 (added)
Stories citing them: none
Tasks citing them: none
DONE work to review: none
No story covers: R63, R64
<!-- change-impact:end -->
