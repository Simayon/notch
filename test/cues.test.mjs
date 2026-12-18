import test from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "./load.mjs"

const policy = load("CuePolicy.js")

function offer(state, kind, id, duration = 1000, now = 0) {
  return plain(policy.offer(state, { kind, id, duration }, now))
}

test("cue priority keeps one active cue and consumes suppressed arrivals", () => {
  let state = plain(policy.empty())
  let result = offer(state, "downloadComplete", "download:42")
  assert.equal(result.result, "accepted")
  state = result.state

  result = offer(state, "agentWaiting", "agent:claude:1")
  assert.equal(result.result, "accepted")
  state = result.state

  result = offer(state, "downloadComplete", "download:43")
  assert.equal(result.result, "suppressed")
  assert.equal(result.state.active.kind, "agentWaiting")
  assert.deepEqual(result.state.seen, ["download:42", "agent:claude:1", "download:43"])
})

test("critical battery preempts, while equal and lower cues do not replay", () => {
  let state = offer(plain(policy.empty()), "agentWaiting", "agent:codex:7").state
  let result = offer(state, "batteryCritical", "battery:cycle-2")
  assert.equal(result.result, "accepted")
  state = result.state

  result = offer(state, "agentWaiting", "agent:codex:8")
  assert.equal(result.result, "suppressed")
  state = result.state
  result = offer(state, "batteryCritical", "battery:cycle-2")
  assert.equal(result.result, "duplicate")
  assert.equal(result.state.active.kind, "batteryCritical")
})

test("focus completion ranks below downloads, agents and critical battery", () => {
  let state = offer(plain(policy.empty()), "focusComplete", "focus:4", 1700).state
  let result = offer(state, "downloadComplete", "download:final")
  assert.equal(result.result, "accepted")
  state = result.state
  result = offer(state, "agentWaiting", "agent:codex:wait")
  assert.equal(result.result, "accepted")
  state = result.state
  result = offer(state, "batteryCritical", "battery:cycle")
  assert.equal(result.result, "accepted")
  assert.equal(result.state.active.kind, "batteryCritical")
})

test("routine cues are replaced only after expiry and same-kind updates refresh", () => {
  let state = offer(plain(policy.empty()), "routine", "", 500, 0).state
  let result = offer(state, "routine", "", 700, 100)
  assert.equal(result.result, "refreshed")
  assert.equal(result.state.active.until, 800)
  result = offer(result.state, "downloadComplete", "download:99", 500, 801)
  assert.equal(result.result, "accepted")
  assert.equal(policy.current(result.state, 1301), null)
})

test("clear can be scoped to the cue that ended", () => {
  const state = offer(plain(policy.empty()), "agentWaiting", "agent:gemini:3").state
  assert.equal(policy.clear(state, "wrong-id").active.kind, "agentWaiting")
  assert.equal(policy.clear(state, "agent:gemini:3").active, null)
})

test("quiet mode consumes routine cues and permits only critical battery", () => {
  const blocked = plain(policy.offer(plain(policy.empty()), {
    kind: "agentWaiting", id: "agent:claude:quiet", duration: 1000, quiet: true
  }, 0))
  assert.equal(blocked.result, "quiet")
  assert.equal(blocked.state.active, null)

  const critical = plain(policy.offer(blocked.state, {
    kind: "batteryCritical", id: "battery:quiet", duration: 1000, quiet: true
  }, 1))
  assert.equal(critical.result, "accepted")
  assert.equal(critical.state.active.kind, "batteryCritical")

  const repeat = plain(policy.offer(critical.state, {
    kind: "agentWaiting", id: "agent:claude:quiet", duration: 1000, quiet: false
  }, 2))
  assert.equal(repeat.result, "duplicate")
})

test("a waiting badge survives until the last session clears", () => {
  const agents = load("AgentModel.js")
  let sessions = []
  for (const [id, state, waiting] of [
    ["one", "waiting", 1], ["two", "waiting", 2],
    ["one", "done", 1], ["two", "done", 0]
  ]) {
    sessions = agents.update(sessions, {agent: "codex", id, state}, Date.now()).list
    assert.equal(agents.summary(sessions).waiting, waiting)
  }
})
