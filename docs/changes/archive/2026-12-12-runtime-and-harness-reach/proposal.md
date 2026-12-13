# Change: runtime-and-harness-reach
Status: APPLIED 2026-12-12 (human)
Design: docs/DESIGN.md
Created: 2026-12-12

## Why
The kit reaches one harness fully (Claude Code), one as a pilot (Copilot CLI) and one local model server (Ollama); a newer local model (Qwen4-35B-A3B), a second local model server (Basalt) and a third harness (OpenCode) would each widen who can run the DrDad loop and on what. The owner wants that work recorded now as ONE body of work for release 0.66.0 - the equivalent of an epic, in phases - so that it is picked up when 0.65.0 is released. A first reading on 2026-12-11 was made with web tools and captured no source, so this change makes the sourcing (questions Q1 to Q9 in `docs/SOURCES.md`) the first phase and writes every later phase as measure-first, the rule R37 (c) already holds a harness to.

## What changes

### ADDED R65
- [ ] R65: **Reach for 0.66.0 - a newer local model, a second local model server and a third harness - is
      built in FIVE PHASES, each gated on the one before, and none of them moves a default.** This
      requirement is the frame the four after it (R66 to R69) hang from; together they are the body of
      work of release 0.66.0, the equivalent of an epic. Three things stay exactly as they are whatever
      the phases find: Cloud is the default backend (R34), Claude Code is the default and reference
      harness (R1, R37), and Ollama is the default local model server and the one `local-tools` uses for
      embeddings and vision (R34). Everything below is OPT-IN and ADDITIVE, and `uninstall.ps1` removes
      whatever a phase installs (R37 (e)).
      (a) **Phase 0 - the sources.** The nine questions recorded in `docs/SOURCES.md` on 2026-12-12 (Q1 to
          Q9: Ollama and the model, Ollama behind Claude Code, the model card, Basalt's server, Basalt on
          this machine, OpenCode's files, its sub-agents and permissions, its hooks, its stability and
          licence) are worked through `/research`: one question per research-agent run, every source
          captured under `docs/sources/` with its ledger row, every source tiered by the owner with
          `dad source-tier`. What no source settles stays in `## Open questions`. Phase 0 ends when
          `dad source-stats` exits 0 and the owner has tiered every source.
      (b) **Phase 1 - the model on Ollama (R66).** The smallest step, on the model server the kit already
          has.
      (c) **Phase 2 - Basalt, tried by hand and then wired (R67).** A measurement first; the wiring only
          when the measurement passes.
      (d) **Phase 3 - OpenCode admitted or refused (R68).** The admission test of R37 (d), on the real
          binary.
      (e) **Phase 4 - OpenCode parity (R69).** Only when phase 3 admitted it.
      (f) **The order and the gates.** Phase 0 comes first. Phases 1, 2 and 3 do not depend on each other
          and are taken in that order unless the owner names another; phase 4 needs phase 3. A story of
          R66 to R69 states a fact about Ollama, the model, Basalt or OpenCode only when the fact is a
          captured source cited as `[Snnn]` or a measurement pinned in `## Contracts` with the version
          measured and the evidence; vendor documentation is a starting hypothesis, not a source of truth
          (R37 (c)). Each measurement's result enters the design as a contract through its own `/change`
          proposal, applied by the owner, before the stories that build on it are written.
      (g) **A phase may end in "no".** When a measurement shows that a model, a server or a harness cannot
          carry what its phase needs, the phase ends there: the finding goes into `## Out of scope` with
          the evidence, through a `/change`, and the later phases that needed it are not started. A
          recorded "no" is a result of the release, not a failure of it.
      (h) **The machine the measurements are made on** is the owner's: one NVIDIA RTX 5080 with 16 GB of
          video memory and 62 GB of system memory, Windows 11. Every measured figure is recorded with
          that machine named, and no figure is presented as holding for another card.

### ADDED R66
- [ ] R66: **Phase 1 - Qwen4-35B-A3B is offered as a manifest model on Ollama, after it has been MEASURED
      carrying the agent loop on this machine, and it is never made the default by this requirement.**
      (a) **Measured before it is listed.** With the Ollama version the model needs installed, a probe
          run through Claude Code in Local mode (R1) records: that the model loads at the kit's context
          size (`numCtx` in `models.json`); how much of it sits in video memory and how much in system
          memory; tokens per second on a fixed prompt; that a tool call round-trips; and that a NAMED
          sub-agent of the kit, launched with the Task tool, completes one small unit. The same fixed
          prompt is run on the kit's current `quality` and `coder` models, so the figures compare like
          with like. The result is pinned in a contract (R65 (f)).
      (b) **One manifest entry, nothing hand-written.** The model enters `models.json` as one entry
          (alias, `-cc` name, base tag, role, memory figure) and `sync-models.ps1` generates its
          Modelfile; no script gains a model name. Where the model needs a newer Ollama than the one
          installed, the entry says so in a new optional manifest field (the minimum server version), and
          `dad-doctor.ps1` reports an older server as a WARNING that names both versions - it does not
          fail the check, and `install.ps1` does not update Ollama without asking (R40).
      (c) **The thinking level is set where the measurement says it works.** How a thinking level
          reaches the model through Claude Code (a Modelfile parameter, a request field, or not at all)
          is one of the things (a) measures; the kit sets it in ONE place, generated from the manifest,
          and the documents state the level the measurement was made at.
      (d) **An honest listing.** If the model does not fit the card and runs partly from system memory,
          the manifest's memory figure and the README's model table say so with the measured speed. If
          the probe of (a) fails - no tool call, no sub-agent, or a load failure - the model is NOT
          added, and the finding is recorded as R65 (g) says.
      (e) **The same gates.** A local model gets no exception: R34 (b)'s statement that Local is the
          weakest backend stands until a full `/design -> /build -> close` has been completed on a
          local model without human repair, and this requirement does not claim one.

### ADDED R67
- [ ] R67: **Phase 2 - Basalt is a second LOCAL MODEL SERVER behind the Local mode, opt-in beside Ollama -
      tried by hand first, wired only when Claude Code is MEASURED driving it, and never a replacement
      for the Ollama that `local-tools` needs.** R34's modes say where the agent loop runs; this is a
      narrower choice inside Local mode (R34 (b)): which server on this machine answers
      `ANTHROPIC_BASE_URL`.
      (a) **The spike, by hand.** Before any kit file changes, one session records, against a named
          Basalt version: that it installs and starts on the owner's machine and what its own readiness
          check reports; the exact base URL and path at which Claude Code reaches its
          Anthropic-compatible endpoint, and whether a token is needed; that a tool call round-trips and
          a NAMED sub-agent completes one small unit (the probe of R66 (a)); the memory it uses at the
          kit's context size; tokens per second on R66 (a)'s fixed prompt, against Ollama serving the
          same model; and whether it serves embeddings. The result is pinned in a contract (R65 (f)).
          If Claude Code cannot drive it, the phase ends as R65 (g) says.
      (b) **The servers are a manifest, not a list in a script.** `models.json` gains a section naming
          the local model servers the kit knows (Ollama, and Basalt once measured): for each, its base
          URL, how its presence and version are read, and which models it serves under which name.
          `use-model`, `install.ps1`, `uninstall.ps1` and `dad-doctor.ps1` read that section. Ollama is
          the default wherever no server is named, so an existing install behaves as it does today.
      (c) **Selecting it.** `install.ps1 -Local` gains one optional parameter that names the server; with
          it absent the install is today's. `use-model` switches the model on the selected server and
          says which server it is talking to. A re-install keeps the selected server unless told
          otherwise, as C6 keeps the mode.
      (d) **Ollama stays.** `local-tools` reaches Ollama for embeddings and for `describe_image`
          independent of the agent loop (R34). Unless the spike measures Basalt serving embeddings AND a
          later change says to use them, selecting Basalt does not remove the need for Ollama and its
          embedding and vision models, and `dad-doctor.ps1` goes on checking them. Two servers holding
          models on one card at once is the case the documents warn about, with the measured memory.
      (e) **What the kit does not do.** It does not download a model pack without asking (the packs are
          tens of gigabytes); it does not generate a Modelfile for Basalt (the context size is the
          server's own setting, written in ONE place from the manifest); and on a card Basalt does not
          support, `dad-doctor.ps1` says so in a line and the install refuses the selection rather than
          falling back silently.
      (f) **Teardown symmetry (R37 (e)).** Whatever the selection writes - an env value, a start-up
          helper, a config file - `uninstall.ps1` removes, tested against a sandbox. The kit never
          uninstalls Basalt itself or deletes a model pack.

### ADDED R68
- [ ] R68: **Phase 3 - OpenCode is ADMITTED as a harness, or refused, by the admission test of R37 on the
      real binary; nothing is wired on the strength of its documentation.** R37 (a), (c), (d) and (e)
      apply unchanged: one guard and no fork, contracts measured and never assumed, sub-agent tool-call
      interception as a requirement, teardown symmetry.
      (a) **The measurement spike**, against a named OpenCode version on Windows, records and pins in a
          contract (R65 (f)): where its configuration, its command files and its agent files are read
          from, and in what precedence; which rules files it loads and whether it reads the kit's
          `CLAUDE.md`; how a stdio MCP server is declared, that `local-tools` is reachable, and the
          exact names its tools appear under; how a primary agent launches a NAMED sub-agent and
          whether sub-agents nest; which hook events a plugin receives with their payloads, whether a
          plugin can REFUSE a tool call before it runs and can act when a turn ends, and whether it can
          start `powershell.exe` (the guards are PowerShell and stay single-source); whether the
          payloads carry the working directory and a session id (the gate log of R38 (b) needs both);
          and whether there is a run mode with no person at the keyboard that `test-kit.ps1` can drive.
      (b) **The marker test decides (R37 (d)).** A NAMED custom sub-agent issues a unique string, and
          that string must be seen ARRIVING in the payload of the hook that can refuse the call. If it
          is not seen, OpenCode is not wired at all: lifecycle events alone do not pass, and the result
          is recorded as R65 (g) says.
      (c) **A route with no account (R37 (b)).** The spike confirms that OpenCode drives a model served
          by Ollama on this machine with the hooks still firing, so the Local resilience mode stays
          reachable under it; Basalt is tried the same way when R67 has shipped.
      (d) **The first wiring is the two gates and nothing else.** When the marker test passes,
          `install.ps1` gains an opt-in switch for OpenCode that leaves the Claude Code and Copilot CLI
          wiring untouched and wires `dad-guard.ps1` and `dad-loopguard.ps1` through a thin adapter in
          OpenCode's own plugin format. The adapter holds no gate logic: it passes the payload to the
          guard and returns the guard's decision in the shape OpenCode honours. `dad gates-smoke`
          (R38 (a)) proves both gates fire under it, and each load-bearing fact of the contract carries
          a `test-kit.ps1` case.
      (e) **A third harness makes the list a manifest.** C2 deferred a `harnesses.json` until a second
          harness beyond Claude Code justified it; OpenCode is that harness. The harnesses the kit knows
          (name, how its version is read, where its hooks file goes, the version its contract was
          measured against) move into one manifest that `install.ps1`, `uninstall.ps1`,
          `harness-versions.ps1` and `dad-doctor.ps1` read, and the version report of R40 lists
          OpenCode from it.

### ADDED R69
- [ ] R69: **Phase 4 - OpenCode PARITY: the DrDad loop, not only its two gates, runs under OpenCode -
      GENERATED from the Claude-side single source, never a second hand-kept copy.** It starts only when
      R68 admitted OpenCode, and R39's rules for Copilot CLI parity hold here word for word: measure
      first, no fork, explicit and additive and reversible, an honest boundary.
      (a) **Commands and agents are generated at install time.** `global\commands\*.md` and
          `global\agents\*.md` stay the only hand-edited source. The OpenCode install step writes
          OpenCode's command and agent files FROM them: the frontmatter translated to OpenCode's fields
          (description, mode, the model pin of R58, the tool list as OpenCode's permission rules), the
          argument placeholder mapped, and the tool names in the text rewritten to the names measured in
          R68 (a). A generated file says in its first lines that it is generated and from which file. A
          `test-kit.ps1` case regenerates into a sandbox and fails when a command or an agent of
          `global\` has no generated counterpart, or when a generated file names a tool or an agent that
          does not exist under OpenCode.
      (b) **The Task-tool wording is translated, not rewritten by hand.** The kit's commands tell the
          orchestrator to launch `*-agent` sub-agents with the Task tool by exact name. The generator
          maps that instruction to OpenCode's own way of launching a named sub-agent (measured in
          R68 (a)); the agent names do not change.
      (c) **`local-tools` is reachable per project without a machine path in a committed file.** The
          project's MCP entry for OpenCode is written by `new-project.ps1` and `upgrade-project.ps1`
          from the same placeholder the `.mcp.json` template uses, and the dev-path placeholder rule and
          its move-safety case still hold.
      (d) **The gates and their evidence travel.** The Stop guard, the loop guard, the gate log
          (R38 (b)) and `dad gates-smoke` work under OpenCode from the same scripts; `close-unit`,
          `doc-stats` and every other `dad` verb are harness-independent already and are not changed.
          A `[feel]` sign-off is still typed by a person at a console (R55): no OpenCode permission
          rule or plugin answers it.
      (e) **An honest boundary.** Whatever the measurement shows OpenCode cannot do - for example a
          gate that cannot refuse a turn ending, or a sub-agent that cannot be pinned to a model - is
          recorded in `## Out of scope` with the evidence, and the README's harness table states it.
          Partial parity that says so beats claimed parity that fails silently (R39 (d)).
      (f) **Teardown and documents.** `uninstall.ps1` removes every generated file and the plugin,
          tested against a sandbox; README, GUIDE and CHEATSHEET name the OpenCode switch, the version
          its contract was measured against, and what is and is not at parity.

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: R65 (added), R66 (added), R67 (added), R68 (added), R69 (added)
Stories citing them: none
Tasks citing them: none
DONE work to review: none
No story covers: R65, R66, R67, R68, R69
<!-- change-impact:end -->
