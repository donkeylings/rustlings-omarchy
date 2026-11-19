.pragma library

var keywords = new Set([
  "as", "async", "await", "break", "const", "continue", "crate", "dyn", "else",
  "enum", "extern", "false", "fn", "for", "if", "impl", "in", "let", "loop",
  "match", "mod", "move", "mut", "pub", "ref", "return", "self", "Self",
  "static", "struct", "super", "trait", "true", "type", "unsafe", "use",
  "where", "while",
])
var types = new Set([
  "bool", "char", "f32", "f64", "i8", "i16", "i32", "i64", "i128", "isize",
  "str", "u8", "u16", "u32", "u64", "u128", "usize", "String", "Vec",
  "Option", "Result", "Some", "None", "Ok", "Err",
])

function escapeHtml(value, prose) {
  return value.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;").replace(/'/g, "&#39;")
    .replace(/ /g, prose ? " " : "&nbsp;").replace(/\t/g, prose ? "    " : "&nbsp;&nbsp;&nbsp;&nbsp;")
    .replace(/\n/g, "<br/>")
}

function paint(value, kind, colors, prose) {
  var escaped = escapeHtml(value, prose)
  return kind ? '<span style="color:' + colors[kind] + '">' + escaped + '</span>' : escaped
}

function isWord(ch) { return /[A-Za-z0-9_]/.test(ch || "") }

function toHtml(source, colors, prose) {
  // Large files remain editable in plain text without building a huge HTML tree.
  if (source.length > 40000) return ""
  var output = []
  var i = 0
  while (i < source.length) {
    var start = i
    var ch = source[i]
    var kind = ""
    if (ch === "/" && source[i + 1] === "/") {
      kind = "comment"
      i += 2
      while (i < source.length && source[i] !== "\n") i++
    } else if (ch === "/" && source[i + 1] === "*") {
      kind = "comment"
      var depth = 1
      i += 2
      while (i < source.length && depth > 0) {
        if (source[i] === "/" && source[i + 1] === "*") { depth++; i += 2 }
        else if (source[i] === "*" && source[i + 1] === "/") { depth--; i += 2 }
        else i++
      }
    } else if (ch === '"') {
      kind = "string"
      i++
      while (i < source.length) {
        if (source[i] === "\\") i += Math.min(2, source.length - i)
        else if (source[i++] === '"') break
      }
    } else if (ch === "'" && /^'(?:\\.|[^'\\\n])'/.test(source.slice(i, i + 5))) {
      kind = "string"
      i += source[i + 1] === "\\" ? 4 : 3
    } else if (/[0-9]/.test(ch)) {
      kind = "number"
      i++
      while (i < source.length && /[A-Za-z0-9_.]/.test(source[i])) i++
    } else if (/[A-Za-z_]/.test(ch)) {
      i++
      while (i < source.length && isWord(source[i])) i++
      var word = source.slice(start, i)
      if (keywords.has(word)) kind = "keyword"
      else if (types.has(word)) kind = "type"
      else if (source[i] === "!") { kind = "macro"; i++ }
    } else i++
    output.push(paint(source.slice(start, i), kind, colors, prose))
  }
  return output.join("")
}

// Rich text in explanatory paragraphs must keep ordinary spaces so it wraps.
function toProseHtml(source, colors) {
  if (source.length > 40000) return ""
  var urls = /\bhttps?:\/\/[^\s<>"'`]+/g
  var output = []
  var end = 0
  var match
  while ((match = urls.exec(source)) !== null) {
    var url = match[0].replace(/[.,;:!?]+$/, "")
    // Keep balanced URL parentheses, but leave prose punctuation outside links.
    while (url.endsWith(")") && url.split(")").length > url.split("(").length)
      url = url.slice(0, -1)
    output.push(toHtml(source.slice(end, match.index), colors, true))
    var escaped = escapeHtml(url, true)
    output.push('<a href="' + escaped + '">' + escaped + '</a>')
    end = match.index + url.length
  }
  output.push(toHtml(source.slice(end), colors, true))
  return output.join("")
}

function lineNumbers(source) {
  if (source.length > 40000) return ""
  var count = 1
  for (var i = 0; i < source.length; i++) if (source[i] === "\n") count++
  var lines = []
  for (var line = 1; line <= count; line++) lines.push(String(line))
  return lines.join("\n")
}
