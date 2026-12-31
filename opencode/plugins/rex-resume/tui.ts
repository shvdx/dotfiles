import { Plugin } from "@opencode/plugin/tui"
import { createHash } from "node:crypto"
import { execFileSync } from "node:child_process"
import { writeSync } from "node:fs"

// rex program resume (OSC 7577): report `opencode --session <id>`
// rex trusts it with the built-in opencode rule => no rex/resume.lua change

const SIGNALS = ["SIGHUP", "SIGTERM", "SIGINT"] as const

export default Plugin.define({
  id: "rex-resume",
  setup(context) {
    const token = initialToken()
    if (token.length < 22 || token.length > 64) return

    const renderer = context.renderer as any
    if (typeof renderer.setProgramResume !== "function") return

    renderer.setProgramResumeToken(token)

    // terminal loss/signal => keep record for rex restore
    let interrupted = false
    const onSignal = () => {
      interrupted = true
    }
    for (const signal of SIGNALS) process.on(signal, onSignal)

    let reported: string | undefined
    const sync = () => {
      const route = context.ui.router.current()
      const sessionID = route.type === "session" ? route.sessionID : undefined
      if (sessionID === reported) return

      if (sessionID) {
        const ok = renderer.setProgramResume({
          argv: ["opencode", "--session", sessionID],
          cwd: process.cwd(),
        })
        if (ok !== true) return
      } else {
        renderer.clearProgramResume()
      }

      reported = sessionID
    }

    sync()
    const timer = setInterval(sync, 100)

    return () => {
      clearInterval(timer)
      for (const signal of SIGNALS) process.off(signal, onSignal)

      if (!interrupted) clear(token)
    }
  },
})

// opencode unsets OSC7577_TOKEN before plugins load => read original exec env
function initialToken() {
  const token = process.env.OSC7577_TOKEN
  if (token) {
    delete process.env.OSC7577_TOKEN
    return token
  }

  try {
    const out = execFileSync("ps", ["eww", "-p", String(process.pid)], { encoding: "utf8" })
    return out.match(/(?:^|\s)OSC7577_TOKEN=([^\s]+)/)?.[1] ?? ""
  } catch {
    return ""
  }
}

// renderer is destroyed before plugin cleanup => send clear ourselves
function clear(token: string) {
  const body = `pid=${process.pid}:time=${Math.floor(Date.now() / 1000)}:clear=1`
  const mac = createHash("sha256").update(`${body}:${token}`).digest("hex")

  try {
    writeSync(2, `\x1b]7577;${body}:mac=${mac}\x1b\\`)
  } catch {}
}
