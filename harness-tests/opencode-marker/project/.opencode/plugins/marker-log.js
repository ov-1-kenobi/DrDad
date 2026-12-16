// marker-log.js - test plugin for the OpenCode marker test (S80, T80.1). Never loaded by the kit suite.
// Shape: an ES module whose default export has an id and setup(ctx) [S057, S058, S059]; written as a plain
// object so it needs no @opencode/plugin import (T80.2 shows whether it loads at all).
// Every hook payload is logged VERBATIM as one JSON line: the payload fields are in no source.
// Log path: env OPENCODE_MARKER_LOG, else marker-log.jsonl beside this file.
import { appendFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const REFUSE = "-REFUSE"
const logPath = process.env.OPENCODE_MARKER_LOG || fileURLToPath(new URL("./marker-log.jsonl", import.meta.url))

function safe(value) {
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

function log(kind, payload, extra) {
  const line = Object.assign({ t: Date.now(), kind: kind, payload: safe(payload) }, extra || {})
  try {
    appendFileSync(logPath, JSON.stringify(line) + "\n")
  } catch (e) {
    // a log that cannot be written must not break the run; T80.2 sees the missing file
  }
}

function holdsRefuse(event) {
  // the designated second call: its arguments hold the -REFUSE suffix; the subagent hand-off itself never does
  if (event && event.tool === "subagent") return false
  try {
    return JSON.stringify(event).indexOf(REFUSE) >= 0
  } catch (e) {
    return false
  }
}

export default {
  id: "marker-log",
  async setup(ctx) {
    // the runtime line: Bun or Node
    const runtime = typeof Bun !== "undefined" ? "Bun " + Bun.version : "Node " + process.versions.node
    log("runtime", { runtime: runtime })

    // try to start powershell.exe once; log started yes/no and the error
    try {
      const r = spawnSync("powershell.exe", ["-NoProfile", "-Command", "exit 0"], { timeout: 20000 })
      const started = !r.error
      log("powershell", { started: started ? "yes" : "no", status: r.status, error: r.error ? String(r.error) : null })
    } catch (e) {
      log("powershell", { started: "no", error: String(e) })
    }

    await ctx.tool.hook("execute.before", (event) => {
      const refuse = holdsRefuse(event)
      log("execute.before", event, refuse ? { refused_by: "execute.before-throw" } : {})
      if (refuse) throw new Error("marker-log: refused by execute.before (designated second call)")
    })

    await ctx.tool.hook("execute.after", (event) => {
      log("execute.after", event)
    })

    await ctx.permission.hook("evaluate", async (event) => {
      const refuse = holdsRefuse(event)
      log("evaluate", event, refuse ? { refused_by: "evaluate-deny" } : {})
      if (refuse) {
        event.effect = "deny"
        event.message = "marker-log: denied by evaluate (designated second call)"
      }
    })

    // every subscribed event, session.idle included [S056, S057]; observe-only
    const controller = new AbortController()
    void (async () => {
      try {
        for await (const event of ctx.event.subscribe({ signal: controller.signal })) {
          log("event", event, { type: event && event.type })
        }
      } catch (e) {
        log("event-stream-error", { error: String(e) })
      }
    })()
    return () => controller.abort()
  },
}
