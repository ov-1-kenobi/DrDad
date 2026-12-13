# Source: https://opencode.ai/docs/migrate-v1/

<!-- Captured 2026-12-13 with ingest_url for Q7 of the 2026-12-12 topic (OpenCode's sub-agents and
     permissions): the V1 -> V2 renames of permission actions (bash -> shell, task -> subagent,
     write/patch -> edit), of agent fields (prompt -> system, variant joined as model#variant,
     maxSteps -> steps), the "Agent files" rules S047 points to, and subagent_depth moving under
     experimental. Publisher: OpenCode documentation site (opencode.ai). Page carries no date:
     published = undated.

     THIS FILE IS AN EXCERPT. Reproduced as fetched: intro and Breaking changes, Permissions and
     tools, Agents and modes, Commands, Models and variants, Accepted but unsupported fields, Agent
     files, Command files. OMITTED (marked "[omitted]"): Install V2, Configuration locations, Snapshots,
     Media, MCP servers, Compaction, Skills, References, Providers, Supported fields without direct
     native equivalents, Skill files, Instruction files, Terminal client configuration, Plugins, Server
     API and clients, Server authentication (it carries example credential lines), Verify your setup.
     Q9 of the same topic may want the full page; re-fetch the URL.
     Transcription notes: navigation text and Copy-button labels dropped; non-ASCII replaced with
     ASCII. -->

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

[Install V2, Configuration, Use your existing configuration, Ask OpenCode to migrate: omitted]

## Permissions and tools
V1 groups permission effects by tool. V2 uses one ordered permissions array, making precedence and exceptions explicit:

// V1
{
  "permission": {
    "bash": {
      "git push *": "ask"
    },
    "edit": "allow"
  },
  "tools": {
    "websearch": false
  }
}

// V2
{
  "permissions": [
    { "action": "shell", "resource": "git push *", "effect": "ask" },
    { "action": "edit", "resource": "*", "effect": "allow" },
    { "action": "websearch", "resource": "*", "effect": "deny" }
  ]
}

Permission actions also changed: bash is now shell, task is now subagent, and write and patch are now edit.
See Permissions for the ordered V2 rule format.

Todos are off by default in V2. To turn them on, use the experimental flag. It may change or be removed in a future
release; see Experimental.
{
  "experimental": {
    "todo": true,
  },
}

Warning: V1 asks before accessing paths outside the project. V2 does not: external_directory is allowed by default. To keep
the V1 behavior, add { "action": "external_directory", "resource": "*", "effect": "ask" } to permissions.

## Agents and modes
The singular agent and deprecated mode maps become agents. Agent fields become more consistent with the rest of the
V2 config:

// V1
{
  "agent": {
    "reviewer": {
      "prompt": "Review for correctness and missing tests.",
      "model": "anthropic/claude-sonnet-5-5",
      "variant": "high",
      "disable": false,
      "permission": {
        "edit": "deny"
      }
    }
  }
}

// V2
{
  "agents": {
    "reviewer": {
      "system": "Review for correctness and missing tests.",
      "model": "anthropic/claude-sonnet-5-5#high",
      "disabled": false,
      "permissions": [
        { "action": "edit", "resource": "*", "effect": "deny" }
      ]
    }
  }
}

prompt becomes system, disable becomes disabled, and a separate variant joins the model reference after #.
maxSteps becomes steps. Entries from the old mode map become primary agents.

Agent request.body is kept but not sent to the model, so V1 temperature, top_p, and options
have no effect there. Set them on a model variant instead. DeepSeek only applies temperature with thinking off, so
this variant turns thinking off too:
{
  "providers": {
    "opencode": {
      "models": {
        "deepseek-v4.1-flash": {
          "variants": [{ "id": "review", "body": { "thinking": { "type": "disabled" }, "temperature": 0.2 } }],
        },
      },
    },
  },
  "agents": {
    "reviewer": { "model": "opencode/deepseek-v4.1-flash#review" },
  },
}
Use body for provider JSON fields and settings for provider package options. See model options.

[Snapshots, Media, MCP servers, Compaction, Skills: omitted]

## Commands
Rename the singular command map to commands and subtask to subagent. Join a separate model variant to the model reference:

// V1
{
  "command": {
    "review": {
      "template": "Review the current changes.",
      "model": "anthropic/claude-sonnet-5-5",
      "variant": "high",
      "subtask": true
    }
  }
}

// V2
{
  "commands": {
    "review": {
      "template": "Review the current changes.",
      "model": "anthropic/claude-sonnet-5-5#high",
      "subagent": true
    }
  }
}

template, description, and agent keep their names. Legacy subtask remains accepted; delegated commands now run
automatically in the background and report their results to the parent session. Existing Markdown command definitions remain supported.
See Commands.

[References, Providers: omitted]

## Models and variants
Models remain nested under their provider, but several model fields become more explicit:
- id becomes modelID.
- tool_call and modalities become capabilities.tools, capabilities.input, and capabilities.output.
- A status of "deprecated" becomes disabled: true.
- Cache costs move from cache_read and cache_write to cache.read and cache.write.
- Provider-specific options become settings.
- A V1 variants object becomes a V2 array with an id on each entry.

// V1
{
  "variants": {
    "high": {
      "reasoningEffort": "high"
    }
  }
}

// V2
{
  "variants": [
    {
      "id": "high",
      "settings": {
        "reasoningEffort": "high"
      }
    }
  ]
}
See Models for the complete native model shape.

[Supported fields without direct native equivalents: omitted]

## Accepted but unsupported fields
The V1 schema also accepted fields that have no supported V2 behavior. V2 ignores these values and emits a warning so
they are not mistaken for active configuration:
- logLevel: use OPENCODE_LOG_LEVEL when starting OpenCode.
- server: use the V2 service and explicit server options; the server API is an intentional breaking change.
- Top-level subagent_depth: use experimental.subagent_depth instead.
- compaction.tail_turns and compaction.prune: V2 uses compaction.keep.tokens and checkpoint-based compaction instead.
- Agent name inside V1 JSON configuration.
- An enabled-only V1 MCP entry without a type.
- V1 experimental fields batch_tool, openTelemetry, primary_tools, and continue_loop_on_deny.
- V1 provider fields id, whitelist, and blacklist.
- V1 provider-model fields release_date, attachment, reasoning, temperature, experimental, a non-deprecated
  status, and boolean interleaved.

Ignoring these fields is intentional and is not a compatibility regression. If V2 does not preserve behavior identified
as supported elsewhere in this guide, follow the issue-reporting guidance in Troubleshooting.

## Agent files
V1 agent files may use agent/, agents/, mode/, or modes/. V2 still discovers all four directories. The preferred
V2 location is:
.opencode/agents/<name>.md

Files under a V1 mode/ or modes/ directory represent primary agents. When moving one into agents/, add
mode: primary to its frontmatter. Files under agent/ can move to agents/ without changing their path-derived ID.
When converting the frontmatter to native V2 fields:
- Keep the Markdown body as the agent's system instructions.
- Rename prompt to system when it appears in JSON configuration; file bodies do not need a system field.
- Rename disable to disabled and permission to permissions.
- Join model and variant as provider/model#variant.
- Set sampling and provider options on a model variant, as shown above.
- If a file sets a string name in frontmatter, that value is used as the agent ID instead of the file path; omit name or match the agents.<id> key in opencode.json so both merge into one agent.

V1 agent frontmatter is deprecated but still translated automatically. Each file is read as one format. A file that
uses any of permissions, request, system, or disabled is read as V2, and V1 fields in it, such as tools,
permission, or temperature, are ignored with a warning in the log. Other files that use V1 fields are read
as V1. Convert a file's frontmatter all at once rather than mixing the two formats. See Agents.

## Command files
V1 command files may use command/ or commands/. V2 discovers both. The preferred location is:
.opencode/commands/<name>.md

Move files from command/ to the same relative path under commands/ to preserve command names. The Markdown body remains
the command template, and description and agent frontmatter keep the same names. Rename subtask to subagent to use
the native name for background delegation. If frontmatter has separate
model and variant fields, append the variant to the model and remove variant:

# V1
model: anthropic/claude-sonnet-5-5
variant: high
subtask: true

# V2
model: anthropic/claude-sonnet-5-5#high
subagent: true
See Commands.

[Skill files, Instruction files, Terminal client configuration, Plugins, Server API and clients,
Server authentication, Verify your setup: omitted]
