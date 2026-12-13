# Source: https://opencode.ai/docs/policies/

<!-- Captured 2026-12-13 with ingest_url for Q7 of the 2026-12-12 topic (OpenCode's sub-agents and
     permissions): the hard-deny "policies" layer that sits above per-agent permissions, its
     tool.use form (including subagent:<id> and shell:<pattern>), and its precedence across global,
     system and project files. Publisher: OpenCode documentation site (opencode.ai). Page carries no
     date; it names client versions 2.2.3 and 2.2.6 as minimums for some actions: published = undated.

     THIS FILE IS AN EXCERPT. Reproduced as fetched: intro, Configure, Statements, Matching, Order,
     Tools, the MCP servers/skills/plugins table, Precedence. OMITTED (marked "[omitted]"): Providers,
     Integrations (it carries an example organisation account ID), Upgrading from integration.use,
     Web search, Remote access, Console. Re-fetch the URL for the whole page.
     Transcription notes: navigation text and Copy-button labels dropped; tables re-laid as
     "a | b" rows; non-ASCII replaced with ASCII (curly quotes -> straight). -->

Policies

Policies decide whether OpenCode may perform an action on a named resource. They are
authored under policies and can also be delivered by a connected
OpenCode Console workspace.

Policies are separate from permissions. Permissions are per-agent tool
rules that can allow, deny, or ask. Policies are binary, never prompt, and only
ever tighten what permissions and providers would otherwise allow.

## Configure
Deny one provider everywhere by adding a statement to opencode.jsonc:
{
  "$schema": "https://opencode.ai/config.json",
  "policies": [{ "action": "provider.use", "resource": "openai", "effect": "deny" }],
}
A denied provider disappears from the catalog and model selection even when it has
valid credentials.

Earlier releases read policies from experimental.policies. That key still works and
merges into policies:
{
  "experimental": {
    "policies": [{ "action": "provider.use", "resource": "openai", "effect": "deny" }],
  },
}

## Statements
Each statement has three fields:

Field    | Values | Meaning
action   | provider.use, tool.use, integration.connect, integration.use, mcp.use, skill.use, plugin.use, websearch.use, experimental.server.pair | The operation being controlled
resource | string or wildcard pattern | What the statement applies to; depends on the action
effect   | allow, deny | The decision when this statement matches

Statements that fail validation are dropped with a warning in the server log and
the rest of the list still applies. Check the log after editing a deny.

## Matching
Resources use the same whole-value wildcards as permissions: * matches zero or
more characters and ? matches one.
{
  "policies": [{ "action": "provider.use", "resource": "company-*", "effect": "deny" }],
}
This denies company-us and company-eu. A pattern ending in " *" also matches the
value without arguments, so shell:git push * covers git push on its own.

## Order
When several statements match, the last one wins. There is no specificity rule, so
put broad statements first and exceptions after them. If nothing matches, the
action is allowed.
{
  "policies": [
    { "action": "provider.use", "resource": "*", "effect": "deny" },
    { "action": "provider.use", "resource": "anthropic", "effect": "allow" },
  ],
}
Only Anthropic remains available.

## Providers
[omitted]

## Tools
tool.use statements hard-deny a permission check. The resource is
<action>:<value>, matched against every resource the tool checks.
{
  "policies": [
    { "action": "tool.use", "resource": "shell:git push *", "effect": "deny" },
    { "action": "tool.use", "resource": "edit:*.env", "effect": "deny" },
    { "action": "tool.use", "resource": "webfetch:*", "effect": "deny" },
  ],
}
A denied check fails with Blocked by configuration policy instead of prompting. It
applies after agent rules and saved approvals, so it overrides an ask and an
"Allow always" approval alike.

Pattern                    | Blocks
shell:*                    | Every shell command
read:*/.ssh/*              | Reading SSH material
external_directory:*       | Any access outside the Location or worktree
subagent:general           | Launching one subagent
github_delete_repository:* | One MCP tool
*                          | Everything not already denied

A tool.use statement with allow never grants access. It only lifts an earlier
broader deny, after which the agent's own rules decide.
{
  "policies": [
    { "action": "tool.use", "resource": "shell:*", "effect": "deny" },
    { "action": "tool.use", "resource": "shell:git status *", "effect": "allow" },
  ],
}
git status falls back to the agent's shell rule; every other command is blocked.

## Integrations
[omitted]

## MCP servers, skills, and plugins

Action     | Resource
mcp.use    | An MCP server by its configured name
skill.use  | A skill by its ID
plugin.use | A plugin by unversioned package name or absolute path

[rest of section omitted: plugin source matching and an example]
A denied MCP server or skill is removed, and a denied plugin is not loaded, however
it was configured.

## Upgrading from integration.use / Web search / Remote access
[omitted; the page states that clients older than 2.2.3 ignore mcp.use, skill.use and
plugin.use, and clients older than 2.2.6 ignore websearch.use]

## Precedence
Ordinary settings let the nearest configuration win. Policies reverse that: statements
from broader configuration are evaluated later, so they override narrower ones. Managed
configuration and the connected Console always outrank user and project files.

Authority   | Source
1 (highest) | MDM / Group Policy: macOS managed preferences (/Library/Managed Preferences/ai.opencode.managed.plist) or the Windows registry (HKLM\SOFTWARE\Policies\opencode)
2           | System opencode.json(c) (/Library/Application Support/opencode, /etc/opencode, %ProgramData%\opencode)
3           | Connected OpenCode Console workspace
4           | Global ~/.config/opencode/opencode.json(c)
5           | Direct opencode.json(c); outer directories beat inner ones
6 (lowest)  | .opencode/opencode.json(c); outer directories beat inner ones

A repository cannot re-enable a provider you deny globally:
~/.config/opencode/opencode.jsonc
{
  "policies": [{ "action": "provider.use", "resource": "openai", "effect": "deny" }],
}
project/opencode.jsonc
{
  "policies": [{ "action": "provider.use", "resource": "openai", "effect": "allow" }],
}
openai stays denied. Within one file, statements keep their written order.

## Console
[omitted]

Note: Policies do not configure endpoints or credentials, and they cannot make an unusable provider usable. They also do not
sandbox plugin code: a denied provider is blocked on the normal provider and model path.
