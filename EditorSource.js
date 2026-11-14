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
