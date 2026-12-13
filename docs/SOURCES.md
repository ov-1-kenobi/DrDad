# Sources

<!-- The PROVENANCE LEDGER for everything in docs/sources/. Owned by /research.
     Why it exists: a corpus without provenance is the same failure as code without a build - six weeks
     later the design doc says "the market grew 14%" and nobody knows whether that came from a statistics
     office or a content farm. This file is what makes a research-backed design doc auditable.

     One row per captured source. `source-stats.cmd` checks the rows against the files on disk and against
     the citations in the design doc, and fails on anything that does not line up.

     TIER IS YOURS TO SET, NOT THE MODEL'S. It is the one judgement no script can make:
       primary   - the originating authority (the standard itself, the vendor's own API reference,
                   the agency that collected the data, the paper reporting the study)
       secondary - competent reporting ON a primary source (a good explainer, a trade publication)
       unknown   - captured but not yet assessed. Claims resting only on `unknown` get flagged.

     FETCHED vs PUBLISHED are different questions and both matter. `fetched` is when YOU pulled it;
     `published` is when the SOURCE was written. A 2019 article fetched this morning looks current and is
     not - that is the whole failure mode for framework and security guidance, where the pattern may since
     have been deprecated or the library may since have had a CVE. Put the page's publication or
     last-updated date in `published` (YYYY-MM-DD), or the literal word `undated` if the page truly has
     none. source-stats warns on cited sources published beyond its -StaleDays bar.

     Cite a source in DESIGN.md / TEDD.md as [S001]. Every citation must resolve to a row here. -->

| id | tier | fetched | title | url | published | tiered |
|------|-----------|------------|--------------------------------------------|--------------------------|------------|------------|
| S001 | primary | 2026-11-25 | OpenSpec docs/concepts.md - change folder, artifacts and delta-spec format (branch main, package 2.2.0) | https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/docs/concepts.md | undated | human 2026-11-25 |
| S002 | primary | 2026-11-25 | OpenSpec built-in spec-driven schema (schema.yaml) - proposal sections and delta-spec authoring rules (branch main, package 2.2.0) | https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/schemas/spec-driven/schema.yaml | undated | human 2026-11-25 |
| S003 | primary | 2026-11-25 | OpenSpec Conventions Specification - the project's own spec for change storage, header matching and renames (branch main) | https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/openspec/specs/openspec-conventions/spec.md | undated | human 2026-11-25 |
| S004 | primary | 2026-11-25 | OpenSpec validator source (validator.ts) - what openspec validate and --strict enforce on a delta (branch main, package 2.2.0) | https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/src/core/validation/validator.ts | undated | human 2026-11-25 |
| S005 | primary | 2026-11-25 | OpenSpec docs/cli.md - validate options, change-name rule, .openspec.yaml keys (branch main, package 2.2.0) | https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/docs/cli.md | undated | human 2026-11-25 |
| S006 | primary | 2026-11-25 | OpenSpec legacy agent instructions - openspec/AGENTS.md at tag v0.15.0 (pre-1.0 three-stage workflow; file no longer on main) | https://raw.githubusercontent.com/Fission-AI/OpenSpec/v0.15.0/openspec/AGENTS.md | 2025-11-14 | human 2026-11-25 |
| S007 | primary | 2026-11-25 | OpenSpec archived change 2025-08-19-adopt-delta-based-changes - proposal.md and its delta spec (origin of the delta format) | https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/openspec/changes/archive/2025-08-19-adopt-delta-based-changes/proposal.md | 2025-08-19 | human 2026-11-25 |
| S008 | primary | 2026-11-25 | OpenSpec CHANGELOG.md - version history 0.1.0 to 2.2.0, with release dates from the GitHub release records | https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/CHANGELOG.md | 2026-11-24 | human 2026-11-25 |
| S009 | primary | 2026-11-25 | OpenSpec docs/migration-guide.md - Migrating to OPSX (legacy three-command flow to the artifact-based flow) | https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/docs/migration-guide.md | undated | human 2026-11-25 |
| S010 | primary | 2026-11-25 | OpenSpec merge builder source (specs-apply.ts) and its delta parser - how each delta operation is merged into a main spec, the order, every refusal and its message (branch main; second half and parser read from package 2.2.0) | https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/src/core/specs-apply.ts | undated | human 2026-11-25 |
| S011 | primary | 2026-11-25 | OpenSpec archive command source (archive.ts) - pre-archive checks, flags, prompts, the write-and-move transaction and its rollback, archive naming (branch main, package 2.2.0) | https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/src/core/archive.ts | undated | human 2026-11-25 |
| S012 | primary | 2026-11-25 | OpenSpec CLI Archive Command Specification, with the specs-sync-skill and opsx-archive-skill specs - the project's own requirements for archive and sync (branch main) | https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/openspec/specs/cli-archive/spec.md | undated | human 2026-11-25 |
| S013 | primary | 2026-11-25 | OpenSpec shipped skill instructions for sync, archive and bulk archive (npm package 2.2.0), with docs/commands.md - the agent-driven merge and the cross-change conflict check | https://app.unpkg.com/@fission-ai/openspec@2.2.0/files/dist/core/templates/workflows/sync-specs.js | 2026-11-24 | human 2026-11-25 |

## Why each source was captured

<!-- One short paragraph per id: the QUESTION it answers. A source you cannot describe a use for is
     one you should not have captured - and source-stats reports sources that are never cited. -->

All nine were captured on 2026-11-25 for one question: "In OpenSpec, what does a CHANGE consist of on
disk, and what is the exact format of a DELTA SPEC (operations, headers, required content, validation),
and how did that change between versions?" - asked so that DrDad's planned `/change` command can model
its delta format on what OpenSpec specifies. All nine come from one publisher (the Fission-AI/OpenSpec
repository). Three `published` values are derived rather than printed on the page; each capture file's
header states the basis: S006 (release date of the tag in its URL), S007 (date prefix of the archive
folder in its URL), S008 (release date of its newest entry, 2.2.0).

- **S001** - The current folder layout of a change (`proposal.md`, `design.md`, `tasks.md`, optional
  `.openspec.yaml`, `specs/<capability>/spec.md`) and the delta format as the project's user docs
  present it. Captured because it is the project's own concept page; note that its proposal example
  (Intent / Scope / Approach) and its delta table (no RENAMED) disagree with S002.
- **S002** - The exact proposal sections (Why / What Changes / Capabilities / Impact) and the
  delta-operation rules (MODIFIED carries the full block, REMOVED carries Reason and Migration, RENAMED
  uses FROM:/TO:) in the current version. Captured because this file ships in the package and is the
  text the tool hands to the agent that writes the artifacts.
- **S003** - The delta rules stated as requirements in OpenSpec's own conventions spec: header-based
  identification, "complete modified requirement (not a diff)", the rename block, and an explicit
  From/To/Reason/Impact proposal format. Captured as the project's normative statement of its
  conventions; parts of it are visibly stale (see the capture).
- **S004** - What `openspec validate` actually enforces on a delta, at which severity, and what
  `--strict` changes. Captured because the code is the only source that separates errors from warnings.
- **S005** - How a change id must be formed in the current CLI (lowercase kebab-case), the `validate`
  option list, and the `.openspec.yaml` keys. Captured as the project's own CLI reference.
- **S006** - The same questions for the LEGACY (0.x) three-stage flow: change layout, which files are
  optional, Why / What Changes / Impact, the four delta headers, change-id naming. Captured from a
  tagged pre-1.0 version because the file was deleted from main at 1.0.
- **S007** - A real archived change from the project's own history, and the proposal that introduced
  the delta format: shows the proposal sections in practice and a delta file whose MODIFIED
  requirements are written out whole.
- **S008** - Which version each statement applies to: 0.x (three slash commands), 1.0.0 (OPSX,
  artifact-based), 2.0.0 (skills only), and the 1.x entries that tightened delta validation. Its 1.0.0
  entry calls MODIFIED "partial updates", which contradicts S002, S003, S004 and S006.
- **S009** - What changed between the legacy flow and OPSX, and that existing change folders and specs
  were carried over unchanged. Captured as the project's own migration guide.

S010 to S013 were captured on 2026-11-25 for a second question: "How does OpenSpec apply and
archive a change - what the archive step does to the main specs (how each delta operation is
merged, in what order), what is checked before archiving, what happens when a delta no longer
matches the current spec, where an archived change goes, and how sync differs from archive?" -
asked so that DrDad's planned apply step (merge an approved delta into a LOCKED design document,
then archive the change) can be pinned against what OpenSpec's merge guarantees and refuses. All
four come from the same publisher (the Fission-AI/OpenSpec repository and its npm package). S013's
`published` value is derived (the release date of the package version in its URL, per S008); its
capture header states the basis. Parts of S010 and all of S013 were read from the published 2.2.0
package build because the raw repository fetch cut those files short; each header says which part
came from where.

- **S010** - How each delta operation (RENAMED, REMOVED, MODIFIED, ADDED, in that order) is merged
  into `openspec/specs/<capability>/spec.md`, what a brand-new capability gets, and every
  condition under which the merge refuses, with the tool's message text. Also closes question 1's
  open point on the exact line syntax of REMOVED bullets and RENAMED `FROM:`/`TO:` lines. Captured
  because the code is the only source that states the refusals exactly.
- **S011** - What `openspec archive` checks before it merges (delta validation, the non-blocking
  proposal pass, incomplete tasks, confirmations, `--yes` / `--skip-specs` / `--no-validate`),
  whether the merge is all-or-nothing (preview build, validation of every rebuilt spec before any
  write, snapshots and rollback), and how the archive folder is named and moved. Captured as the
  implementation of the command.
- **S012** - The same behaviour stated as requirements in the project's own specs, plus the two
  skill specs for sync and archive. Captured as the normative statement; it contradicts itself on
  what declining the spec-update prompt does, and S011 shows which side the code takes.
- **S013** - What the AGENT is told to do for `/opsx:sync`, `/opsx:archive` and
  `/opsx:bulk-archive` in the current version: the merge is done by the agent editing the main
  spec, not by the CLI; whether a partial MODIFIED is still honoured there; and the only
  cross-change conflict check found (bulk archive, per capability file). Captured because these
  instructions, not the CLI, are the default workflow since 1.0.

## Open questions

<!-- Questions research has NOT answered yet. These are the next /research targets, and they belong here
     rather than in the design doc, which should only carry what is actually settled. -->

Settled on 2026-11-25 by the second pass, and removed from this list: how OpenSpec applies and
archives a change (S010 to S013); the exact line syntax of REMOVED and RENAMED entries (S010); at
what severity the proposal-level pass surfaces during `openspec archive` (S011: informative only,
human mode only, never blocking).

- **Left open by question 2 - which MODIFIED behaviour is intended for the agent-driven sync?** The
  CLI merge refuses a MODIFIED block that omits a scenario the main spec still has (S010). The
  shipped `openspec-sync-specs` instructions say BOTH that a MODIFIED block "carries the whole
  requirement" and that the agent should "Preserve scenarios/content not mentioned in the delta"
  and may add "a scenario without copying the entire requirement" (S013), while the
  specs-sync-skill spec says "replace the requirement in main spec with the delta version" (S012).
  Not established: which of these the maintainers intend, and what an agent actually does with a
  partial MODIFIED. Would be settled by: the pull request or issue that last edited the "Key
  Principle: Intelligent Merging" paragraph of the sync template, or a recorded run of the skill.
- **Left open by question 2 - is branch `main` ahead of package 2.2.0 in the files read only from
  the package?** The second half of `src/core/specs-apply.ts` (`writeUpdatedSpec`, `retireSpec`,
  `buildSpecSkeleton`), all of `requirement-blocks`, `spec-structure` and `constants`, and the
  three skill templates were read from the published 2.2.0 build, because the raw repository fetch
  cut them short. The first half of specs-apply.ts matched between the two. Would be settled by:
  a human opening those files on github.com, or a fetch route that does not strip markup.
- **Left open by question 2 - is there a CLI command that merges deltas WITHOUT archiving?** The
  2.2.0 package's `dist/commands/` and `dist/commands/workflow/` listings hold no sync or apply
  module, `docs/commands.md` documents sync only as an agent command, and the merge module exports
  no one-call apply function (S010, S013). The CLI entry file was not read. Would be settled by:
  `openspec --help` on 2.2.0, or `dist/cli/index.js`.
- **Left open by question 2 - what makes a REBUILT main spec fail validation?** `openspec archive`
  validates every rebuilt spec before writing any (S011), and the one message seen is "Spec must
  have at least one requirement" (S010). Not established: the full rule set of
  `validateSpecContent` (Purpose length, a scenario per requirement, and so on) and which of its
  findings are errors. Would be settled by: the `validateSpecContent` path of
  `src/core/validation/validator.ts` and `src/core/schemas/spec.schema.ts` (S004 summarized only
  the delta-spec rules of that file).
- **Left open by question 2 - what counts as a task, and the exact date format.** S011 calls
  `getTaskProgressForChange` and `formatLocalDate`; S012 gives the specified behaviour (tracked
  task files, `- [ ]` checkboxes, local calendar date `YYYY-MM-DD`) and S013 says only `x`/`X`
  marks count as complete. The two helper files (`src/utils/task-progress.ts`,
  `src/utils/date.ts`) were not read. Would be settled by: fetching those two files.
- **Left open by question 2 - specs and templates listed but not read:** the
  `opsx-bulk-archive-skill`, `cli-archive-instructions`, `opsx-apply-skill` and `opsx-verify-skill`
  specs, and the `apply-change` and `verify-change` templates. The bulk-archive behaviour here
  comes from the shipped template (S013), not from its spec. Would be settled by: fetching them.
- **Left open by question 1 - the delta spec TEMPLATE file.** `schemas/spec-driven/templates/spec.md`
  was not fetched; the delta rules here come from the schema's instruction text (S002), not from that
  template. Would be settled by: fetching that one file.
- **Left open by questions 1 and 2 - last-modified dates of the nine `undated` sources** (S001 to
  S005, S009, S010 to S012). They were read from branch `main` on 2026-11-25 (package 2.2.0,
  released 2026-11-24) but their own last-commit dates were not fetched, because the GitHub commits
  API returns committer names and e-mail addresses that would land in the docs corpus. Would be
  settled by: a human reading the file history on github.com.

### Topic of 2026-12-12 - reach of the kit: Qwen4-35B-A3B on Ollama and on Basalt, and OpenCode as a second harness

Proposed question set, waiting for the owner's confirmation; nothing has been fetched for these yet.
What the quick round of 2026-12-11 found is NOT in the corpus (it was read with the session's web
tools, and no source was captured), so every claim below still needs its source.

- **Q1 - Ollama and `qwen4:35b-a3b`.** From Ollama's own library page and release notes: the exact
  tags and quantisations, the size of each, the capabilities listed (tools, vision, thinking), the
  default context, and the minimum Ollama version that runs it. Settled by: the ollama.com library
  page for the model and the Ollama release notes on GitHub.
- **Q2 - Ollama behind Claude Code, as of now.** What Ollama documents for its Anthropic-compatible
  endpoint and for coding agents: the endpoint path, the context setting it recommends, how a
  thinking level is passed, and any stated limits (tool calls while streaming, images). Settled by:
  docs.ollama.com.
- **Q3 - the Qwen4-35B-A3B model card.** From the publisher: the licence, the tool-call format, the
  thinking levels and the guidance for each, the recommended sampling settings, the context length,
  and the memory figures it states. Settled by: the model card on Hugging Face or ModelScope and the
  Qwen repository.
- **Q4 - Basalt's server.** From Basalt's own documentation or source: the exact paths of its
  Anthropic-compatible and OpenAI-compatible endpoints, whether a key is required, the default
  host and port, whether it lists models, whether it serves embeddings, how the context limit is
  set and what it costs in memory, and how a tool call is constrained. Settled by: the Basalt
  repository (README, docs folder, the server source).
- **Q5 - Basalt on this machine.** Which cards and drivers Basalt supports, whether a 16 GB card
  runs a Qwen4-35B-A3B pack and at which quantisation, what happens to the part that does not fit
  (system memory or refusal), the Windows install steps, what its `doctor` checks, and what its
  changelog says about stability between 0.7 releases. Settled by: the Basalt repository
  (requirements, release notes, issues the maintainers answered).
- **Q6 - OpenCode's files on Windows.** The names, the locations and the precedence of its
  configuration, of its command files and of its agent files; which rules files it reads
  (`AGENTS.md`, and whether it reads `CLAUDE.md`, `.claude\commands` or `.mcp.json`); how an MCP
  server over stdio is declared and how its tools are named. Settled by: the OpenCode documentation
  site and the repository's configuration schema.
- **Q7 - OpenCode's sub-agents and permissions.** How a primary agent hands work to a named
  sub-agent, whether sub-agents nest, what limits apply, how a model and an effort are chosen per
  agent, and the permission model (which actions, shell patterns, per agent or global). Settled by:
  the OpenCode documentation on agents and permissions, and the source where the two disagree.
- **Q8 - OpenCode's hooks.** Which events a plugin receives, whether a plugin can refuse a tool
  call before it runs and can act when a turn ends, whether it can start an external process (the
  kit's gates are PowerShell scripts), which runtime a plugin needs, and whether there is a run
  mode with no person at the keyboard that a test suite can drive. Settled by: the OpenCode plugin
  documentation and the plugin type definitions in the repository.
- **Q9 - OpenCode's stability and licence.** The licence, the current version, the release
  cadence, and what the maintainers say about breaking changes to the configuration schema (the
  "V2" naming seen on 2026-12-11). Settled by: the repository's LICENSE, releases and any
  migration document.
