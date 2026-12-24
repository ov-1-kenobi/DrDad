// dad-gates.js - the DrDad gate adapter for OpenCode (S82 T82.5; contract C15 (d), (e), (f), (g), (k)).
// THIN ON PURPOSE (R68 (d)): this file holds NO gate rule. It hands what OpenCode gives it to the shim
// (dad-guard-opencode.ps1) and does what the shim answers; the shim calls the kit's guards unchanged.
// Shape as measured under OpenCode v2.6.7 (C15 (e)): an ES module whose default export is { id, setup(ctx) },
// powershell.exe started with spawnSync.
//
//  - Per tool call: ctx.tool.hook("execute.before"). The shim answers "block" -> this hook THROWS the reason.
//    A throw is the measured refusal (C15 (f)); a refusal by deny alone is unmeasured and not used.
//  - The working directory is in no hook payload (C15 (g)): the session (ctx.session.get) carries it as
//    location.directory, and ctx.location.directory is the fallback. Both go to the shim, which picks.
//  - End of a turn (C15 (k)): nothing refuses it. On session events the shim may answer "continue" with a text,
//    and this plugin prompts the session with it, so the session goes on.
//
// The path below is rewritten by install.ps1 to the real kit folder.
import { spawnSync } from "node:child_process"

const SHIM = "C:\\Projects\\Claude\\MCP\\DrDad\\dad-guard-opencode.ps1"
const WAIT_MS = 120000

// One question to the shim; the answer is its last stdout line as JSON, or null (no answer -> the call goes on).
function ask(request) {
  try {
    const text = JSON.stringify(request).replace(/[\u007f-\uffff]/g, (c) => "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"))
    const run = spawnSync("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", SHIM], {
      input: text, encoding: "utf8", timeout: WAIT_MS, windowsHide: true,
    })
    if (run.error || !run.stdout) return null
    const lines = run.stdout.split(/\r?\n/).filter((l) => l.trim())
    return JSON.parse(lines[lines.length - 1])
  } catch (e) {
    return null
  }
}

function within(promise, ms) {
  let timer
  const clock = new Promise((resolve, reject) => { timer = setTimeout(() => reject(new Error("timeout")), ms) })
  return Promise.race([Promise.resolve(promise), clock]).finally(() => clearTimeout(timer))
}

export default {
  id: "dad-gates",
  async setup(ctx) {
    const known = {}   // sessionID -> what ctx.session.get returned

    async function fetchSession(sessionID) {
      if (!sessionID || !ctx.session || typeof ctx.session.get !== "function") return null
      try {
        const got = await within(ctx.session.get({ sessionID }), 5000)
        if (got) known[sessionID] = got
        return got || null
      } catch (e) {
        return null
      }
    }

    function where() {
      try { return (ctx.location && ctx.location.directory) || "" } catch (e) { return "" }
    }

    await ctx.tool.hook("execute.before", (event) => {
      const sessionID = event && event.sessionID
      void fetchSession(sessionID)
      const answer = ask({
        op: "tool",
        payload: { tool: event && event.tool, sessionID, input: event && event.input },
        session: known[sessionID] || null,
        ctxDirectory: where(),
      })
      if (answer && answer.decision === "block") throw new Error(answer.reason || "blocked by the DrDad gate")
    })

    const controller = new AbortController()
    void (async () => {
      try {
        for await (const event of ctx.event.subscribe({ signal: controller.signal })) {
          try {
            const type = event && event.type
            if (typeof type !== "string") continue
            if (type !== "session.created" && type.indexOf("session.execution.") !== 0) continue
            const data = event.data || {}
            const session = type === "session.execution.succeeded" ? await fetchSession(data.sessionID) : null
            const answer = ask({
              op: "event",
              event: { type, data: { sessionID: data.sessionID, parentID: data.parentID } },
              session,
              ctxDirectory: where(),
            })
            if (answer && answer.decision === "continue" && answer.text) {
              void (async () => {
                try { await ctx.session.prompt({ sessionID: data.sessionID, text: answer.text }) } catch (e) { /* the session simply ends */ }
              })()
            }
          } catch (e) {
            // an event that cannot be handled is skipped; the gate fails open
          }
        }
      } catch (e) {
        // the event stream ended
      }
    })()
    return () => controller.abort()
  },
}
