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
function taskNotes(source) {
  var lines = source.split(/\r?\n/)
  var blocks = []
  for (var i = 0; i < lines.length; i++) {
    if (!/^\s*\/\/\s*TODO\b/.test(lines[i])) continue
    var block = []
    do {
      block.push(lines[i].replace(/^\s*\/\/ ?/, "").trimEnd())
      i++
    } while (i < lines.length && /^\s*\/\//.test(lines[i]))
    blocks.push(block.join("\n"))
    i--
  }
  return blocks.join("\n\n")
}
