.pragma library

// Editor drafts keep the cursor position for each puzzle project and, after a
// failed save, the unsaved visible source together with the file contents it
// was based on. The puzzle file on disk stays authoritative: a draft is only
// restored automatically when the file still matches the draft's base.

var maxEntries = 100
var maxTextLength = 200000
var projectKeyPattern = /^(\d{4}-\d{2}-\d{2}-(foundations|beginner|intermediate|advanced|pro)|puzzles\/[a-z0-9][a-z0-9-]{0,79})$/

function empty() { return {version: 1, drafts: {}} }

function validKey(key) { return typeof key === "string" && projectKeyPattern.test(key) }

// Returns {ok, data}. Malformed content is reported rather than replaced so
// the caller can refuse to overwrite it.
function parse(text) {
  if (text === "") return {ok: true, data: empty()}
  var value
  try { value = JSON.parse(text) } catch (e) { return {ok: false, data: null} }
  if (!value || typeof value !== "object" || Array.isArray(value) || value.version !== 1
      || !value.drafts || typeof value.drafts !== "object" || Array.isArray(value.drafts))
    return {ok: false, data: null}
  return {ok: true, data: value}
}

function entry(data, key) {
  if (!data || !validKey(key) || !Object.prototype.hasOwnProperty.call(data.drafts, key)) return null
  var value = data.drafts[key]
  if (!value || typeof value !== "object" || !Number.isInteger(value.cursor) || value.cursor < 0) return null
  var result = {cursor: value.cursor, at: typeof value.at === "string" ? value.at : ""}
  if (typeof value.text === "string" && typeof value.base === "string"
      && value.text.length <= maxTextLength && value.base.length <= maxTextLength) {
    result.text = value.text
    result.base = value.base
  }
  return result
}

// Returns {data, changed}; data is a copy and is null when the entry cannot be
// stored. Pass text === null to record only the cursor and drop unsaved text.
function remember(data, key, cursor, text, base, now) {
  if (!data || !validKey(key) || !Number.isInteger(cursor) || cursor < 0) return {data: null, changed: false}
  var next = {cursor: cursor, at: now}
  if (text !== null) {
    if (typeof text !== "string" || typeof base !== "string"
        || text.length > maxTextLength || base.length > maxTextLength) return {data: null, changed: false}
    next.text = text
    next.base = base
  }
  var current = entry(data, key)
  if (current && current.cursor === next.cursor && current.text === next.text && current.base === next.base)
    return {data: data, changed: false}
  var drafts = {}
  for (var k in data.drafts) if (Object.prototype.hasOwnProperty.call(data.drafts, k)) drafts[k] = data.drafts[k]
  drafts[key] = next
  return {data: {version: 1, drafts: prune(drafts, key)}, changed: true}
}

// Drop the oldest cursor-only entries beyond maxEntries. Unsaved text is never
// discarded here.
function prune(drafts, keepKey) {
  var keys = Object.keys(drafts)
  if (keys.length <= maxEntries) return drafts
  var removable = keys.filter(function(k) {
    var value = drafts[k]
    return k !== keepKey && !(value && typeof value === "object" && typeof value.text === "string")
  }).sort(function(a, b) {
    var x = String(drafts[a] && drafts[a].at || ""), y = String(drafts[b] && drafts[b].at || "")
    return x < y ? -1 : x > y ? 1 : 0
  })
  for (var i = 0; i < removable.length && keys.length - i > maxEntries; i++) delete drafts[removable[i]]
  return drafts
}

function clampCursor(cursor, text) { return Math.max(0, Math.min(cursor, text.length)) }

// Decide what the editor shows for a project whose visible source on disk is
// `disk`. `conflict` holds unsaved text that no longer matches the file.
function restore(value, disk) {
  if (!value) return {text: disk, cursor: 0, restored: false, conflict: null}
  if (typeof value.text === "string" && value.text !== disk) {
    if (value.base === disk)
      return {text: value.text, cursor: clampCursor(value.cursor, value.text), restored: true, conflict: null}
    return {text: disk, cursor: clampCursor(value.cursor, disk), restored: false, conflict: value.text}
  }
  return {text: disk, cursor: clampCursor(value.cursor, disk), restored: false, conflict: null}
}
