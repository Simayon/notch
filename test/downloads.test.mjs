import { test } from 'node:test'
import assert from 'node:assert/strict'
import { load } from './load.mjs'
const model = load('NotificationModel.js')
function row(value, summary = 'Downloading', body = 'archive.zip', appName = 'Browser') {
  return model.snapshot({appName, summary, body, hints: {value}}, 'a', 100)
}

test('download completion requires a terminal value or explicit status', () => {
  for (const v of [0, 1, 99, 101, -1, null, undefined]) assert.equal(model.downloadResult(row(v)), '')
  assert.equal(model.downloadResult(row(100)), 'complete')
  assert.equal(model.downloadResult(row(100, 'Installing')), '')
  assert.equal(model.downloadResult(row(undefined, 'Download complete')), 'complete')
  assert.equal(model.downloadResult(row(undefined, 'Done'), row(54)), 'complete')
})

test('cancellation takes precedence over stale progress and filenames are not statuses', () => {
  for (const summary of ['Download cancelled', 'Download canceled', 'Aborted'])
    assert.equal(model.downloadResult(row(100, summary), row(45)), 'cancelled')
  assert.equal(model.downloadResult(row(100, 'Download failed')), 'stopped')
  assert.equal(model.downloadResult(row(45, 'Downloading', 'cancelled.zip')), '')
  assert.equal(model.downloadResult(row(100, 'Meeting cancelled')), '')
  assert.equal(model.downloadResult(row(undefined, 'Meeting cancelled', 'Notice', 'Downloads')), '')
  assert.equal(model.downloadResult(row(undefined, 'Download', 'Completed'), row(99)), 'complete')
})

test('a distinct result ID only matches one sender and filename', () => {
  const result = {...row(undefined, 'Download complete'), key: 'b'}
  assert.equal(model.matchingDownload([row(25)], result), 'a')
  assert.equal(model.matchingDownload([row(25), {...row(45),key:'c'}], result), '')
  assert.equal(model.matchingDownload([row(25)], {...result, app:'Other'}), '')
  assert.equal(model.matchingDownload([row(25)], {...result, body:'other.zip'}), '')
  assert.equal(model.matchingDownload([row(25)], {...result, body:''}), '')
})

test('an ambiguous completion stops looking once a second match exists', () => {
  const result = {...row(undefined, 'Download complete'), key: 'b'}
  const seen = []
  const candidate = key => ({...row(25), key, get body() { seen.push(key); return 'archive.zip' }})
  assert.equal(model.matchingDownload([candidate('a'), candidate('c'), candidate('d')], result), '')
  assert.deepEqual(seen, ['a', 'c'])
})

test('closing during the final meter hold retains a verified completion', () => {
  const final = row(100)
  const fromHold = model.closingDownload(final, final, null)
  assert.equal(fromHold.outcome, 'complete')
  assert.equal(fromHold.row.progress, 100)
  assert.equal(model.closedFields(final).live, false)
  assert.equal(model.closedFields(final).actions.length, 0)
  assert.equal(model.closingDownload(row(55), null, final).outcome, 'complete')
})

test('a newer cancellation beats a pending completion; a plain close is not completion', () => {
  assert.equal(model.closingDownload(row(60), row(100), row(100, 'Download cancelled')).outcome, 'cancelled')
  assert.equal(model.closingDownload(row(60), null, null).outcome, '')
  assert.equal(model.closingDownload({...row(100), outcome: 'complete'}, null, null).outcome, '')
})
