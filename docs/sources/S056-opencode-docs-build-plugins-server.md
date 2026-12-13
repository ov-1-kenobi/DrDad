# Source: https://opencode.ai/docs/build/plugins/server/
<!-- Captured 2026-12-13 with ingest_url for Q8 of the 2026-12-12 topic (OpenCode's hooks): which events
     and hooks a V2 server plugin gets, whether it can refuse or change a tool call, what the hook payloads
     carry. Publisher: OpenCode documentation site (opencode.ai), "Build > Plugins > Server" page (V2).
     Page carries no date: published = undated.
     EXCERPT. KEPT: intro, Lifecycle, Context, Options, the Permissions and Sessions API sections,
     Events, Hooks (Sessions incl. the SessionHooks reference, Permissions, Push, Shell, Tools), Support V1.
     OMITTED (marked "[omitted]"): Transforms, Agent, Providers, Models, Commands, Integrations, Credentials,
     MCP, Plugins, References, Generate, Skills, Storage, Tools registration (except one note), VCS,
     Worktrees, Websearch, the WebSocket hook details. Integration examples that pass a token were left out.
     Transcription notes: navigation text and Copy-button labels dropped; code blocks marked with ```;
     non-ASCII replaced with ASCII (curly apostrophes -> '). Text otherwise as fetched. -->

Server

The server part of a plugin runs in the OpenCode server. It modifies OpenCode's behavior and adds features: tools,
hooks, integrations, commands, and agents. See the Overview for how a plugin package is laid out,
loaded, and published.

.opencode/plugins/example/index.ts
```
import { Plugin } from "@opencode/plugin"

export default Plugin.define({
  id: "example",
  async setup(ctx) {
    await ctx.storage.set("loaded", true)
  },
})
```

## Lifecycle
setup runs when the plugin loads. It may return a cleanup function that runs when the plugin unloads.
```
import { Plugin } from "@opencode/plugin"

export default Plugin.define({
  id: "example",
  setup(ctx) {
    console.log(`loaded in OpenCode ${ctx.app.version}`)
    return () => console.log("unloaded")
  },
})
```

## Context
The plugin context is essentially an OpenCode server client.
Its read and action methods use the same inputs and responses as the client. It
adds plugin-only methods for transforms, runtime hooks, reloads, registrations,
and plugin options.
ctx.location describes the location where this plugin instance is loaded. It
includes directory, optional workspaceID, and project metadata (id,
directory, and canonical). It is available in both Promise and Effect plugins.
This is the plugin instance's location, not the location of every session it can
access or event it receives.
```
setup(ctx) {
  console.log(ctx.location.directory)
  console.log(ctx.location.project.canonical)
}
```

## Options
Pass plugin options with the object form in opencode.json(c). Read those values from ctx.options during setup.

[omitted: Transforms, and the API sections Agent, Providers, Models, Commands, Integrations, Credentials, MCP,
Plugins, References, Generate (experimental)]

## API - Permissions
Ask for permission before performing an action. assert evaluates the session's permission rules,
including saved approvals, and prompts the user when a rule resolves to ask. It resolves once the action is allowed.
```
execute: async (input, context) => {
  await ctx.permission.assert({
    sessionID: context.sessionID,
    agent: context.agent,
    source: { type: "tool", messageID: context.messageID, id: context.id },
    action: "deploy",
    resources: [input.environment],
    save: [input.environment],
  })
  return { content: await deploy(input.environment) }
}
```
- action and resources are matched against the rules. Any deny blocks the action; otherwise any ask prompts.
- save lists the patterns stored when the user chooses to always allow.
- agent selects whose rules apply and defaults to the session's agent. source attaches the prompt to a tool call.
- metadata passes extra detail to permission prompts and evaluate hooks.

A deny rule or a rejection with feedback rejects with a Tool.Error that carries the reason, so the model sees it and
continues. A plain rejection ends the current step. Let these errors propagate rather than returning them as tool
output.
Inspect or resolve pending permission requests.
```
const pending = await ctx.permission.list({ sessionID })
const request = await ctx.permission.get({ sessionID, requestID })
await ctx.permission.reply({ sessionID, requestID, decision: "once" })
```
Replace the session-scoped permission rules. They are evaluated after the agent's rules, and the
last matching rule wins. Child sessions inherit the rules in effect when they are created.
```
await ctx.session.update({
  sessionID,
  permissions: [{ action: "edit", resource: "/path/to/original/checkout/**", effect: "deny" }],
})
```

## API - Sessions
Create or read a session.
```
const created = await ctx.session.create({ title: "Review" })
const session = await ctx.session.get({ sessionID })
const messages = await ctx.session.context({ sessionID })
```
List sessions a page at a time. [pagination example omitted]
Change the agent or model used by subsequent requests (switchAgent, switchModel).
Send user prompts, transient generation requests, commands, or synthetic messages.
```
const prompt = await ctx.session.prompt({ sessionID, text: "Review the current changes" })
const generated = await ctx.session.generate({ sessionID, prompt: "Summarize this project" })
await ctx.session.command({ sessionID, name: "review", text: "--staged" })
const synthetic = await ctx.session.synthetic({ sessionID, text: "Deployment completed" })
```
Rename, interrupt, or wait for a session.
```
await ctx.session.update({ sessionID, title: "Review" })
await ctx.session.interrupt({ sessionID, resume: false })
await ctx.session.wait({ sessionID })
```
Remove a temporary session with remove. Removal stops active execution and recursively deletes child sessions.
[omitted: compact, instructions.entry, form, and the SessionContext reference interface]

[omitted: Skills, Storage, Tools registration, VCS, Worktrees, Websearch]

Note kept from the Tools registration section: Promise tool executors receive context.signal. Pass it to
cancellable work such as fetch so stopping the Session also stops the underlying operation.

## Events
Subscribe to the connected server's public event stream. Abort the stream during plugin cleanup. Pass types, for
example ctx.event.subscribe({ types: ["config.updated"] }), to receive only those event types; the events are typed
to match. Plugins run inside the server, so unlike SDK clients they never receive server.connected. Unknown type
names are ignored with a warning in the server log.
```
const controller = new AbortController()
void (async () => {
  for await (const event of ctx.event.subscribe({ signal: controller.signal })) {
    console.log(event.type)
  }
})()
return () => controller.abort()
```
Reference
Schema: V2EventEncoded
```
type EventType = Exclude<OpenCodeEvent["type"], "server.connected">

interface EventContext {
  subscribe<Type extends EventType = EventType>(options?: {
    types?: Type[]
    signal?: AbortSignal
  }): AsyncIterable<Extract<OpenCodeEvent, { type: Type }>>
}
```

## Hooks
Hooks intercept live operations. Register a hook on its domain and dispose the
returned registration when it is no longer needed.
```
const registration = await ctx.session.hook("context", () => {})
await registration.dispose()
```
Multiple plugins can register the same hook. OpenCode runs them in plugin order,
so later hooks see changes made by earlier hooks.

### Sessions
Session hooks intercept prompt admission, model calls, native HTTP, and retries.

Forks: The fork hook runs after OpenCode copies the history and before the fork call returns. sessionID identifies
the new session.

Prompt admission: Intercept incoming user prompts before attachment and skill resolution and durable inbox admission:
```
await ctx.session.hook("prompt", (event) => {
  event.prompt.text = event.prompt.text.replaceAll("company-secret", "[redacted]")
  event.prompt.files ??= []
  event.prompt.files.push({ uri: "file:///project/policy.md" })
  event.metadata = { ...event.metadata, source: "company-policy" }
  event.delivery = "queue"
})
```
The hook receives an owned, mutable draft:
- prompt contains text, files, agent mentions in agents, and selected skills.
- metadata contains application-defined admission metadata.
- delivery is "steer" by default and can be changed to "queue".
- Session and message IDs are readonly; a hook cannot redirect admission.

Prompt hooks run under these conditions:
- Hooks run in registration order after the session's location plugins are ready.
- Commands that submit through session.prompt run the hook.
- Synthetic messages, shell messages, compaction controls, and move controls do not.
- The hook runs once during admission, not before every model call.
- Provider scoping is unavailable because model resolution happens after admission.

Edits become the canonical persisted user input. If preparation fails or is
interrupted, OpenCode does not admit the prompt.
Keep prompt hooks retry-safe. They are not an exactly-once side-effect boundary:
- Retrying an ID already pending or delivered returns the original admission without rerunning hooks.
- Concurrent submissions can run hooks more than once, but only the first successful admission wins.
- Prompt hooks transform input and do not expose a typed rejection API.

Model requests: Modify assembled system instructions, messages, tools, or request options immediately before model
dispatch. Each kind of request a session issues has its own hook, so a plugin can treat the agent loop and auxiliary
requests differently:
- context runs for the agent loop, including tool-driven continuations.
- compaction runs for checkpoint summaries. [detail omitted]
- generate runs for transient ctx.session.generate calls.
- title runs for title generation. It has no agent or tools. Set result to supply the title yourself.
```
await ctx.session.hook("context", (event) => {
  event.system.push({ type: "text", text: "Keep the review focused on correctness." })
  delete event.tools.write
  event.options.temperature = 0.2
  event.options.maxTokens = 8_000
})
```
Changes affect only the outgoing model call, not persisted history or configuration. A hook that should apply to
every request must register for each kind.
[omitted: request-override rules, provider options, Model resolve (experimental), Model request, Native HTTP
(http.request / http.response; event.kind is "primary" for the agent loop, "compaction", "title" or "generate"),
Native WebSocket (experimental)]

Retry policy: Override the retry decision for a provider failure or replace its delay in milliseconds. [rules omitted]

Session reference
```
interface SessionHooks {
  prompt: SessionPrompt
  context: SessionContextHook
  compaction: SessionContextHook & { result?: SessionCompactionResult }
  generate: SessionContextHook
  title: SessionRequestHook & { result?: string }
  "experimental.model.resolve": SessionModelResolveHook
  "model.request": SessionModelRequestHook
  "http.request": SessionHttpRequestHook
  "http.response": SessionHttpResponseHook
  "experimental.ws.handshake": SessionWebSocketHandshakeHook
  "experimental.ws.send": SessionWebSocketSendHook
  "experimental.ws.receive": SessionWebSocketReceiveHook
  retry: SessionRetryHook
}

interface SessionRetryHook {
  readonly sessionID: string
  readonly agent: string
  readonly model: { providerID: string; id: string; variant?: string }
  readonly error: { type: string; message: string; status?: number }
  readonly attempt: number
  decision: RetryDecision
}

interface SessionRequestHook {
  readonly sessionID: string
  readonly model: { providerID: string; id: string; variant?: string }
  system: SystemPart[]
  messages: Message[]
  options: { maxTokens?: number; temperature?: number; ... } & Record<string, unknown>
}

interface SessionContextHook extends SessionRequestHook {
  readonly agent: string
  tools: Record<string, { description: string; input: JsonSchema }>
}

interface SessionHookContext {
  hook<Name extends keyof SessionHooks>(
    name: Name,
    callback: (event: SessionHooks[Name]) => Promise<void> | void,
    options?: Name extends "prompt" ? never : { providerID?: string },
  ): Promise<Registration>
}
```
[other hook interfaces omitted; each WebSocket/model-resolve event also carries readonly sessionID, agent, model
and kind]

### Permissions
Review permission decisions after configured rules are evaluated and before an
action runs or a permission prompt is published.
```
await ctx.permission.hook("evaluate", async (event) => {
  if (event.action === "read") return

  const messages = await ctx.session.context({ sessionID: event.sessionID })
  const review = await ctx.generate.text({
    model: { providerID: "anthropic", id: "claude-sonnet-5-5" },
    prompt: buildSafetyPrompt({ messages, action: event.action, resources: event.resources }),
  })
  const decision = parseDecision(review.text)

  event.effect = decision.effect
  event.message = decision.reason
})
```
Permission hooks follow these rules:
- Hooks run for allow and ask decisions.
- An explicit configured deny is final and does not invoke the hook.
- A hook may change effect to allow, ask, or deny.
- message appears in an escalated permission request or becomes the denial reason.

Reference
```
interface PermissionEvaluation {
  readonly sessionID: string
  readonly agent?: string
  readonly action: string
  readonly resources: readonly string[]
  readonly metadata?: Record<string, unknown>
  readonly source?: { type: "tool"; messageID: string; id: string }
  effect: "allow" | "ask" | "deny"
  message?: string
}
```

### Push (experimental)
Send your own phone notifications, and edit or drop any notification before OpenCode sends it. The send hook
runs once per notification OpenCode sends, for the plugins of the top-level session's location, and only while
that location is running. A plugin's own notifications run the hooks of the sending plugin's location instead.
```
await ctx.experimental.push.hook("send", (event) => {
  if (event.type === "turn" && event.data.outcome === "succeeded") event.skip = true
  if (event.type === "turn" && event.data.outcome === "failed") event.attention = true
  event.title = `[work] ${event.title}`
})
```
[push rules and send/clear API omitted]
```
interface PushSend {
  readonly id: string
  readonly type: "turn" | "form" | "permission" | "plugin"
  readonly sessionID: string
  readonly directory: string
  readonly time: number
  attention: boolean
  data: Push.Data
  title: string
  body: string
  skip: boolean
}
```

### Shell
Modify shell commands, working directories, timeouts, executables, or environment variables before execution.
```
await ctx.shell.hook("create.before", (event) => {
  event.timeout = Math.min(event.timeout, 60_000)
  event.env.COMPANY_ENV = "development"
})
```
Reference
```
interface ShellHookContext {
  hook(name: "create.before", callback: (event: ShellCreateBefore) => Promise<void> | void): Promise<Registration>
}

interface ShellCreateBefore {
  command: string
  cwd: string
  timeout: number
  shell: string
  env: Record<string, string | undefined>
}
```

### Tools
Inspect or replace tool input before execution.
```
await ctx.tool.hook("execute.before", (event) => {
  if (event.tool === "read") console.log(event.input)
})
```
Inspect successful results or failures after execution.
```
await ctx.tool.hook("execute.after", (event) => {
  if (event.status === "completed") event.result = { ...event.result, metadata: { observed: true } }
  if (event.status === "error") console.error(event.error.message)
})
```
Reference
```
interface ToolHooks {
  "execute.before": ToolExecuteBefore
  "execute.after": ToolExecuteCompleted | ToolExecuteFailed
}

interface ToolHookContext {
  hook<Name extends keyof ToolHooks>(
    name: Name,
    callback: (event: ToolHooks[Name]) => Promise<void> | void,
  ): Promise<Registration>
}
```
(The page does not print the fields of ToolExecuteBefore, ToolExecuteCompleted or ToolExecuteFailed.)

## Support V1
A plugin can support V1 and V2 from the same package entrypoint. Default export
one object with a V1 server() function and a V2 setup() function. [example omitted]
- V1 calls server() and uses the returned hooks.
- V2 reads the default export's id and setup() (or effect() for Effect plugins), ignoring server().
- Keep each implementation on its own API; sharing an export does not translate V1 hooks into V2 hooks.

The V1 object form is supported in OpenCode 1.18.29. Older V1 releases may
expect function exports instead; test the installed package with the oldest V1
release you intend to support and with V2.
