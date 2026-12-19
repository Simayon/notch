import assert from "node:assert/strict"
import fs from "node:fs"
import test from "node:test"
import vm from "node:vm"
import { load } from "./load.mjs"

const code = fs.readFileSync(new URL("../Service.qml", import.meta.url), "utf8")
const update = code.match(/^  function agentUpdate\(fields\) \{[\s\S]*?^  \}/m)[0]

test("an agent update that loses priority cannot replace the visible alert text", () => {
  const policy = load("CuePolicy.js")
  const host = {
    AgentModel: load("AgentModel.js"),
    cfg: {agents:true, agentPeek:true, agentPeekDuration:2000},
    agentSessions: [], agentStaleMs: 300_000, isOpen: false, peeking: false,
    Date: {now:()=>1000}, cues: policy.empty(), agentSchedule(){},
    peek(reason, duration, id, payload) {
      const offer = policy.offer(host.cues, {kind:policy.kindForReason(reason), reason, duration, id, payload, channel:"peek"}, 1000)
      host.cues = offer.state
      host.peeking = true
      host.peekReason = host.cues.active.reason
      return offer.result === "accepted"
    }
  }
  const ctx = vm.createContext(host)
  vm.runInContext(update+'\nagentUpdate({agent:"claude",id:"a",state:"waiting"}); agentUpdate({agent:"codex",id:"b",state:"done"});',ctx)
  assert.equal(host.cues.active.reason, "agentWaiting")
  assert.equal(host.cues.active.payload.arg, "Claude Code")
  assert.equal(host.cues.active.payload.state, "waiting")
  assert.equal(host.agentSessions.length, 2)
})
