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
| S014 | primary | 2026-12-13 | Ollama library page for qwen4:35b-a3b - capability badges, its mlx and llamacpp variants with layers, sizes and quantisation, and the readme (thinking levels, 1M context, licence) | https://ollama.com/library/qwen4:35b-a3b | 2026-12-12 | human 2026-12-13 |
| S015 | primary | 2026-12-13 | Ollama library qwen4 tags page - the eight tags with digest, size, context window and input type | https://ollama.com/library/qwen4/tags | 2026-12-12 | human 2026-12-13 |
| S016 | primary | 2026-12-13 | Ollama release v0.40.21 (GitHub release notes) - announces Qwen4-35B-A3B | https://github.com/ollama/ollama/releases/tag/v0.40.21 | 2026-12-04 | human 2026-12-13 |
| S017 | primary | 2026-12-13 | Ollama release v0.40.22 (GitHub release notes) - Qwen4 thinking levels in ollama run, launch-with-Claude context size | https://github.com/ollama/ollama/releases/tag/v0.40.22 | 2026-12-05 | human 2026-12-13 |
| S018 | primary | 2026-12-13 | Ollama docs - Context length (VRAM-based default context, OLLAMA_CONTEXT_LENGTH) | https://docs.ollama.com/context-length | undated | human 2026-12-13 |
| S020 | primary | 2026-12-13 | Ollama docs - Anthropic compatibility: /v1/messages, Claude Code env vars, supported fields and events, thinking and effort mapping, not-supported and partial-support lists | https://docs.ollama.com/api/anthropic-compatibility | undated | human 2026-12-13 |
| S021 | primary | 2026-12-13 | Ollama docs - Claude Code integration: ollama launch claude, 64k+ context advice, --yes non-interactive run, manual env setup, direct cloud | https://docs.ollama.com/integrations/claude-code | undated | human 2026-12-13 |
| S022 | primary | 2026-12-13 | Ollama docs - Thinking: /api/show thinking values and default, the think field (bool, null, model-defined level string) | https://docs.ollama.com/capabilities/thinking | undated | human 2026-12-13 |
| S023 | primary | 2026-12-13 | Ollama docs - API reference POST /api/chat: body and response fields, the think parameter (child attributes collapsed in the capture) | https://docs.ollama.com/api/chat | undated | human 2026-12-13 |
| S024 | primary | 2026-12-13 | Ollama docs - Tool calling (abridged): single, parallel, agent loop, tool calling with streaming on /api/chat | https://docs.ollama.com/capabilities/tool-calling | undated | human 2026-12-13 |
| S026 | primary | 2026-12-13 | Qwen4-35B-A3B model card (Qwen team, Hugging Face README.md): licence apache-2.0, parameter breakdown incl. 20B n-gram embedding and 2B MTP, 1,048,576 context, sampling sets, reasoning_effort levels, output-length advice | https://huggingface.co/Qwen/Qwen4-35B-A3B/raw/main/README.md | 2026-12-07 | human 2026-12-13 |
| S027 | primary | 2026-12-13 | Qwen4-35B-A3B config.json and generation_config.json (Qwen team, Hugging Face): max_position_embeddings, n-gram and MTP settings, shipped default sampling | https://huggingface.co/Qwen/Qwen4-35B-A3B/raw/main/config.json | undated | human 2026-12-13 |
| S028 | primary | 2026-12-13 | Qwen4-35B-A3B README-tokenizer.md (Qwen team, Hugging Face): reference chat encoder, tool-call parsing helpers, compat-template caveats (think tags stripped by the fetch) | https://huggingface.co/Qwen/Qwen4-35B-A3B/raw/main/README-tokenizer.md | undated | human 2026-12-13 |
| S029 | primary | 2026-12-13 | Qwen4-35B-A3B tokenizer-compat/chat_template.jinja (Qwen team, Hugging Face): tools block, tool_call/function/parameter format, tool role, think tags, reasoning_effort and preserve_thinking handling | https://huggingface.co/Qwen/Qwen4-35B-A3B/blob/main/tokenizer-compat/chat_template.jinja | 2026-12-03 | human 2026-12-13 |
| S030 | secondary | 2026-12-13 | Hugging Face Hub record of Qwen/Qwen4-35B-A3B (excerpt): created/lastModified, licence tag, safetensors parameter total 56,823,261,843, file list | https://huggingface.co/api/models/Qwen/Qwen4-35B-A3B | 2026-12-08 | human 2026-12-13 |
| S032 | primary | 2026-12-13 | Basalt README.md - what it is, requirements, quick start (port 8080 config, /health, /v1/chat/completions example), model table, licence MIT | https://raw.githubusercontent.com/jesdga95/basalt/main/README.md | undated | human 2026-12-13 |
| S033 | primary | 2026-12-13 | Basalt docs/running.md (excerpt) - start-up and /health, slots and the KV pool, session-affinity headers, which listener serves the Anthropic paths, KV RAM figures, memory floors | https://raw.githubusercontent.com/jesdga95/basalt/main/docs/running.md | undated | human 2026-12-13 |
| S034 | primary | 2026-12-13 | Basalt docs/configuration/index.md (excerpt) - server options (host 127.0.0.1, port 8080, api-key, grammar, gbnf-grammar), max-context default 8192 and kv types, slots and kv-pool | https://raw.githubusercontent.com/jesdga95/basalt/main/docs/configuration/index.md | undated | human 2026-12-13 |
| S035 | primary | 2026-12-13 | Basalt docs/configuration/models.md - models and the router: /v1/models statuses and context_length, model naming, queue limits, Anthropic error shape on /v1/messages | https://raw.githubusercontent.com/jesdga95/basalt/main/docs/configuration/models.md | undated | human 2026-12-13 |
| S036 | primary | 2026-12-13 | Basalt docs/configuration/sampling.md - sampling and thinking fields, Anthropic thinking.budget_tokens, logprobs on three APIs, /v1/answer_now, /props detection, raw grammars vs the tool grammar | https://raw.githubusercontent.com/jesdga95/basalt/main/docs/configuration/sampling.md | undated | human 2026-12-13 |
| S037 | primary | 2026-12-13 | Basalt serve/handler.py (excerpt) - route tables (POST routes, 501 families incl. /v1/embeddings, /v1/v1 alias), Host/Origin checks, API-key check, serve() defaults | https://raw.githubusercontent.com/jesdga95/basalt/main/serve/handler.py | undated | human 2026-12-13 |
| S038 | primary | 2026-12-13 | Basalt docs/models/qwen4-35b-a3b.md (excerpt) - the NVFP4 and MXFP8 packs, the community STQ packs for 16/12/8 GB cards, settings, memory and cards (experts that do not fit stay in RAM) | https://raw.githubusercontent.com/jesdga95/basalt/main/docs/models/qwen4-35b-a3b.md | undated | human 2026-12-13 |
| S039 | primary | 2026-12-13 | Basalt docs/platforms.md (excerpt) - supported OS/GPU (Blackwell sm_120/121), CUDA 13 and Python 3.12+, release archives and their needs (R580+ driver, cuBLAS 13, uv), Windows limitations, building on Windows | https://raw.githubusercontent.com/jesdga95/basalt/main/docs/platforms.md | undated | human 2026-12-13 |
| S040 | primary | 2026-12-13 | Basalt basalt doctor source - src/program/cli/doctor.cpp, with excerpts of doctor_run.cpp and serve/doctor.py: driver, GPU compute capability, cuBLAS, Python and uv.lock packages, model files, port | https://raw.githubusercontent.com/jesdga95/basalt/main/src/program/cli/doctor.cpp | undated | human 2026-12-13 |
| S041 | primary | 2026-12-13 | Basalt docs/changelog/index.md - versioning policy (0.x, patch releases may rename or remove flags, no shims) and the release table 0.1.0 to 0.7.3 | https://raw.githubusercontent.com/jesdga95/basalt/main/docs/changelog/index.md | 2026-12-10 | human 2026-12-13 |
| S042 | primary | 2026-12-13 | Basalt docs/changelog/0.7.3.md (excerpt, contributor names removed) - STQ packs for 12 and 16 GB cards, Windows exit-hang fixes, Upgrading | https://raw.githubusercontent.com/jesdga95/basalt/main/docs/changelog/0.7.3.md | 2026-12-10 | human 2026-12-13 |
| S043 | primary | 2026-12-13 | Basalt docs/changelog/0.7.2.md (excerpt, contributor names removed) - 8-bit Qwen4 pack, experts-in-RAM decode fix, stability fixes, Windows items, Upgrading (--max-running default 1), Known issues | https://raw.githubusercontent.com/jesdga95/basalt/main/docs/changelog/0.7.2.md | 2026-12-08 | human 2026-12-13 |
| S044 | primary | 2026-12-13 | OpenCode docs - Config (V2): opencode.json(c) locations incl. Windows %ProgramData%\opencode and HKLM policy key, merge order and precedence, top-level keys | https://opencode.ai/docs/config/ | undated | human 2026-12-13 |
| S045 | primary | 2026-12-13 | OpenCode docs - Instructions (rules page): AGENTS.md scope and order, CLAUDE.md fallback, instructions array | https://opencode.ai/docs/rules/ | undated | human 2026-12-13 |
| S046 | primary | 2026-12-13 | OpenCode docs - Commands: Markdown command files, locations, frontmatter fields, $ARGUMENTS and positions, loading precedence | https://opencode.ai/docs/commands/ | undated | human 2026-12-13 |
| S047 | primary | 2026-12-13 | OpenCode docs - Agents: Markdown agent files, locations, frontmatter/JSON fields, modes, built-ins, permissions, merging | https://opencode.ai/docs/agents/ | undated | human 2026-12-13 |
| S048 | primary | 2026-12-13 | OpenCode docs - MCP servers: mcp.servers local (stdio) and remote declaration, fields, timeouts, tool naming <server>_<tool> | https://opencode.ai/docs/mcp-servers/ | undated | human 2026-12-13 |
| S049 | primary | 2026-12-13 | OpenCode configuration JSON Schema (excerpt: agents, commands, instructions, mcp, permissions; V1 keys marked deprecated) | https://opencode.ai/config.json | undated | human 2026-12-13 |
| S050 | primary | 2026-12-13 | OpenCode docs - Permissions (V2): rule fields, last-match-wins, wildcards, action/resource table (shell, subagent, edit, MCP), shell scanner, default and built-in agent policies, global vs agent rules, approvals | https://opencode.ai/docs/permissions/ | undated | human 2026-12-13 |
| S051 | primary | 2026-12-13 | OpenCode docs - Tools: every built-in tool and the permission action it checks; the subagent tool (background child session, sessionID, nesting depth one) | https://opencode.ai/docs/tools/ | undated | human 2026-12-13 |
| S052 | primary | 2026-12-13 | OpenCode docs - Models (excerpt): model selection per session/run/agent/command, #variant for reasoning effort, variants and capabilities.reasoning, selector syntax, Ollama discovery | https://opencode.ai/docs/models/ | undated | human 2026-12-13 |
| S053 | primary | 2026-12-13 | OpenCode docs - Policies (excerpt): binary hard-deny statements above permissions, tool.use <action>:<value> incl. subagent and shell, precedence from MDM/system down to project | https://opencode.ai/docs/policies/ | undated | human 2026-12-13 |
| S054 | primary | 2026-12-13 | OpenCode docs - Migrate from V1 (excerpt): permission action renames (bash->shell, task->subagent), agent field renames, Agent files and Command files rules, subagent_depth under experimental | https://opencode.ai/docs/migrate-v1/ | undated | human 2026-12-13 |
| S056 | primary | 2026-12-13 | OpenCode docs - Build > Plugins > Server (excerpt, V2): setup/cleanup lifecycle, ctx.location, permission assert, session API, event stream, session/permission/push/shell/tool hooks and their reference types | https://opencode.ai/docs/build/plugins/server/ | undated | human 2026-12-13 |
| S057 | primary | 2026-12-13 | OpenCode docs - Build > Plugins > Migrate from V1 (excerpt): V1 -> V2 hook table, throwing in tool execute.before, session.idle via ctx.event.subscribe, Bun shell helper removed | https://opencode.ai/docs/build/plugins/migrate-v1/ | undated | human 2026-12-13 |
| S058 | primary | 2026-12-13 | OpenCode docs - Build > Plugins > Overview: plugin package parts (server, TUI, GUI, RPC), @opencode/plugin, ES module .ts/.tsx/.js entry files, loading and publishing | https://opencode.ai/docs/build/plugins/ | undated | human 2026-12-13 |
| S059 | primary | 2026-12-13 | OpenCode docs - Configure > Plugins: plugins array, .opencode/plugins discovery of .ts/.js files, enable/disable, plugin CLI, auto-update and reload | https://opencode.ai/docs/plugins/ | undated | human 2026-12-13 |
| S060 | primary | 2026-12-13 | OpenCode docs - CLI commands (excerpt): opencode run (--standalone, --format json, --auto, --archived, --session), serve, service, api, session, plugin, acp | https://opencode.ai/docs/cli/commands/ | undated | human 2026-12-13 |
| S061 | primary | 2026-12-13 | OpenCode docs - Build > SDK overview: @opencode/sdk in-process headless host, sessions.prompt, events.subscribe, plugins passed to OpenCode.create | https://opencode.ai/docs/build/sdk/ | undated | human 2026-12-13 |
| S062 | primary | 2026-12-13 | OpenCode LICENSE (anomalyco/opencode, branch dev): MIT, copyright 2025 opencode | https://raw.githubusercontent.com/anomalyco/opencode/dev/LICENSE | undated | human 2026-12-13 |
| S063 | primary | 2026-12-13 | OpenCode CHANGELOG.md (excerpt, V2 release notes v2.0.26 to v2.5.1): every entry's version and date, all Breaking changes and Upgrade notes sections, V1/V2 config-compatibility lines | https://raw.githubusercontent.com/anomalyco/opencode/dev/CHANGELOG.md | 2026-12-09 | human 2026-12-13 |
| S064 | secondary | 2026-12-13 | npm registry record of @opencode/cli (excerpt, no maintainer data) with opencode.ai's latest-version endpoint: latest 2.5.1, licence MIT, repository github.com/anomalyco/opencode, publish times of all 58 stable 2.x releases | https://registry.npmjs.org/@opencode/cli | 2026-12-13 | human 2026-12-13 |
| S065 | primary | 2026-12-13 | OpenCode docs - Migrate from V1 (complement to S054): the three breaking areas, V1 config "remains supported" and read from the same locations, V1/V2 mixing rules, cli.json migration, server API, verify | https://opencode.ai/docs/migrate-v1/ | undated | human 2026-12-13 |
| S066 | primary | 2026-12-13 | OpenCode docs - CLI Settings (excerpt): ~/.config/opencode/cli.json, $XDG_CONFIG_HOME/opencode/cli.json when set, legacy tui.json migration | https://opencode.ai/docs/cli/config/ | undated | human 2026-12-13 |
| S067 | primary | 2026-12-13 | CodeGraph issue #535 (third party, excerpt, user names removed): OpenCode on Windows reads C:\Users\<user>\.config\opencode, XDG_CONFIG_HOME honoured, never %APPDATA% (tested with opencode 1.17.4) | https://github.com/colbymchenry/codegraph/issues/535 | 2026-06-12 | human 2026-12-13 |
| S068 | primary | 2026-12-14 | Quat3rnion/Qwen4-35B-A3B-abliterated-Basalt model card with its Hub record (excerpt): five text-only NVFP4 packs for Basalt v0.7.0 from an abliterated BF16 edit, file sizes, own quality sample, 16 GB host-memory note | https://huggingface.co/Quat3rnion/Qwen4-35B-A3B-abliterated-Basalt | 2026-12-07 | human 2026-12-14 |
| S069 | primary | 2026-12-14 | Le-Labs/Qwen4-35B-A3B-Abliterated-NVFP4-Basalt model card with its Hub record (excerpt): official NVFP4 pack with 70 dense matrices edited, 34,384,266,513 bytes, Basalt 0.7.0+, own refusal and capability results | https://huggingface.co/Le-Labs/Qwen4-35B-A3B-Abliterated-NVFP4-Basalt | 2026-12-10 | human 2026-12-14 |
| S070 | primary | 2026-12-14 | SC117/Qwen4-35B-A3B-abliterated-Basalt README with its Hub record (excerpt): NVFP4 pack (Basalt >= 0.7.1) and experimental MXFP8 pack, delta patches from the official packs, own refusal checks on an RTX 5070 Ti | https://huggingface.co/SC117/Qwen4-35B-A3B-abliterated-Basalt/raw/main/README.md | 2026-12-14 | human 2026-12-14 |
| S071 | primary | 2026-12-14 | Shockem/Qwen4-35B-A3B-Abliterated-NVFP4-Basalt README with its Hub record (excerpt): Heretic 2 abliteration of the BF16 checkpoint as a format-2 NVFP4 pack, 34,384,266,047 bytes, sections and sizes | https://huggingface.co/Shockem/Qwen4-35B-A3B-Abliterated-NVFP4-Basalt/raw/main/README.md | 2026-12-08 | human 2026-12-14 |
| S072 | primary | 2026-12-14 | nokeepai/Qwen4-35B-A3B-Unbound-Basalt README with its Hub record (excerpt): two NVFP4 packs of the uncensored Unbound 1.4 fine-tune, verified on Basalt 0.7.3 (RTX PRO 6000, Linux) | https://huggingface.co/nokeepai/Qwen4-35B-A3B-Unbound-Basalt/raw/main/README.md | 2026-12-13 | human 2026-12-14 |
| S073 | primary | 2026-12-14 | florian862-art/Qwen4-35B-A3B-STQ-Basalt README (excerpt) with the publisher's model listing: STQ packs need Basalt v0.7.3+, made with a custom converter, official NVFP4 spills 6.0 GiB of experts on 16 GB; no abliterated pack listed | https://huggingface.co/florian862-art/Qwen4-35B-A3B-STQ-Basalt/raw/main/README.md | 2026-12-13 | human 2026-12-14 |
| S074 | primary | 2026-12-14 | Basalt docs/model-file/qwen4-35b-a3b.md (excerpt) - the five-step convert.py recipe from the BF16 checkpoint, the 8-bit pack, the GGUF/EXL3 route | https://raw.githubusercontent.com/jesdga95/basalt/main/docs/model-file/qwen4-35b-a3b.md | undated | human 2026-12-14 |
| S075 | primary | 2026-12-14 | Basalt docs/model-file.md (excerpt) - .basalt layout and format version 2, building a pack from a GGUF with convert.py --gguf | https://raw.githubusercontent.com/jesdga95/basalt/main/docs/model-file.md | undated | human 2026-12-14 |
| S076 | unknown | 2026-12-15 | Claude Code docs - Model configuration (excerpt): auto-compact window, defaults for unrecognized IDs, Correct the window for a gateway or custom model ID, which IDs CLAUDE_CODE_MAX_CONTEXT_TOKENS applies to | https://code.claude.com/docs/en/model-config | undated | |
| S077 | unknown | 2026-12-15 | Claude Code docs - Environment variables (excerpt): CLAUDE_CODE_MAX_CONTEXT_TOKENS, CLAUDE_CODE_AUTO_COMPACT_WINDOW, CLAUDE_AUTOCOMPACT_PCT_OVERRIDE, CLAUDE_CODE_DISABLE_UNKNOWN_MODEL_WINDOW_ENFORCEMENT, DISABLE_AUTO_COMPACT, CLAUDE_CODE_MAX_OUTPUT_TOKENS, ANTHROPIC_CUSTOM_MODEL_OPTION* | https://code.claude.com/docs/en/env-vars | undated | |
| S078 | primary | 2026-12-15 | Exa API reference - Search, markdown form with the embedded OpenAPI 3.1.0 spec (excerpt): server https://api.exa.ai, POST /search, x-api-key / Bearer auth, SearchRequest (query, numResults, type, contents.text, contents.highlights), SearchResultsResponse and SearchResultOutput, ErrorResponse | https://docs.exa.ai/reference/search.md | undated | human 2026-12-15 |
| S079 | primary | 2026-12-15 | Exa API reference - Error codes (excerpt): HTTP status table 400-504 with what to do, error envelope (requestId, error, tag), common tags | https://docs.exa.ai/reference/error-codes | undated | human 2026-12-15 |
| S080 | unknown | 2026-12-15 | Exa docs - Rate limits (excerpt): four plans, Starter (free) $10 monthly credits, per-endpoint QPS, 402 on exhausted credits, 429 with Retry-After when present | https://docs.exa.ai/reference/rate-limits | undated | |
| S081 | unknown | 2026-12-15 | Claude Platform docs - Pricing (excerpt): per-MTok USD model table (base input, 5m and 1h cache writes, cache hits, output) for Fable 5.2, Opus 5.5, Sonnet 5.5, Haiku 5.5, cache multipliers, batch 50 percent, Haiku 5.5 over-100k-token prices, US inference_geo 1.1x, fast mode | https://platform.claude.com/docs/en/about-claude/pricing | undated | |
| S082 | unknown | 2026-12-15 | Claude Platform docs - Models overview (excerpt): current lineup display names to API ids claude-fable-5-2, claude-opus-5-5, claude-sonnet-5-5, claude-haiku-5-5, headline input/output prices, cache-read percentages | https://platform.claude.com/docs/en/about-claude/models/overview | undated | |
| S083 | unknown | 2026-12-15 | RushShelby Energy - Rate Tariffs page (excerpt): Schedule GS-1 single phase ($55 per month connection charge, seasonal energy charges per kWh), WPCA clause, Rate Chart summary that differs from the schedule | https://rse.coop/rate-tariffs/ | 2023-04-01 | |
| S084 | unknown | 2026-12-15 | RushShelby Energy - home page (excerpt): legal name RushShelby Energy Rural Electric Corporation, Rush and Shelby counties plus parts of seven others, members and meters | https://rse.coop/ | undated | |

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

- **S014** - Q1 of the 2026-12-12 topic: the capabilities of `qwen4:35b-a3b` (vision, tools,
  thinking), its two runtime variants (mlx 36GB, llamacpp Q4_K_M 37GB), the four thinking levels
  and the 1M native context. Captured as Ollama's own page for the tag. `published` derived from
  the page's relative "Updated yesterday"; the capture header states the basis.
- **S015** - Q1 of the 2026-12-12 topic: the exact tags of `qwen4`, their quantisation names,
  sizes, context window and input types. Captured as Ollama's own tag list. `published` derived as
  for S014.
- **S016** - Q1 of the 2026-12-12 topic: the first Ollama release that announces Qwen4-35B-A3B
  (v0.40.21), the basis for the minimum version. Year of the release date inferred; user names
  removed from the capture.
- **S017** - Q1 of the 2026-12-12 topic: the release after it (v0.40.22), which makes `ollama run`
  offer Qwen4's thinking levels and changes the context size `ollama launch` hands to Claude.
  Year of the release date inferred.
- **S018** - Q1 of the 2026-12-12 topic: the default context Ollama allocates (by VRAM) and how to
  change it, since the library pages give only the model's 1M maximum.
- **S044** - Q6 of the 2026-12-12 topic: the name, locations (system incl. Windows
  `%ProgramData%\opencode` and the HKLM policy key, global `~/.config/opencode`, project root and
  `.opencode/`) and precedence of OpenCode's configuration. Captured as OpenCode's own config page.
- **S045** - Q6 of the 2026-12-12 topic: which rules files OpenCode reads - `AGENTS.md` (global and
  per directory, order), the `CLAUDE.md` fallback and its opt-out variables, the `instructions` key.
- **S046** - Q6 of the 2026-12-12 topic: command files - names, global and project folders,
  frontmatter fields, `$ARGUMENTS` / `$1`, and which definition wins.
- **S047** - Q6 of the 2026-12-12 topic: agent files - names, global and project folders, V2
  frontmatter fields (`description`, `mode`, `model`, `permissions`, `steps` ...), merging.
- **S048** - Q6 of the 2026-12-12 topic: how a local (stdio) MCP server is declared under
  `mcp.servers` and how its tools are named (`<server>_<tool>`, normalised).
- **S049** - Q6 of the 2026-12-12 topic: the published config schema that S044 calls the source of
  truth; confirms the V2 keys and shows the V1 keys (`agent`, `command`, `permission`, servers
  directly under `mcp`) still accepted but deprecated. Captured as an excerpt (the header says so).
- **S020** - Q2 of the 2026-12-12 topic: the Anthropic-compatible endpoint (`/v1/messages` on
  `http://localhost:11434`), the env vars Claude Code needs, what is supported (streaming events,
  base64 images, thinking and `output_config.effort`) and what is not or only partly. Captured as
  Ollama's own API page; it contradicts itself on `tool_choice`, `metadata` and streamed errors.
- **S021** - Q2 of the 2026-12-12 topic: Ollama's Claude Code guide - `ollama launch claude`, the
  64k+ context advice for local models, `--yes` for unattended runs, the manual env setup.
- **S022** - Q2 of the 2026-12-12 topic: how a thinking level is passed natively (`think`: bool,
  null or a model-defined string from `/api/show`), which S020's effort mapping refers to.
- **S023** - Q2 of the 2026-12-12 topic: the API reference's own definition of `think` on
  `POST /api/chat` (type boolean or string, numbers not supported). Child attributes not captured.
- **S024** - Q2 of the 2026-12-12 topic: the documented pattern for tool calls while streaming
  (native `/api/chat`, accumulate `tool_calls` across chunks); no limit stated. Abridged capture.
- **S032** - Q4 of the 2026-12-12 topic: that Basalt (jesdga95/basalt, MIT) serves the OpenAI and
  Anthropic APIs, the quick-start config on port 8080, `/health` on 127.0.0.1:8080 and the
  `/v1/chat/completions` example. Captured as the project's own README.
- **S033** - Q4 of the 2026-12-12 topic: that `--port` serves `/v1/*` and "the Anthropic paths",
  `/health` behaviour during a load, how slots share an elastic KV pool, and the RAM size of a
  Qwen4-35B-A3B context with int8 KV (about 12 GiB per million tokens). Excerpt (the header says so).
- **S034** - Q4 of the 2026-12-12 topic: the server defaults (`host` 127.0.0.1, `port` 8080), the
  optional `api-key` (none by default; `Authorization: Bearer` or `x-api-key`), `max-context`
  default 8192 and the `kv` types with their per-cell sizes, and the `grammar` switch that holds tool
  calls to their schema. Excerpt (the header says so).
- **S035** - Q4 of the 2026-12-12 topic: that `/v1/models` lists the models with their status and
  `context_length`, how a request names a model, and the Anthropic error shape on `/v1/messages`.
- **S036** - Q4 of the 2026-12-12 topic: the generation routes (`/v1/chat/completions`,
  `/v1/messages`, `/v1/responses`, `/v1/completions`), Anthropic `thinking.budget_tokens`, and that a
  request's own grammar cannot be combined with tools (the tool grammar is the server's).
- **S037** - Q4 of the 2026-12-12 topic: the exact route list from the server source, that
  `/v1/embeddings` is answered 501 (not implemented), `/v1/messages/count_tokens`, the `/v1/v1/messages`
  alias, and the API-key check. Excerpt of the source (the header says so).
- **S050** - Q7 of the 2026-12-12 topic: OpenCode's permission model - the rule shape, last match
  wins, wildcards and Windows path matching, the action/resource table (shell, subagent, edit, MCP
  tools), the shell scanner, the default policy and each built-in agent's additions, global rules
  vs `agents.<id>.permissions`, and the approval replies. Captured as OpenCode's own page.
- **S051** - Q7 of the 2026-12-12 topic: how a primary agent hands work to a named sub-agent (the
  `subagent` tool: agent ID, description, prompt; background child session; `sessionID` to
  continue) and the stated nesting depth of one; also the permission action of every built-in tool.
- **S052** - Q7 of the 2026-12-12 topic: how a model and a variant (reasoning effort) are chosen
  per session, run, agent and command (`provider/model#variant`), and how variants are defined.
  Excerpt (the header lists what was left out).
- **S053** - Q7 of the 2026-12-12 topic: the hard-deny `policies` layer above permissions
  (`tool.use` with `subagent:<id>` / `shell:<pattern>`) and its reversed, global-wins precedence.
  Excerpt (the header lists what was left out).
- **S054** - Q7 of the 2026-12-12 topic: the V1 -> V2 renames (bash -> shell, task -> subagent,
  write/patch -> edit; prompt -> system, model#variant, maxSteps -> steps), the "Agent files" rules
  S047 refers to, and `subagent_depth` moved under `experimental`. Excerpt; Q9 may want the full page.
- **S026** - Q3 of the 2026-12-12 topic: the publisher's own model card - licence (apache-2.0),
  the parameter breakdown (35B with 3B active, plus 20B n-gram embedding and 2B MTP), the
  1,048,576 native context, the thinking and non-thinking sampling sets, the four
  `reasoning_effort` levels with their guidance, and the output-length advice. States no memory
  figures. `published` is the card's own "Update (2026/12/07)" note.
- **S027** - Q3 of the 2026-12-12 topic: the shipped configuration behind the card - context
  (`max_position_embeddings` 1048576), the n-gram table and MTP settings, and the default
  sampling in `generation_config.json` (temperature 1.0, top_k 20, top_p 0.95). Two files in one
  capture; the header names both URLs.
- **S028** - Q3 of the 2026-12-12 topic: where the publisher puts the chat protocol (a Python
  reference encoder; the Jinja template is "for backward compatibility only"), how tool-call
  arguments are typed when parsed, and the compat-template caveats. Think tags stripped by the
  fetch; the header says so.
- **S029** - Q3 of the 2026-12-12 topic: the literal tool-call format (`<tool_call>` /
  `<function=...>` / `<parameter=...>`), the tools block, the `tool` role, the think tags and how
  `reasoning_effort`, `enable_thinking` and `preserve_thinking` are applied. Captured from the
  rendered page because the raw route strips the tags. `published` derived from "10 days ago";
  the committer's user name was removed.
- **S030** - Q3 of the 2026-12-12 topic (and the 56.4B point Q1 left open): the Hub's safetensors
  parameter total for the publisher's upload (56,823,261,843) and the repository dates. Excerpt;
  the Spaces list (user names) was removed.
- **S038** - Q5 of the 2026-12-12 topic: whether a 16 GB card runs Qwen4-35B-A3B and with which
  pack - the NVFP4 pack with the experts that do not fit kept in RAM, or the community STQ 3.0 bpw
  "16GB" pack (11.39 GiB of experts, about 4.5 GiB fixed overhead) at 256K context with
  `--kv nvfp4` - and the RAM figures. Excerpt; the fetch dropped angle-bracketed tokens.
- **S039** - Q5 of the 2026-12-12 topic: which cards (Blackwell sm_120 on x64; sm_121 on Arm64)
  and drivers (R580 branch or newer, no Windows minimum published), CUDA 13 cuBLAS and Python
  3.12+ via uv, the Windows release archive and its steps, and the Windows limitations (commit
  charge, TDR, quality not measured on Windows). Excerpt.
- **S040** - Q5 of the 2026-12-12 topic: exactly what `basalt doctor` checks and what it says -
  driver present and CUDA 13-capable, NVML loads, a GPU of the build's compute capability visible,
  cuBLAS loads, Python 3.12+ with the uv.lock packages, the model files, the port. Three source
  files in one capture (the header names all three URLs); the fetch stripped angle brackets.
- **S041** - Q5 of the 2026-12-12 topic: the project's versioning policy (patch releases may break
  a config; Upgrading lists it) and the dates and one-line summaries of 0.7.0 to 0.7.3.
  `published` derived from the newest entry; the header says so.
- **S042** - Q5 of the 2026-12-12 topic: 0.7.3, the release that brings STQ packs to 16 GB cards
  and fixes Windows exit hangs; its Upgrading section (nothing removed or renamed). Excerpt with
  contributor names removed.
- **S043** - Q5 of the 2026-12-12 topic: 0.7.2, its one breaking change (`--max-running` default
  1), its stability fixes and its open known issues. Excerpt with contributor names removed.
- **S056** - Q8 of the 2026-12-12 topic: the V2 server-plugin API - which hooks exist (session,
  permission `evaluate`, push `send`, shell `create.before`, tool `execute.before`/`after`), the
  public event stream, the fields each documented payload carries (sessionID, agent, cwd), and that
  a permission hook may turn a decision into deny. Excerpt (the header lists what was left out).
- **S057** - Q8 of the 2026-12-12 topic: the V1 -> V2 hook map, the guard example that refuses a
  tool call by throwing in `execute.before`, `session.idle` as the "session completed" event, and
  that V1's Bun `$` shell helper is gone (plugins manage their own process API). Excerpt.
- **S058** - Q8 of the 2026-12-12 topic: what a plugin package is (an ES module in TypeScript or
  JavaScript depending on `@opencode/plugin`, with server/TUI/GUI/RPC parts) and how it loads.
- **S059** - Q8 of the 2026-12-12 topic: where plugins are declared and discovered (direct `.ts`/
  `.js` files under `.opencode/plugins/`), how they are switched off, updated and reloaded.
- **S060** - Q8 of the 2026-12-12 topic: the run modes with no person at the keyboard -
  `opencode run` with `--standalone`, `--format json`, `--auto`, `--archived` - and `serve`/`api`
  for driving a server. Excerpt; the header also summarises the CLI intro page.
- **S061** - Q8 of the 2026-12-12 topic: hosting OpenCode in-process from a test (`@opencode/sdk`,
  no HTTP listener), sending prompts, streaming events, and passing plugins to the host.
- **S062** - Q9 of the 2026-12-12 topic: OpenCode's licence (MIT) from the repository's own
  LICENSE file. The repository address comes from the package record (S064), not from a guess.
- **S063** - Q9 of the 2026-12-12 topic: the maintainers' own V2 release notes - dates of v2.0.26
  to v2.5.1, every Breaking changes / Upgrade notes section (they land in minor AND patch
  releases, mostly plugin, SDK and policy contracts), and the V1/V2 config-compatibility lines.
  Excerpt; the file holds nothing before v2.0.26.
- **S064** - Q9 of the 2026-12-12 topic: the current version (2.5.1, also from opencode.ai's own
  latest-version endpoint), the publish date of every stable 2.x release from 2.0.0 (2026-09-11)
  - the cadence - and the licence and repository the package declares. Maintainer data removed.
- **S065** - Q9 of the 2026-12-12 topic: what the maintainers promise about V1 configuration under
  V2 ("remains supported", same locations, normalised in memory, a break is a compatibility bug)
  and the three intentional breaking areas. Complement to the S054 excerpt (same URL).
- **S066** - Q9 (the point Q6 left open): the one OpenCode page found that states
  `$XDG_CONFIG_HOME/opencode/...` replaces `~/.config/opencode/...` when set (for `cli.json`).
- **S067** - Q9 (the point Q6 left open): SECONDARY, third-party - another project's maintainer,
  citing OpenCode's source, says OpenCode resolves its config folder as `XDG_CONFIG_HOME` else
  `~/.config` on every platform (on Windows `C:\Users\<user>\.config\opencode`), never
  `%APPDATA%`; tested with OpenCode 1.17.4 (V1). Captured only because no OpenCode page says it.

S068 to S075 were captured on 2026-12-14 for one question: "Is there a published `.basalt` pack of an ABLITERATED
Qwen4-35B-A3B that Basalt v0.7.3 can serve on one 16 GB Blackwell card (RTX 5080), what exactly is it, and can a user
convert one themselves?" - asked so that one Basalt server can swap between the standard STQ pack and an abliterated one.
S068 to S073 are third-party Hugging Face repositories (each capture header says so); each `published` is the Hub record's
`lastModified`, because no card carries a date. The Hub's own search
(`https://huggingface.co/api/models?library=basalt&search=Qwen4-35B-A3B&limit=100`) was used only to find candidates and
was not captured.

- **S068** - Candidate 1 (Quat3rnion): text-only NVFP4 packs of 32.9-44.5 GB built with Basalt v0.7.0 from an abliterated
  BF16 edit (method: "Model Brewery", not described); one variant needs a patched reader; its own 16 GB test ran out of
  host memory with MTP.
- **S069** - Candidate 2 (Le-Labs, the lead seen on a mirror site; the original exists on huggingface.co): the official
  NVFP4 pack with only 70 dense matrices edited, 32.02 GiB, "Basalt 0.7.0 or later", experts that do not fit stay in RAM
  on 16 GB.
- **S070** - Candidate 3 (SC117, the most downloaded): NVFP4 32.02 GiB for Basalt >= 0.7.1, refusal checks run on a 16 GB
  RTX 5070 Ti, delta patches from the official packs. TECHNICAL.md (the method) not read.
- **S071** - Candidate 4 (Shockem): Heretic 2 abliteration of the BF16 checkpoint, uncalibrated NVFP4, format version 2,
  32.02 GiB; no Basalt version or card stated.
- **S072** - Candidate 5 (nokeepai): an uncensored fine-tune (Unbound 1.4), not a plain abliteration, NVFP4 32.02 GiB or
  41.6 GiB; the only candidate verified on Basalt 0.7.3, but on a 96 GB card.
- **S073** - Whether the STQ publisher offers an abliterated pack (it does not), that STQ packs come from a custom
  converter outside Basalt's documented tools and need v0.7.3+, and a measured figure for the official NVFP4 pack on a
  16 GB card (6.0 GiB of experts in RAM).
- **S074** - Basalt's own recipe for building a Qwen4 pack with `tools/convert/convert.py --checkpoint` from a BF16
  checkpoint, and the GGUF route through `--gguf` plus `--sections-from`. Captured as the project's own documentation.
- **S075** - The generic `convert.py --gguf` command, its inputs, and that the engine reads format version 2 only.

S076 and S077 were captured on 2026-12-15 for T79.9: "Does Claude Code 2.1.335 (or later) read a setting or environment
variable that declares an UNKNOWN model's context window, or makes it auto-compact before a given size?" - asked because
Claude Code prints `Model "qwen4" isn't recognized - context assumed to be 1m tokens` while Basalt serves `qwen4` at
65536. Both are Anthropic's own documentation pages, read on 2026-12-15 (undated; they name versions up to v2.1.340).
Searched: `web_search` for "Claude Code CLAUDE_CODE_AUTO_COMPACT_WINDOW environment variable", for the warning text, and
for "CLAUDE_CODE_MAX_CONTEXT_TOKENS" changelog. Third-party explainers and one GitHub issue were found but not captured.

- **S076** - The answer: the page's "Correct the window for a gateway or custom model ID" section quotes the same
  warning and says, for "any other window", set `CLAUDE_CODE_MAX_CONTEXT_TOKENS` to the window in tokens; for an
  unrecognized ID that does not start with `claude-` and has no `[1m]`, it "takes effect on its own" and "proactive
  compaction continues at the declared window". Also: `CLAUDE_CODE_AUTO_COMPACT_WINDOW` / `autoCompactWindow` /
  `--autocompact` accept 100K or more and are capped at the model's window (so none of them alone can go to 65536), and
  before v2.1.323 an unknown ID was assumed 200K.
- **S077** - The variable table's own rows for every candidate the caller named: `CLAUDE_CODE_MAX_CONTEXT_TOKENS`
  ("Override the context window size Claude Code assumes for the active model", behaviour as of v2.1.193),
  `CLAUDE_CODE_AUTO_COMPACT_WINDOW` (100000 or more), `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE` (percentage of the window),
  `CLAUDE_CODE_DISABLE_UNKNOWN_MODEL_WINDOW_ENFORCEMENT`, `DISABLE_AUTO_COMPACT`, `CLAUDE_CODE_MAX_OUTPUT_TOKENS`
  (unknown ID: default 32000, cap 128000) and `ANTHROPIC_CUSTOM_MODEL_OPTION*` (no context-window row).

S078, S079 and S080 were captured on 2026-12-15 to ground R61: "What request and response shape does Exa's search API
have, so `web_search` can call it when `EXA_API_KEY` is set?" All three are Exa's own documentation (docs.exa.ai),
undated. `web_search` returned no results for two queries, so the official reference pages were fetched directly.
The rendered `/reference/search` page was also fetched (it collapses the `contents` attributes) and not captured; S078
is the same reference in its markdown form, which embeds the OpenAPI spec the page calls "the source of truth".

- **S078** - Endpoint (`servers: https://api.exa.ai`, `POST /search`), auth (`x-api-key` header, or
  `Authorization: Bearer`), the request schema (only `query` is required; `numResults` 1..100, default 10;
  `contents.text` / `contents.highlights` as `true` or an options object), the result fields (`title`, `url`
  required; `publishedDate`, `author`, `text`, `highlights` optional) and the error envelope.
- **S079** - What each status code means and whether to retry (429 back off with Retry-After when present, 503 retry
  with backoff, 400/401/402/403 do not), and the error tags.
- **S080** - The free tier (Starter: $10 of credits each month, 10 QPS on /search), and 402 when credits run out.

S081 and S082 were captured on 2026-12-15 for the spend-price question: "What are Anthropic's current API prices,
USD per million tokens (input, output, cache read, 5m and 1h cache write), for claude-fable-5-2, claude-opus-5-5,
claude-sonnet-5-5 and claude-haiku-5-5?" - the input for the owner's `grades/spend-prices.json`. Both are Anthropic's
own API docs (platform.claude.com), undated; fetched as their `.md` forms.

- **S081** - The prices themselves: the model pricing table per MTok, the per-model cache-hit multipliers (0.025x
  Fable 5.2, 0.05x Opus 5.5 / Sonnet 5.5, 0.1x others), the batch, long-context (Haiku 5.5 only has a second tier,
  over 100,000 prompt tokens), data-residency and fast-mode modifiers. The page points to claude.com/pricing as
  "the most current" pricing; that page was not fetched.
- **S082** - That the API ids the question names are the current lineup's ids, and which display name each maps to
  (the pricing page uses display names only); its headline prices agree with S081.

S083 and S084 were captured on 2026-12-15 for the question "What are the current published residential electric
rates of Rush Shelby Energy (energy charge per kWh, monthly facility charge, any power-cost tracker or rider), with
the tariff's effective date?" Both are the co-op's own site (rse.coop); rushshelby.com does not resolve.

- **S083** - The rates: Schedule GS-1 (single phase; GS-1 DG calls it "the Residential Electric Service Rate"),
  "Connection Charge: $55 per month", energy $0.10855 / $0.11499 / $0.12475 per kWh by season, "Effective Date -
  4/1/23", subject to a WPCA factor "as provided for in Schedule WPCA" that the page does not publish. The same
  page's "Summary of Current Rates" chart gives lower GS-1 energy figures ($0.0943 / $0.1005 / $0.1103); the
  page does not reconcile the two.
- **S084** - That this is the right co-op and its legal name: "RushShelby Energy Rural Electric Corporation",
  serving all of Rush and Shelby counties and parts of seven more.

## Measured on

One NVIDIA RTX 5080 16 GB, 62 GB system memory, Windows 11.

Every measured figure in 0.66.0 names this machine, and later stories cite this section.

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
  - 2026-12-13: tags, sizes, quantisation, capabilities and 1M window settled (S014, S015); default
    context is Ollama's VRAM rule, 4k/32k/256k (S018); first release naming the model is v0.40.21
    (S016), thinking levels in `ollama run` from v0.40.22 (S017). NOT established: a stated minimum
    version (none printed; v0.40.21 is inferred), any num_ctx in the model's params, the quant of
    the mlx and nvfp4 tags, the 56.4B figure. Settled by: a "requires Ollama" note or the params blob.
- **Q2 - Ollama behind Claude Code, as of now.** What Ollama documents for its Anthropic-compatible
  endpoint and for coding agents: the endpoint path, the context setting it recommends, how a
  thinking level is passed, and any stated limits (tool calls while streaming, images). Settled by:
  docs.ollama.com.
  - 2026-12-13: endpoint `/v1/messages` at `http://localhost:11434`, env vars and `ollama launch
    claude` (S020, S021); 64k+ context (S021, S018); thinking via `thinking.type` and
    `output_config.effort` on /v1/messages, `think` natively (S020, S022, S023); base64 images
    only, no prompt caching / count_tokens / PDF, budget_tokens not enforced (S020); streamed tool
    calls documented with no limit (S020 input_json_delta, S024). NOT established: whether
    `tool_choice`/`metadata` are honoured (S020 lists both as supported and unsupported), effort
    names for qwen4, any per-version limit. Settled by: Ollama's anthropic handler source or a run.
- **Q3 - the Qwen4-35B-A3B model card.** From the publisher: the licence, the tool-call format, the
  thinking levels and the guidance for each, the recommended sampling settings, the context length,
  and the memory figures it states. Settled by: the model card on Hugging Face or ModelScope and the
  Qwen repository.
  - 2026-12-13: licence apache-2.0, 1,048,576 context, sampling sets, effort levels xhigh/high/low/off
    with guidance (S026, S027); tool-call format `<tool_call>`/`<function=>`/`<parameter=>` (S029,
    S028); 56.4B = 35B + 20B n-gram + 2B MTP, Hub total 56.82B (S026, S030). NOT established: any
    memory/VRAM figure (the card states none), the LICENSE file text, and how Ollama maps its level
    names to `reasoning_effort`. Would settle: the LICENSE file, a Qwen memory table, Ollama's renderer.
- **Q4 - Basalt's server.** From Basalt's own documentation or source: the exact paths of its
  Anthropic-compatible and OpenAI-compatible endpoints, whether a key is required, the default
  host and port, whether it lists models, whether it serves embeddings, how the context limit is
  set and what it costs in memory, and how a tool call is constrained. Settled by: the Basalt
  repository (README, docs folder, the server source).
  - 2026-12-13: SETTLED from branch `main` (S032 to S037): `/v1/messages` and
    `/v1/messages/count_tokens` (`/v1/v1/...` aliased), `/v1/chat/completions`, `/v1/completions`,
    `/v1/responses`, `/v1/models`; no key unless `--api-key` (Bearer or `x-api-key`); 127.0.0.1:8080;
    `/v1/embeddings` answers 501; `max-context` default 8192, elastic KV pool; tool calls held to
    their schema by the engine grammar (`grammar` on). NOT established: the version these pages
    describe (read from `main`, undated); the exact JSON of a `/v1/models` row and of
    `count_tokens`; the per-token KV cost of Qwen4-35B-A3B at fp16/nvfp4 and on VRAM (only the int8
    RAM figure, about 12 GiB per 1M tokens, is stated); how the grammar is built (`serve/tool_calls.py`
    not read). Would settle: the same files at the release tag in use, `docs/models/qwen4-35b-a3b.md`
    (memory and cards), and `serve/tool_calls.py`.
- **Q5 - Basalt on this machine.** Which cards and drivers Basalt supports, whether a 16 GB card
  runs a Qwen4-35B-A3B pack and at which quantisation, what happens to the part that does not fit
  (system memory or refusal), the Windows install steps, what its `doctor` checks, and what its
  changelog says about stability between 0.7 releases. Settled by: the Basalt repository
  (requirements, release notes, issues the maintainers answered).
  - 2026-12-13: settled from `main` (S032, S033, S038 to S043): Blackwell sm_120 (RTX 50 / RTX PRO)
    only, R580+ driver, cuBLAS 13, Python 3.12+ via uv (S039, S040); 16 GB runs Qwen4 with the NVFP4
    pack's spilled experts in RAM, or the community STQ 3.0 bpw 16GB pack at 256K (S038, S042);
    settings that do not fit are refused, exit 78 (S033); Windows zip + `uv sync` + `basalt doctor`
    (S039, S032); doctor's checks (S040); 0.7.x patches broke one default and fixed hangs/races
    (S041 to S043). NOT established: any RTX 5080 run, the NVFP4 pack's file size and RAM need on 16 GB,
    the Windows driver minimum, open Windows issues, 0.7.0/0.7.1 entries in full. Would settle: the
    HF pack listing, the issues labelled `windows`, the 0.7.0/0.7.1 pages, a doctor run here.
- **Q6 - OpenCode's files on Windows.** The names, the locations and the precedence of its
  configuration, of its command files and of its agent files; which rules files it reads
  (`AGENTS.md`, and whether it reads `CLAUDE.md`, `.claude\commands` or `.mcp.json`); how an MCP
  server over stdio is declared and how its tools are named. Settled by: the OpenCode documentation
  site and the repository's configuration schema.
    - 2026-12-13: SETTLED from the docs (V2): config files, locations, precedence (S044, S049);
      command files (S046); agent files (S047); AGENTS.md plus CLAUDE.md fallback (S045); stdio MCP
      under `mcp.servers` and tool names `<server>_<tool>` (S048, S049). NOT established: what `~`
      (`~/.config/opencode`) resolves to on Windows (%USERPROFILE%\.config? XDG_CONFIG_HOME?);
      whether `.claude\commands`, `.claude\agents` or `.mcp.json` are read (no page says so; S045
      names only CLAUDE.md and `.claude` skills); the GitHub repository (links stripped on fetch).
      Would settle: the skills docs page, the config-path source in the repository, or a run on Windows.
- **Q7 - OpenCode's sub-agents and permissions.** How a primary agent hands work to a named
  sub-agent, whether sub-agents nest, what limits apply, how a model and an effort are chosen per
  agent, and the permission model (which actions, shell patterns, per agent or global). Settled by:
  the OpenCode documentation on agents and permissions, and the source where the two disagree.
  - 2026-12-13: SETTLED from the V2 docs: handoff via the `subagent` tool (agent ID + description +
    prompt), always background, `sessionID` to continue (S051, S047); depth 1 by default,
    `experimental.subagent_depth` raises it (S051, S044, S054); per-agent `steps` cap (S047); model
    and effort as `provider/model#variant`, child inherits parent model if unset (S047, S052);
    ordered `{action, resource, effect}` rules, last match wins, global then agent, child uses its
    own rules not a subset, shell patterns per scanned subcommand incl. PowerShell (S050); hard-deny
    `policies` with `tool.use` above them (S053); V1 bash/task -> shell/subagent (S054). NOT
    established: the docs were read, not the source; the shape of `policies` is shown two ways
    (S050 Scanner example nests `permissions` inside a policy, S053 uses flat `tool.use`
    statements); no limit on concurrent children, child timeout or cost is documented; effort names
    for a local Ollama model. Would settle: the config schema's `policies` definition, the
    repository's subagent tool source, or a run.
- **Q8 - OpenCode's hooks.** Which events a plugin receives, whether a plugin can refuse a tool
  call before it runs and can act when a turn ends, whether it can start an external process (the
  kit's gates are PowerShell scripts), which runtime a plugin needs, and whether there is a run
  mode with no person at the keyboard that a test suite can drive. Settled by: the OpenCode plugin
  documentation and the plugin type definitions in the repository.
  - 2026-12-13: from the V2 docs: hooks on session (prompt, context, compaction, generate, title,
    model/http, retry, fork), permission `evaluate` (may set deny), shell `create.before` (cwd, env),
    tool `execute.before`/`after`, plus `ctx.event.subscribe` incl. `session.idle` (S056, S057);
    refusal by throwing in `execute.before` shown in an example only (S057); plugins are TS/JS ES
    modules on `@opencode/plugin`, V1's Bun `$` helper removed (S058, S059, S057); unattended
    `opencode run --standalone --format json --auto`, `serve`/`api`, in-process `@opencode/sdk`
    (S060, S061). NOT established: the JS runtime (Bun or Node) that runs plugins; the fields of
    `ToolExecuteBefore` (sessionID? cwd?) and what a throw does to the call; whether tool hooks fire
    for a sub-agent's child session; a documented turn-end hook (only the observe-only event and the
    experimental push `turn`); the event type list. Would settle: `@opencode/plugin` type
    definitions, the V2EventEncoded schema, or a run with a logging plugin.
- **Q9 - OpenCode's stability and licence.** The licence, the current version, the release
  cadence, and what the maintainers say about breaking changes to the configuration schema (the
  "V2" naming seen on 2026-12-11). Settled by: the repository's LICENSE, releases and any
  migration document.
  - 2026-12-13: SETTLED: MIT (S062, S064); repo github.com/anomalyco/opencode, branch dev (S064);
    latest 2.5.1 of 2026-12-09, 2.0.0 of 2026-09-11, 58 stable releases in 90 days, breaking notes
    in minor and patch releases (S064, S063); V1 config "remains supported", V2 shape optional,
    breaks limited to plugins, server API, tui.json (S065, S054, S049); XDG_CONFIG_HOME honoured
    (S066). NOT established: any V1-key removal date or semver/stability policy (none published);
    the Windows `~` = `%USERPROFILE%` only from a third party on V1 (S067). Would settle: a stated
    policy, OpenCode's config-path source, or a run on Windows.

### Left open by the abliterated Basalt pack question of 2026-12-14 (S068 to S075)

- **2026-12-14 - no abliterated pack sized for a 16 GB card was found.** Every abliterated or uncensored Qwen4-35B-A3B
  `.basalt` file found is NVFP4 at about 32 GiB or larger (S068 to S072). None is an STQ pack, and the STQ publisher lists
  none (S073). Not established: whether one exists outside the Hub's top-100 search for "Qwen4-35B-A3B" (S068 and S069 did
  not appear in it). Would settle: a fuller Hub search (more pages, tags `abliterated` plus library `basalt`).
- **2026-12-14 - does any abliterated NVFP4 pack run on Basalt v0.7.3 on an RTX 5080 under Windows, and with what RAM?**
  Stated versions: 0.7.0 (S068, S069), 0.7.1 (S070), 0.7.3 on Linux on a 96 GB card (S072), none (S071). Only S068 and S070
  ran on a 16 GB card (RTX 5070 Ti; S068 hit a host-memory limit). The RAM figure for the official NVFP4 pack on 16 GB
  (6.0 GiB of experts spilled, S073) is third-party and from Linux. Would settle: a run on this machine, like the
  2026-12-14 Basalt spike.
- **2026-12-14 - can an abliterated STQ pack be built?** Basalt's documented converter builds NVFP4, MXFP8, Q8_0 and EXL3
  packs (S074, S075). The STQ packs come from "a custom ... STQ quantization pipeline" (S073) that is not shown as
  published. Would settle: the STQ publisher publishing the converter, or a Basalt page documenting STQ conversion.
- **2026-12-14 - is the converter in the Windows release zip?** S039 says the archive's `tools/` holds "what the server
  imports", and the owner's v0.7.3 zip has no `tools\convert`. No Basalt page says outright that the converter is left out,
  or how to run it on Windows (every command is `python3 tools/convert/...`, Linux-style; `--expert-device cuda` needs
  PyTorch with CUDA beyond `uv.lock`, S074). Would settle: a Basalt page on converting from a source checkout on Windows,
  or a try from a checkout of the v0.7.3 tag.
- **2026-12-14 - abliteration methods and quality are self-reported.** S070's methods file (TECHNICAL.md), S072's upstream
  Unbound card and S068's BF16 source repository were not read. Every refusal and capability figure comes from the
  publisher, on small samples. Would settle: those files, or an independent evaluation.

### Left open by T79.9 (S076, S077)

- **2026-12-15 - does `CLAUDE_CODE_MAX_CONTEXT_TOKENS=65536` behave as documented on Claude Code 2.1.335 with `qwen4`
  on Basalt?** The docs (S076, S077) are undated and describe the current release (they name v2.1.337 and v2.1.340), not
  2.1.335 specifically; the variable's per-ID behaviour is stated "as of v2.1.193". Not established from a source: the
  exact token count at which compaction fires inside a declared 65536 window, and whether the startup warning then
  disappears for `qwen4`. Would settle: the T79.10 long session run a second time with the variable set (a labelled
  result), or the Claude Code changelog entry that introduced the unknown-ID behaviour.

### Left open by R61 grounding (S078, S079, S080)

- **2026-12-15 - Exa base-URL override and Retry-After.** No captured page documents a supported way to change the
  base URL (S078 lists one server, `https://api.exa.ai`); the API is a plain HTTPS JSON POST, so a client of our own
  can target a local stub, but that is a property of our client, not something Exa states. The 429 response in the
  spec (S078) declares no `Retry-After` header, while S079 and S080 say to honour it "when present". Also not read:
  the full `exa-spec.yaml` (https://exa.ai/docs/exa-spec.yaml), which S078 calls the source of truth, and the pricing
  page (cost per search on the free credits). Would settle: that spec file, the pricing page, or a recorded live
  429 response.

### Left open by the RushShelby residential rate question (S083, S084)

- **2026-12-15 - the current WPCA factor.** Every RushShelby schedule except security lighting is "subject to a
  Wholesale Power Cost Adjustment ("WPCA") Factor, as provided for in Schedule WPCA" (S083), but neither Schedule WPCA
  nor its current value per kWh, nor "Appendix A" riders, is on the Rate Tariffs page. Web search was mostly failing
  during this pass, so no other RSE page or Electrawatt issue was found. Would settle: a recent RSE member bill (the
  WPCA line), the co-op office ((765) 544-2600, per S083), an Electrawatt issue or board notice giving the factor.
- **2026-12-15 - which GS-1 energy figures are current.** S083's GS-1 schedule says $0.10855 / $0.11499 / $0.12475
  per kWh; the same page's "Summary of Current Rates" says $0.0943 / $0.1005 / $0.1103 (and every other schedule
  differs in the same direction). Not established: whether the chart is stale (pre-4/1/23?), or whether one set
  folds in or nets out a WPCA base. Would settle: the co-op confirming, or a bill showing the energy line rate.
- **2026-12-15 - IURC filing not checked.** Whether RSE files tariffs with the IURC at all was not established (no
  search result reached the IURC). Would settle: an IURC electronic tariff listing for RushShelby Energy.
