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

test('collapsed download count includes only live reported progress', () => {
  const active = row(45, 'Downloading')
  const noProgress = row(undefined, 'Download complete')
  const install = row(35, 'Installing package', 'system update', 'Updater')
  const terminal = {...row(100, 'Download complete'), outcome: 'complete'}
  const closed = {...row(65, 'Downloading'), live: false}
  assert.equal(model.activeDownloadCount([active, noProgress, install, terminal, closed]), 1)
})

test('reported downloads drop from three to two to zero', () => {
  const rows = [12, 35, 72].map((value, key) => ({...row(value), key: String(key), live: true}))
  assert.equal(model.activeDownloadCount(rows), 3)
  rows[0].hasProgress = false
  assert.equal(model.activeDownloadCount(rows), 2)
  rows[1].hasProgress = rows[2].hasProgress = false
  assert.equal(model.activeDownloadCount(rows), 0)
})
