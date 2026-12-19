import assert from "node:assert/strict"
import fs from "node:fs"
import test from "node:test"
import vm from "node:vm"
import { load } from "./load.mjs"

const code = fs.readFileSync(new URL("../Service.qml", import.meta.url), "utf8")
const update = ["agentUpdate", "offerAgentPeek", "setCodexWindowWait"].map(name =>
  code.match(new RegExp("^  function " + name + "[^\\n]* [\\s\\S]*?^  \\}", "m"))[0]).join("\n")

test("an agent update that loses priority cannot replace the visible alert text", () => {
  const policy = load("CuePolicy.js")
  const host = {
    AgentModel: load("AgentModel.js"),
    cfg: {agents:true, agentPeek:true, agentPeekDuration:2000},
    agentHookSessions: [], codexWindowWaits: [], agentStaleMs: 300_000, isOpen: false, peeking: false,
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
  assert.equal(host.agentHookSessions.length, 2)
})

test("native Codex wait is detected from a recognized terminal and clears with its window", () => {
  const AgentModel = load("AgentModel.js")
  const title = "[ . ] Action Required | private thread contents | private-work"
  assert.equal(AgentModel.codexWaitAddress("org.omarchy.codex", title, "ab01"), "0xab01")
  assert.equal(AgentModel.codexWaitAddress("org.other.app", title, "ab01"), "")
  assert.equal(AgentModel.codexWaitAddress("org.omarchy.codex", "Action Required in a document", "ab01"), "")
  assert.equal(AgentModel.codexWaitAddress("org.omarchy.codex", title, "ab01;command"), "")
  const host = {
    AgentModel, cfg: {agents:true, agentPeek:true, agentPeekDuration:2000},
    Date: {now:()=>1000}, agentHookSessions: [], codexWindowWaits: [], count: 0, isOpen: false, peeking: false,
    peek(reason, duration, eventId, payload) { host.count++; host.activeCue = {reason, id: eventId, payload} },
    dismissPeek() { host.activeCue = null }
  }
  const ctx = vm.createContext(host)
  vm.runInContext(update+'\nsetCodexWindowWait("0xab01",true); setCodexWindowWait("0xab01",true);',ctx)
  assert.equal(host.count, 1)
  assert.equal(AgentModel.summary(host.codexWindowWaits).waiting, 1)
  assert.equal(host.codexWindowWaits[0].message, "")
  assert.equal(host.activeCue.payload.arg, "Codex")
  const hooked = AgentModel.update([], {agent:"codex",state:"waiting",address:"0xab01"}, 1000).list
  assert.equal(AgentModel.summary(AgentModel.withCodexWaits(hooked, host.codexWindowWaits)).waiting, 1)
  vm.runInContext('setCodexWindowWait("0xab01",false)',ctx)
  assert.equal(AgentModel.summary(host.codexWindowWaits).waiting, 0)
  assert.equal(host.activeCue, null)
})
