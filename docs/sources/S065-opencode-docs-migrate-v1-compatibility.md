# Source: https://opencode.ai/docs/migrate-v1/

<!-- Captured 2026-12-13 with ingest_url for Q9 of the 2026-12-12 topic (OpenCode's stability and
     licence): what the maintainers promise about V1 configuration under V2 - the parts of the
     "Migrate from V1" page that S054 (an excerpt captured for Q7) left out. Publisher: OpenCode
     documentation site (opencode.ai). Page carries no date: published = undated.

     THIS FILE IS AN EXCERPT and a COMPLEMENT to S054 (same URL, same day). Kept here: the intro and
     Breaking changes (repeated for context, with the Tip S054 lacked), Install V2, Configuration
     (Use your existing configuration, Ask OpenCode to migrate), Instruction files, Terminal client
     configuration, Plugins (the warning), Server API and clients, Verify your setup. OMITTED: every
     section S054 already holds, the remaining middle sections, and Server authentication (it carries
     example credential lines). Transcription notes: navigation text and Copy-button labels dropped;
     non-ASCII replaced with ASCII. -->

Migrate from V1

OpenCode 1 and OpenCode 2 both use the opencode command and are no longer installed side by side by default. Remove a
package-managed V1 installation before installing V2; the V2 curl installer replaces the V1 binary.

## Breaking changes
V2 has three intentional breaking changes:
- Plugins use a new plugin API.
- The server API and clients have new contracts.
- Terminal client configuration moves from layered tui.json(c) files to one global cli.json file
  (auto-migrated).

Supported V1 functionality outside those areas is intended to remain compatible with V1. Some fields accepted by the V1
schema never had a V2 equivalent and are intentionally ignored; these are listed under
Accepted but unsupported fields.
Existing supported server config fields, agent definitions, command definitions, skills, and other files in .opencode/
should continue to work without changes. If supported behavior described in this guide stops working in V2, treat it as a
compatibility bug rather than an expected migration requirement.
Tip: If supported V1 functionality does not work in V2, follow the issue-reporting guidance in
Troubleshooting and file a compatibility issue.

## Install V2
Install the V2 terminal client with the installation instructions.
You do not need to rewrite everything before starting V2. A practical migration is:
- Keep your existing configuration and file-based definitions.
- Start V2 and verify models, credentials, agents, permissions, and MCP servers.
- Port plugins, because V1 plugin implementations do not run in V2.
- Port integrations that call the server API.
- Convert configuration to the native V2 shape when you are ready. This step is optional.

Keep a copy of your V1 setup while validating the migration. V1 and V2 use the same configuration locations, so do not
point V1 at files after converting them to native V2-only shapes.

## Configuration
This section covers both JSON/JSONC configuration and file-based definitions under .opencode/.

### Use your existing configuration
V2 reads existing system, global, and project configuration from the same locations as V1:

/Library/Application Support/opencode/opencode.json(c)
/etc/opencode/opencode.json(c)
%ProgramData%\opencode\opencode.json(c)
/Library/Managed Preferences/<user>/ai.opencode.managed.plist
/Library/Managed Preferences/ai.opencode.managed.plist
~/.config/opencode/opencode.json(c)
<project>/opencode.json(c)
<project>/.opencode/opencode.json(c)

V2 normalizes supported V1 and native V2 fields in memory without rewriting the source
file. Existing supported V1 configuration is intended to keep working, so you do not need to convert it to try or adopt
V2.
As in V1, system configuration and macOS managed preferences have the highest precedence, so their settings override
global and project files. Their policies, including migrated enabled_providers and
disabled_providers, also outrank global and project policies. Overriding a setting cannot stop users from adding
providers, MCP servers, agents, or plugins, so express admin-enforced restrictions as policies rather
than ordinary settings such as permissions.

### Ask OpenCode to migrate
The V1 config format remains supported. The native V2 format is optional and makes several settings more explicit and
ergonomic.
The recommended migration path is to ask OpenCode to update the configuration for you:

Migrate my OpenCode configuration, including file-based definitions, from the V1 format to the native V2 format.
Preserve its behavior and all unrelated settings.

OpenCode can inspect the complete file, apply the relevant changes below, and avoid rewriting settings that do not need to
change. Conversion does not need to happen all at once: supported V1 and native V2 fields may coexist at the top level.
When both forms set the same canonical value, a valid native V2 value takes precedence regardless of JSON key order.
Nested mixing is intentionally bounded. OpenCode recognizes mixed V1 and V2 members within mcp, compaction, and
experimental, but it does not recursively infer formats inside individual agents, providers, commands, or models. Keep
each of those nested entries entirely in one format. Supported V1 syntax remains quiet by itself; malformed values,
unsupported legacy fields, and conflicting V1/V2 values produce warnings while unrelated valid settings continue to load.

[Permissions and tools ... Command files: see S054 or omitted]

## Instruction files
Existing AGENTS.md files stay in place. V2 discovers the global ~/.config/opencode/AGENTS.md and ambient AGENTS.md
files from the current directory up to home. For projects outside home, discovery stops at the project root.
V2 keeps the V1 CLAUDE.md fallback: a directory without AGENTS.md uses its CLAUDE.md, and ~/.claude/CLAUDE.md
stands in for a missing global AGENTS.md. OPENCODE_DISABLE_CLAUDE_CODE skips every CLAUDE.md, and so does
OPENCODE_DISABLE_CLAUDE_CODE_PROMPT, which in V1 skipped only ~/.claude/CLAUDE.md. Unlike V1, which stopped at the
first file name found anywhere up the tree, V2 picks per directory, so an AGENTS.md at the root no longer hides a
nested CLAUDE.md. See Instructions.

## Terminal client configuration
V2 replaces layered V1 tui.json(c) files with one global terminal client configuration file:

~/.config/opencode/cli.json

The terminal client owns this file; the background service does not load it. When cli.json is absent, the first V2
terminal client startup migrates supported global tui.json settings and persisted preferences while leaving V1 files
unchanged. Project-local client configuration is not migrated because V2 client configuration is global. See
CLI settings for the current client settings reference.
After cli.json exists, edits to tui.json are ignored. See Legacy tui.json.

## Plugins
[V1/V2 config example omitted]
Warning: V1 plugin implementations do not run in V2. Moving a file or renaming its config entry is not enough.
Port entrypoints, hooks, tools, events, and package exports with the dedicated
plugin migration guide.

## Server API and clients
OpenCode 2 has a revised, more ergonomic server API and a new set of clients. Integrations that call the V1 server API
must migrate to the V2 API.
Use the @opencode/client package to access the released V2 API. See the generated API reference for its
endpoints, request types, and responses.

[Server authentication: omitted - carries example credential lines]

## Verify your setup
Verify your model, provider credentials, agents, permissions, MCP servers, and plugins in a project before relying on V2
for regular work. Keep your V1 setup until you have confirmed the V2 behavior you need, and do not point V1 at
configuration that you have converted to the native V2 shape.
