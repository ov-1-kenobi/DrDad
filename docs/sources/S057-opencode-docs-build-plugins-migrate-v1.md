# Source: https://opencode.ai/docs/build/plugins/migrate-v1/
<!-- Captured 2026-12-13 with ingest_url for Q8 of the 2026-12-12 topic (OpenCode's hooks): the V1 -> V2
     hook mapping, the V2 example that refuses a tool call by throwing in tool execute.before, the
     session.idle event, and the removal of V1's Bun shell helper. Publisher: OpenCode documentation site
     (opencode.ai), "Build > Plugins > Migrate from V1". Page carries no date: published = undated.
     EXCERPT. KEPT: intro and warning, Migrate plugin configuration, Replace the entrypoint, Migrate the
     context (table), Register hooks in setup (examples and the hook table), Migrate events and cleanup,
     Verify a ported plugin. OMITTED (marked "[omitted]"): Migrate the catalog domain, Migrate request hooks,
     Migrate custom tools, Migrate options and persistent state, Support V1 and V2 from one package (the
     same text is in S056).
     Transcription notes: navigation text and Copy-button labels dropped; the two tables rendered as
     "V1 -> V2" lines; code blocks marked with ```; non-ASCII replaced with ASCII (curly apostrophes -> ',
     ellipsis -> ...). Text otherwise as fetched. -->

Migrate plugins from V1

Plugin configuration can be normalized automatically, but plugin implementation code must be ported. V1 plugin functions
return one object containing tools and hooks. A V2 plugin default-exports a definition with an id and setup(ctx);
setup registers hooks, transforms, tools, and subscriptions through the context.

Warning: V1 plugin implementations do not run in V2. Moving a file or renaming its config entry is not enough.

## Migrate plugin configuration
Rename plugin to plugins. Replace a package-and-options tuple with an object:
```
// V1
{
  "plugin": [
    "opencode-example-plugin",
    ["./plugin/local.ts", { "enabled": true }]
  ]
}

// V2
{
  "plugins": [
    "opencode-example-plugin",
    {
      "package": "./plugin/local",
      "options": { "enabled": true }
    }
  ]
}
```
V2 discovers local plugins from both .opencode/plugin/ and .opencode/plugins/; use .opencode/plugins/ for V2 files.
Configured local paths must name directories. For the example above, move the ported implementation to
./plugin/local/index.ts; a configured ./plugin/local.ts file is skipped with a warning in the log.
Keep supporting modules beside the plugin when moving it. Local plugins and package plugins use the same implementation
API.

## Replace the entrypoint
Change the package import, replace the exported plugin function with Plugin.define, and move initialization into
setup.

V1
```
import type { Plugin } from "@opencode-ai/plugin"

export const ExamplePlugin: Plugin = async ({ directory, project, client }) => {
  await client.app.log({
    body: { service: "example", level: "info", message: `Loaded for ${project.id}` },
  })

  return {
    // V1 tools and hooks
  }
}
```
V2
```
import { Plugin } from "@opencode/plugin"

export default Plugin.define({
  id: "example",
  async setup(ctx) {
    await ctx.storage.set("last-project", ctx.location.project.id)
    console.log(`Loaded for ${ctx.location.directory}`)
  },
})
```
Every V2 plugin needs a stable id. Plugin storage is scoped by this ID, and the ID also identifies the plugin in status
and diagnostics. Published plugins should depend on a version of @opencode/plugin compatible with the OpenCode release
they target.

## Migrate the context
The V2 context is both an OpenCode client and the plugin API. Most operations are grouped by domain instead of
living on a separate client property.

V1 -> V2
- directory -> ctx.location.directory
- project -> ctx.location.project
- client -> Domain methods such as ctx.session, ctx.permission, ctx.agent
- plugin options argument -> ctx.options
- returned dispose() hook -> cleanup function returned by setup
- returned event hook -> ctx.event.subscribe()
- returned config, model, or tool changes -> a domain transform(...)
- $ Bun shell helper -> import and manage the process API your plugin uses

ctx.location describes the location where this plugin instance loaded. It is not the location of every session or event
the plugin may observe. Read the session or event data when that distinction matters.
The context exposes many more domains than the table lists, including commands, integrations, MCP servers, references,
skills, storage, VCS, worktrees, and web search. See the complete plugin context.

[omitted: Migrate the catalog domain]

## Register hooks in setup
V1 returns hooks by string key. V2 registers each hook on the domain that owns the operation. The callback receives one
mutable event instead of separate input and output objects.

V1
```
import type { Plugin } from "@opencode-ai/plugin"

export const GuardPlugin: Plugin = async () => ({
  "tool.execute.before": async (input, output) => {
    if (input.tool === "read" && output.args.filePath.includes(".env")) {
      throw new Error("Do not read .env files")
    }
  },
  "shell.env": async (_input, output) => {
    output.env.COMPANY_ENV = "development"
  },
})
```
V2
```
import { Plugin } from "@opencode/plugin"

export default Plugin.define({
  id: "company.guard",
  async setup(ctx) {
    await ctx.tool.hook("execute.before", (event) => {
      const input = event.input as { filePath?: string }
      if (event.tool === "read" && input.filePath?.includes(".env")) {
        throw new Error("Do not read .env files")
      }
    })

    await ctx.shell.hook("create.before", (event) => {
      event.env.COMPANY_ENV = "development"
    })
  },
})
```
Registrations stay active for the plugin's lifetime and are disposed when it unloads. Retain the returned registration
only when the plugin needs to remove that particular hook or transform earlier with registration.dispose().
Use this table to find the closest V2 API for each V1 hook:

V1 hook -> V2 API
- event -> ctx.event.subscribe()
- dispose -> cleanup function returned by setup
- config -> transforms on the affected domains
- tool map -> ctx.tool.transform(...)
- auth -> ctx.integration.transform(...) and integration APIs
- provider -> ctx.provider.transform(...) and ctx.model.transform(...)
- chat.message -> ctx.session.hook("prompt", ...)
- chat.params -> ctx.session.hook("context", ...)
- chat.headers -> ctx.session.hook("model.request", ...) or "http.request"
- permission.ask -> ctx.permission.hook("evaluate", ...)
- command.execute.before -> command transforms or the prompt hook, depending on intent
- tool.execute.before -> ctx.tool.hook("execute.before", ...)
- tool.execute.after -> ctx.tool.hook("execute.after", ...)
- shell.env -> ctx.shell.hook("create.before", ...)
- tool.definition -> ctx.tool.transform(...)
- experimental.chat.system.transform -> ctx.session.hook("context", ...) and edit event.system
- experimental.chat.messages.transform -> ctx.session.hook("context", ...) and edit event.messages
- experimental.session.compacting -> ctx.session.hook("compaction", ...)

These are migration destinations, not always exact renames. In particular, the V2 prompt hook runs before durable
prompt admission, while context runs immediately before an agent model request. Register context, compaction,
generate, and title separately if a transformation must apply to every model request kind.
There is no direct V2 hook corresponding to every experimental V1 hook. Re-evaluate plugins that use
experimental.compaction.autocontinue, experimental.provider.small_model, or experimental.text.complete against the
V2 session, provider, model, and event APIs rather than preserving an internal lifecycle assumption.
command.execute.before also has no one-to-one global hook. Register a command with ctx.command.transform when the
plugin owns that command. Use the prompt hook when the real intent is to modify prompts submitted by commands and other
prompt sources.

[omitted: Migrate request hooks, Migrate custom tools]

## Migrate events and cleanup
V1's event callback becomes an async subscription to the public server event stream. Abort it from the cleanup function
returned by setup.
```
import { Plugin } from "@opencode/plugin"

export default Plugin.define({
  id: "notifications",
  setup(ctx) {
    const controller = new AbortController()

    void (async () => {
      for await (const event of ctx.event.subscribe({ signal: controller.signal })) {
        if (event.type === "session.idle") console.log("Session completed")
      }
    })()

    return () => controller.abort()
  },
})
```
Use the cleanup function for timers, subprocesses, sockets, and other resources the plugin owns. Hook and transform
registrations are scoped to the plugin and are cleaned up automatically.

[omitted: Migrate options and persistent state; Support V1 and V2 from one package - "V1 object entrypoints are
supported in OpenCode 1.18.29 and newer"]

## Verify a ported plugin
For each plugin:
- Confirm its ID and source appear in the active plugin list.
- Exercise every registered hook, transform, tool, command, and event subscription.
- Verify cleanup by reloading or removing the plugin.
- Test plugin options and persisted state with a clean project.
- For a published package, test the installed package rather than only a workspace-linked copy.
