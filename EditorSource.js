.pragma library

// Earlier projects appended this generated test module to src/lib.rs. Keep it
// byte-for-byte when the learner edits the visible source.
var legacyMarker = "\n\n#[cfg(test)]\nmod tests {\n    use super::*;\n"

function split(text) {
  var index = text.lastIndexOf(legacyMarker)
  if (index < 0 || !text.endsWith("\n}\n"))
    return {source: text, hiddenTests: ""}
  return {source: text.slice(0, index), hiddenTests: text.slice(index)}
}

function join(source, hiddenTests) {
  return source + hiddenTests
}

// Rustlings keeps its checks inside a trailing cfg(test) module. Keep that
// module on disk for the official runner while presenting only the task code.
function splitRustlings(text, hasTests) {
  if (!hasTests) return {source: text, hiddenTests: ""}
  var marker = /\n#\[cfg\(test\)\]\s*\nmod tests?\s*\{/
  var found = marker.exec(text)
  if (!found) return {source: text, hiddenTests: ""}
  return {source: text.slice(0, found.index), hiddenTests: text.slice(found.index)}
}

// Collect task comments embedded in the editable code, including continuation
// lines, so long TODOs can wrap in the detached window.
function taskNotes(source, shown) {
  // Leave out notes the exercise instructions already show.
  var flat = function(text) { return String(text || "").replace(/\s+/g, " ").replace(/^ | $/g, "") }
  var already = flat(shown)
  var lines = source.split(/\r?\n/)
  var blocks = []
  for (var i = 0; i < lines.length; i++) {
    if (!/^\s*\/\/\s*TODO\b/.test(lines[i])) continue
    var block = []
    do {
      block.push(lines[i].replace(/^\s*\/\/ ?/, "").replace(/\s+$/, ""))
      i++
    } while (i < lines.length && /^\s*\/\//.test(lines[i]))
    var note = block.join("\n")
    if (already === "" || already.indexOf(flat(note)) < 0) blocks.push(note)
    i--
  }
  return blocks.join("\n\n")
}

// Editing helpers return one replacement: put `text` over [start, end), then
// select [selectionStart, selectionEnd].
function lineStart(source, position) {
  return position <= 0 ? 0 : source.lastIndexOf("\n", position - 1) + 1
}

function edit(start, end, text, selectionStart, selectionEnd) {
  return {start: start, end: end, text: text, selectionStart: selectionStart,
          selectionEnd: selectionEnd === undefined ? selectionStart : selectionEnd}
}

// Enter keeps the current indentation, adds a level after an opening bracket,
// and moves a matching closing bracket onto its own line.
function newline(source, selectionStart, selectionEnd) {
  var before = source.slice(lineStart(source, selectionStart), selectionStart)
  var indent = /^[ \t]*/.exec(before)[0]
  var code = before.replace(/"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])'/g, '""')
    .replace(/\/\/.*$/, "").replace(/\s+$/, "")
  var open = "{([".indexOf(code.slice(-1))
  var opens = code !== "" && open >= 0
  var text = "\n" + indent + (opens ? "    " : "")
  var cursor = selectionStart + text.length
  var end = selectionEnd
  if (opens) {
    var spaces = /^[ \t]*/.exec(source.slice(end))[0]
    if (source[end + spaces.length] === "})]"[open]) {
      text += "\n" + indent
      end += spaces.length
    }
  }
  return edit(selectionStart, end, text, cursor)
}

// A closing brace typed on a blank line drops back one level.
function closingBrace(source, position) {
  var start = lineStart(source, position)
  var before = source.slice(start, position)
  if (!/^ +$/.test(before)) return edit(position, position, "}", position + 1)
  var from = position - Math.min(4, before.length)
  return edit(from, position, "}", from + 1)
}

// Tab and Shift+Tab. A selection spanning lines moves every line it touches.
function indent(source, selectionStart, selectionEnd, dedent) {
  var multiline = source.slice(selectionStart, selectionEnd).indexOf("\n") >= 0
  if (!dedent && !multiline) return edit(selectionStart, selectionEnd, "    ", selectionStart + 4)
  var start = lineStart(source, selectionStart)
  // A selection ending at the start of a line does not include that line.
  var last = multiline && source[selectionEnd - 1] === "\n" ? selectionEnd - 1 : selectionEnd
  var end = source.indexOf("\n", last)
  if (end < 0) end = source.length
  var firstDelta = 0
  var lines = source.slice(start, end).split("\n").map(function(line, index) {
    var changed = dedent ? line.replace(/^ {1,4}/, "") : (line === "" ? line : "    " + line)
    if (index === 0) firstDelta = changed.length - line.length
    return changed
  })
  var text = lines.join("\n")
  var delta = text.length - (end - start)
  var from = selectionStart === start && multiline ? start : Math.max(start, selectionStart + firstDelta)
  var to = selectionStart === selectionEnd ? from
    : Math.max(from, Math.min(start + text.length + (selectionEnd > end ? 1 : 0), selectionEnd + delta))
  return edit(start, end, text, from, to)
}

// Pick out the compiler, Clippy, and panic locations that point at this
// exercise. Other output stays available in the full log.
function diagnostics(output, path) {
  var lines = output.split(/\r?\n/)
  var found = []
  var seen = {}
  var header = null
  function add(severity, message, match) {
    var item = {severity: severity, message: message, line: Number(match[1]), column: Number(match[2])}
    var key = item.line + ":" + item.column + ":" + message
    if (!seen[key]) { seen[key] = true; found.push(item) }
  }
  function location(text) {
    return text.indexOf(path + ":") === 0 ? /^:(\d+):(\d+):?$/.exec(text.slice(path.length)) : null
  }
  for (var i = 0; i < lines.length; i++) {
    var title = /^(error|warning)(?:\[\w+\])?: (.*)$/.exec(lines[i])
    if (title) { header = title; continue }
    var arrow = /^\s*--> (.*)$/.exec(lines[i])
    if (arrow) {
      var at = location(arrow[1])
      if (header && at) add(header[1], header[2], at)
      header = null
      continue
    }
    var panic = /^thread '.*' (?:\(\d+\) )?panicked at (.*)$/.exec(lines[i])
    var spot = panic && location(panic[1])
    if (spot) add("error", (lines[i + 1] || "").trim() || "panicked", spot)
  }
  return found
}

// Offset of a 1-based line and column, clamped to the text.
function offsetOf(source, line, column) {
  var start = 0
  for (var i = 1; i < line; i++) {
    var next = source.indexOf("\n", start)
    if (next < 0) return source.length
    start = next + 1
  }
  var end = source.indexOf("\n", start)
  return Math.min(end < 0 ? source.length : end, start + Math.max(0, column - 1))
}

function lineCount(source) {
  return source.split("\n").length
}
