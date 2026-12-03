# Parked draft (owner, 2026-12-03) - NOT a /change proposal yet

Recorded verbatim from the owner's message of 2026-12-03. It is the owner's direction for multi-harness
support (it replaces the parked Copilot CLI parity group, see `copilot-cli-parity-S69-S72.md`). It is not
in `/change` format (no `MODIFIED R<n>` / `C<n>` sections), so `dad change-impact` would reject it; it
lives here, outside `docs/changes/`, until it is turned into one.
Gap noted by the orchestrator: the owner also spoke of making Antigravity work with the kit; the draft
below names Claude Code, OpenCode, Goose, Codex CLI and Copilot, and does not name Antigravity.

---

# Change: C# Core `dad` CLI & Multi-Harness Adapters

**Status:** Proposed  
**Slug:** `csharp-dad-cli-and-multi-harness`  
**Target Version:** `v0.65.0` (post-feature-complete)  
**Owner:** ov1kenobi  

---

## Why

`DrDad` (`v0.64.0`) already has high-value C# tooling in `local-tools` (`ApiSurface.cs`, `Rag.cs`, `Sensors.cs`, `HybridTools.cs`), deterministic PowerShell gates, and project templates, while its `dad` entrypoint and installation/hook wiring are tied to PowerShell scripts and Claude Code/Copilot conventions. Moving the core `dad` command entrypoint to C#-and emitting multi-harness configs for **Claude Code**, **OpenCode**, **Goose**, and **Codex CLI**-gives cross-platform ubiquity across Windows, macOS, and Linux, enables local Ollama workflows, and showcases portable agentic tooling for broader adoption and client/consulting work.

---

## What Changes

### 1. C# Core `dad` CLI (`dad-core` / Shared Library + NativeAOT or `dotnet tool`)
- **Consolidate core orchestration in C#:** Build a cross-platform C# CLI (`dad`) sharing code cleanly with `local-tools` (`ApiSurface`, `Rag`, `Sensors`, `HybridTools`) so config generation, doctor checks, harness execution, and guard/gate orchestration live in strongly typed C# rather than sprawling `.ps1` scripts.
- **Cross-platform launch shims:** Keep lightweight `dad` (Unix) and `dad.cmd` (Windows) entrypoints (or `dotnet tool` / NativeAOT binaries) so `dad` runs consistently across shells and operating systems.
- **Incremental PowerShell migration:** Keep existing `.ps1` scripts working via subprocess delegation during rollout while porting high-churn orchestration (`install`, `upgrade-project`, `dad-doctor`, guard/gate runners) into C#[cite: 1].

### 2. First-Class MCP & Multi-Harness Adapters
- **Standardize stdio MCP exposure:** Expose `local-tools` (`ApiSurface`, `Rag`, `Sensors`, `HybridTools`) over stdio MCP and wire it into `.mcp.json` and target harness configs[cite: 1].
- **Add `--harness` support (`claude`, `opencode`, `goose`, `codex`, `copilot`, `all`):** Emit harness-native files from single canonical sources in `global/` and `templates/`[cite: 1]:
  - Generate `AGENTS.md` alongside `CLAUDE.md` from `templates/*/PROFILE.md` and `_common/`[cite: 1].
  - Compile `global/commands/*.md` and `global/agents/*.md` into portable `SKILL.md` bundles plus Goose recipes / OpenCode definitions where helpful[cite: 1].
- **Generalize guards & gates:** Keep core guard and close-gate logic (`dad-guard`, `dad-loopguard`, `dad-status-guard`, `ratchet`, `close-unit`, `motion-check`, `proto-check`, `scan-secrets`) invoked deterministically through `dad` and thin per-harness hook shims[cite: 1].

### 3. Local Ollama Guardrails & Context Floor
- **Enforce `num_ctx` floor & diagnostics:** Extend `ollama-tuning` / `models.json` and `dad` doctor diagnostics to target `OLLAMA_HOST` / `localhost:11434` (for OpenCode and Goose) and warn/enforce a `>= 65536` context window floor for multi-step coding loops[cite: 1].

---

## Impact

- **New / Updated C# Projects:** `dad` C# CLI + shared library alongside `local-tools/local-tools.csproj`[cite: 1].
- **CLI & Adapter Surface:** `dad`, `dad.cmd`, `.mcp.json`, `models.json`, and generated `AGENTS.md` / `SKILL.md` / hook adapter outputs for Claude Code, OpenCode, Goose, and Codex CLI[cite: 1].
- **Verification:** Extend `test-kit.ps1` and `dad-gates-smoke.ps1` with cross-harness install/upgrade and MCP smoke checks[cite: 1].

---

## Non-Goals

- Building a custom terminal UI, model router, or low-level agent loop from scratch when harnesses like Claude Code, OpenCode, Goose, and Codex CLI already provide them.
- Rewriting every legacy `.ps1` script in one big-bang commit before hitting feature-complete on the current release.
- Maintaining separate hand-edited prompt trees per harness instead of generating from `global/` and `templates/`[cite: 1].

---

## Acceptance Criteria

1. `dad` runs cross-platform as a C# CLI/binary (with `dad` / `dad.cmd` shims as needed) and delegates or executes core kit commands cleanly[cite: 1].
2. Running `dad install --harness all` (or upgrading a project) generates valid `AGENTS.md`, `SKILL.md`, hook shims, and MCP configs for Claude Code, OpenCode, Goose, and Codex CLI[cite: 1].
3. `local-tools` (`ApiSurface`, `Rag`, `Sensors`) works over stdio MCP in Claude Code and at least one open-source harness (OpenCode or Goose) running against Ollama with `num_ctx >= 65536`[cite: 1].
4. Deterministic guard and close gates block disallowed changes consistently and pass `dad-gates-smoke.ps1` and `test-kit.ps1`[cite: 1].
