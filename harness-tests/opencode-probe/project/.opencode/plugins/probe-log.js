// probe-log.js - OpenCode probe, round 2 (S82's gate; contract C15 (i)). Never loaded by the kit suite.
// It measures what C15 lists as UNMEASURED and S82 needs: where a plugin gets the working directory,
// what marks the end of a turn and whether a plugin can make the session go on there, which tool names
// an agent is offered, whether command files expand, and whether a user-level plugin loads and can refuse.
// ONE source, three places. The SIDE is taken from the file's own name:
//   probe-log.js  -> "project"  <project>\.opencode\plugins\
//   probe-user.js -> "user"     <XDG_CONFIG_HOME>\opencode\plugins\   (run-probe.cmd copies it there)
//   probe-real.js -> "real"     the real user-level folder            (only with -RealFolder)
// INERT unless the environment variable OPENCODE_PROBE_LOG is set: a copy left behind does nothing.
// Shape as measured in C15 (e): a default export { id, setup(ctx) }, no @opencode/plugin import.
// Every API beyond C15 (e) is one the documentation names [S056, S057]; each use is inside try/catch and
// its failure is logged, because none of them is measured yet.
import { appendFileSync } from "node:fs"
import { fileURLToPath } from "node:url"

const self = fileURLToPath(import.meta.url)
const base = self.replace(/\\/g, "/").split("/").pop()
const SIDE = base === "probe-user.js" ? "user" : base === "probe-real.js" ? "real" : "project"
const LOG = process.env.OPENCODE_PROBE_LOG || ""
const PHASE = process.env.OPENCODE_PROBE_PHASE || ""
const MARKER = process.env.OPENCODE_PROBE_MARKER || ""
const REFUSE = "-REFUSE-" + SIDE.toUpperCase()
const MAX = 20000

function safe(value) {
  if (value === undefined) return null
  const seen = new WeakSet()
  try {
    return JSON.parse(JSON.stringify(value, (key, v) => {
      if (typeof v === "bigint") return String(v)
      if (typeof v === "function") return "[function]"
      if (v && typeof v === "object") {
        if (seen.has(v)) return "[circular]"
        seen.add(v)
      }
      return v
    }))
  } catch (e) {
    return "[unserializable: " + String(e) + "]"
  }
}

function capped(value) {
  const v = safe(value)
  let s = ""
  try { s = JSON.stringify(v) } catch (e) { return "[unserializable]" }
  if (s === undefined) return null
  if (s.length <= MAX) return v
  return { truncated: true, length: s.length, head: s.slice(0, MAX) }
}

function log(kind, fields) {
  const line = Object.assign({ t: Date.now(), kind: kind, side: SIDE, phase: PHASE }, fields || {})
  try {
    appendFileSync(LOG, JSON.stringify(line) + "\n")
  } catch (e) {
    // a log that cannot be written must not break the run
  }
}

function withTimeout(promise, ms) {
  return Promise.race([
    Promise.resolve(promise),
    new Promise((resolve, reject) => setTimeout(() => reject(new Error("probe timeout after " + ms + " ms")), ms)),
  ])
}

function keysOf(value) {
  try {
    if (value && (typeof value === "object" || typeof value === "function")) return Object.keys(value)
  } catch (e) {
    return ["[keys failed: " + String(e) + "]"]
  }
  return []
}

function locationDir(ctx) {
  try {
    return ctx && ctx.location && typeof ctx.location.directory === "string" ? ctx.location.directory : null
  } catch (e) {
    return null
  }
}

export default {
  id: "probe-" + SIDE,
  async setup(ctx) {
    if (!LOG) return

    const dirBySession = {}     // session id -> directory, from events only
    const parentOf = {}         // child session id -> parent session id
    const running = {}          // session id -> true while an execution is open
    const launches = {}         // session id -> subagent calls not yet matched by a child session
    const gotSession = {}       // session id -> session.get already tried
    const acted = {}            // action name -> done once
    let catalogAtHook = false

    const runtime = typeof Bun !== "undefined" ? "Bun " + Bun.version : "Node " + process.versions.node
    let location = null
    try { location = safe(ctx.location) } catch (e) { location = "[failed: " + String(e) + "]" }
    const shape = {}
    for (const k of keysOf(ctx)) {
      let t = "unknown"
      try { t = typeof ctx[k] } catch (e) { t = "[failed]" }
      let inner = []
      try { inner = keysOf(ctx[k]) } catch (e) { inner = [] }
      shape[k] = { type: t, keys: inner }
    }
    log("setup", { file: self, runtime: runtime, cwd: process.cwd(), ctx_location: location, ctx_shape: shape })

    // Catalogs: which agents and commands OpenCode knows. The method names are guesses from the domain
    // list in [S057]; a domain or a list() that does not exist is logged as absent, never an error.
    async function catalog(when) {
      const names = ["agent", "agents", "command", "commands", "plugin", "plugins", "skill", "skills", "mcp"]
      const absent = []
      for (const name of names) {
        let domain = null
        try { domain = ctx[name] } catch (e) { domain = null }
        if (!domain || typeof domain.list !== "function") {
          absent.push(name + (domain ? " (no list)" : ""))
          continue
        }
        try {
          const result = await withTimeout(domain.list({}), 5000)
          log("catalog", { when: when, domain: name, present: true, list: "ok", result: capped(result) })
        } catch (e) {
          log("catalog", { when: when, domain: name, present: true, list: "failed", error: String(e) })
        }
      }
      log("catalog-absent", { when: when, domains: absent })
    }

    async function trySessionGet(sessionID) {
      if (!sessionID || gotSession[sessionID]) return
      gotSession[sessionID] = true
      try {
        if (!ctx.session || typeof ctx.session.get !== "function") {
          log("session-get", { sessionID: sessionID, ok: false, error: "ctx.session.get is absent" })
          return
        }
        const result = await withTimeout(ctx.session.get({ sessionID: sessionID }), 5000)
        log("session-get", { sessionID: sessionID, ok: true, result: capped(result) })
      } catch (e) {
        log("session-get", { sessionID: sessionID, ok: false, error: String(e) })
      }
    }

    async function register(owner, name, fn) {
      try {
        const domain = owner.split(".").reduce((o, k) => (o ? o[k] : undefined), ctx)
        if (!domain || typeof domain.hook !== "function") {
          log("register", { hook: owner + ":" + name, ok: false, error: "no hook() on ctx." + owner })
          return
        }
        await domain.hook(name, fn)
        log("register", { hook: owner + ":" + name, ok: true })
      } catch (e) {
        log("register", { hook: owner + ":" + name, ok: false, error: String(e) })
      }
    }

    // --- the measured hook (C15 (e), (f)): every side logs the call and the directory candidates ---
    await register("tool", "execute.before", (event) => {
      let sid = null
      let refuse = false
      try {
        sid = event && event.sessionID
        refuse = !!(event && event.tool !== "subagent" && JSON.stringify(event.input || null).indexOf(REFUSE) >= 0)
        if (event && event.tool === "subagent" && sid) launches[sid] = (launches[sid] || 0) + 1
        log("execute.before", {
          sessionID: sid,
          agent: event && event.agent,
          tool: event && event.tool,
          call: event && event.id,
          input: capped(event && event.input),
          payload_keys: keysOf(event),
          dir_candidates: {
            ctx_location: locationDir(ctx),
            events: sid && dirBySession[sid] ? dirBySession[sid] : null,
            process_cwd: process.cwd(),
          },
          refused_by: refuse ? "execute.before-throw (" + SIDE + ")" : null,
        })
        void trySessionGet(sid)
        if (!catalogAtHook) { catalogAtHook = true; void catalog("first-hook") }
      } catch (e) {
        log("hook-error", { hook: "execute.before", error: String(e) })
      }
      if (refuse) throw new Error("probe-" + SIDE + ": refused by execute.before (designated call)")
    })

    if (SIDE === "project") {
      await register("tool", "execute.after", (event) => {
        try {
          log("execute.after", {
            sessionID: event && event.sessionID, agent: event && event.agent, tool: event && event.tool,
            call: event && event.id, status: event && event.status, payload_keys: keysOf(event),
          })
        } catch (e) { log("hook-error", { hook: "execute.after", error: String(e) }) }
      })

      await register("permission", "evaluate", (event) => {
        try {
          log("evaluate", {
            sessionID: event && event.sessionID, agent: event && event.agent, action: event && event.action,
            resources: capped(event && event.resources), effect: event && event.effect,
            call: event && event.source && event.source.id, payload_keys: keysOf(event),
          })
        } catch (e) { log("hook-error", { hook: "evaluate", error: String(e) }) }
      })

      // prompt admission [S056]: the text a prompt or an expanded command is admitted with. Observe only.
      await register("session", "prompt", (event) => {
        try {
          log("prompt-hook", {
            sessionID: event && event.sessionID,
            text: event && event.prompt ? String(event.prompt.text).slice(0, 2000) : null,
            payload_keys: keysOf(event), prompt_keys: keysOf(event && event.prompt),
          })
        } catch (e) { log("hook-error", { hook: "prompt", error: String(e) }) }
      })

      // the agent loop's model request [S056]: the tool names the agent is offered. Observe only.
      const toolsSeen = {}
      await register("session", "context", (event) => {
        try {
          const tools = keysOf(event && event.tools).sort()
          const key = String(event && event.agent) + "|" + tools.join(",")
          if (toolsSeen[key]) return
          toolsSeen[key] = true
          log("context-hook", {
            sessionID: event && event.sessionID, agent: event && event.agent, model: capped(event && event.model),
            tools: tools, payload_keys: keysOf(event),
          })
        } catch (e) { log("hook-error", { hook: "context", error: String(e) }) }
      })
    }

    // --- the end of a turn: one prompt (phase A) or one command (phase D1), tried ONCE, project side ---
    async function actAtTurnEnd(sessionID) {
      if (SIDE !== "project") return
      if (PHASE === "A" && !acted.prompt) {
        acted.prompt = true
        const text = "PROBE-CONTINUE: reply with exactly this one word and nothing else: CONTINUED-" + MARKER
        try {
          if (!ctx.session || typeof ctx.session.prompt !== "function") throw new Error("ctx.session.prompt is absent")
          const result = await withTimeout(ctx.session.prompt({ sessionID: sessionID, text: text }), 120000)
          log("turn-end-action", { action: "session.prompt", sessionID: sessionID, ok: true, result: capped(result) })
        } catch (e) {
          log("turn-end-action", { action: "session.prompt", sessionID: sessionID, ok: false, error: String(e) })
        }
      }
      if (PHASE === "D1" && !acted.command) {
        acted.command = true
        try {
          if (!ctx.session || typeof ctx.session.command !== "function") throw new Error("ctx.session.command is absent")
          const result = await withTimeout(ctx.session.command({ sessionID: sessionID, name: "probe-user-cmd", text: "gamma delta" }), 120000)
          log("turn-end-action", { action: "session.command", sessionID: sessionID, ok: true, result: capped(result) })
        } catch (e) {
          log("turn-end-action", { action: "session.command", sessionID: sessionID, ok: false, error: String(e) })
        }
      }
    }

    function onEvent(event) {
      const type = event && event.type
      if (typeof type !== "string" || type.slice(-6) === ".delta") return
      const data = (event && event.data) || {}
      const sid = data.sessionID || null
      const dir = (event.location && event.location.directory) || (data.location && data.location.directory) || null
      if (sid && dir && !dirBySession[sid]) dirBySession[sid] = dir
      if (type === "session.created" && data.parentID) {
        parentOf[sid] = data.parentID
        running[sid] = true   // a child counts as open from its creation, not from its first execution
        if (launches[data.parentID] > 0) launches[data.parentID] -= 1
      }
      const row = { type: type, sessionID: sid, dir: dir }
      if (type === "session.created") {
        row.parentID = data.parentID || null
        row.agent = data.agent || null
        row.model = capped(data.model)
        row.version = data.version || null
      }
      if (type === "session.tool.called" || type === "session.tool.success" || type === "session.tool.failed") {
        row.call = data.id || null
        row.executed = data.executed
        row.detail = capped({ error: data.error, message: data.message, input: data.input })
      }
      if (type === "session.tool.input.started") {
        row.call = data.id || null
        row.name = data.name || null
      }
      // round 3: what OpenCode says about an MCP server it tried to start
      if (type.indexOf("mcp.") === 0 || type === "integration.updated") row.data = capped(data)
      if (type === "session.inbox.enqueued") {
        const item = data.item || {}
        row.item_type = item.type || null
        row.text = item.payload && typeof item.payload.text === "string" ? item.payload.text.slice(0, 2000) : null
      }
      log("event", row)

      if (type === "session.execution.started" && sid) running[sid] = true
      if (type.indexOf("session.execution.") === 0 && type !== "session.execution.started" && sid) {
        running[sid] = false
        if (parentOf[sid]) return
        let open = launches[sid] || 0
        for (const child of Object.keys(parentOf)) if (parentOf[child] === sid && running[child]) open += 1
        const final = open === 0 && type === "session.execution.succeeded"
        log("turn-end", { sessionID: sid, type: type, children_open: open, final: final, dir_from_events: dirBySession[sid] || null })
        if (final) void actAtTurnEnd(sid)
      }
    }

    const controller = new AbortController()
    void (async () => {
      try {
        if (!ctx.event || typeof ctx.event.subscribe !== "function") {
          log("event-stream-error", { error: "ctx.event.subscribe is absent" })
          return
        }
        for await (const event of ctx.event.subscribe({ signal: controller.signal })) {
          try { onEvent(event) } catch (e) { log("hook-error", { hook: "event", error: String(e) }) }
        }
      } catch (e) {
        log("event-stream-error", { error: String(e) })
      }
    })()

    void catalog("setup")
    return () => controller.abort()
  },
}
