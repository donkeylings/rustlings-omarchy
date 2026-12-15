"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const script = fs.readFileSync(path.join(__dirname, "..", "EditorSource.js"), "utf8");
const source = vm.createContext({});
vm.runInContext(script.replace(/^\.pragma library\s*/m, ""), source);

const visible = "pub fn answer() -> i32 { 42 }\n";
const legacyTests = "\n\n#[cfg(test)]\nmod tests {\n    use super::*;\n#[test]\nfn old_test() { assert_eq!(answer(), 42); }\n}\n";
const oldProject = source.split(visible + legacyTests);
assert.equal(oldProject.source, visible);
assert.equal(oldProject.hiddenTests, legacyTests);
assert.equal(source.join("pub fn answer() -> i32 { 43 }\n", oldProject.hiddenTests),
  "pub fn answer() -> i32 { 43 }\n" + legacyTests);

const newProject = source.split(visible);
assert.equal(newProject.source, visible);
assert.equal(newProject.hiddenTests, "");
assert.equal(source.join(newProject.source, newProject.hiddenTests), visible);

const customTest = visible + "\n#[cfg(test)]\nmod my_tests { /* learner code */ }\n";
assert.equal(source.split(customTest).source, customTest);
console.log("Editor source splitting: 3 checks passed.");

const upstream = path.join(__dirname, "..", "upstream", "exercises");
let checked = 0;
for (const folder of fs.readdirSync(upstream)) {
  const dir = path.join(upstream, folder);
  if (!fs.statSync(dir).isDirectory()) continue;
  for (const file of fs.readdirSync(dir)) {
    if (!file.endsWith(".rs")) continue;
    const original = fs.readFileSync(path.join(dir, file), "utf8");
    if (!original.includes("#[cfg(test)]")) continue;
    const parts = source.splitRustlings(original, true);
    assert.ok(parts.hiddenTests.includes("#[cfg(test)]"), file);
    assert.ok(!parts.source.includes("#[cfg(test)]"), file);
    assert.equal(source.join(parts.source, parts.hiddenTests), original, file);
    checked++;
  }
}
assert.equal(checked, 52);
console.log("Rustlings private tests: 52 exercises checked.");

const primitiveTypes = fs.readFileSync(path.join(upstream, "04_primitive_types", "primitive_types1.rs"), "utf8");
const taskNotes = source.taskNotes(primitiveTypes);
assert.match(taskNotes, /Define a boolean variable with the name `is_evening`/);
assert.match(taskNotes, /negation \(opposite\) of `is_morning`/);
assert.equal(source.taskNotes("// No task here\nfn main() {}\n"), "");
const strings2 = "// TODO: Fix the compiler error in the `main` function without changing this\n// function.\nfn f() {}\n// TODO: Another note\nfn main() {}\n";
assert.equal(source.taskNotes(strings2, "TODO: Fix the compiler error in the `main` function without changing this function."), "TODO: Another note");
assert.equal(source.taskNotes(strings2, "").split("\n\n").length, 2);

// "|" marks the cursor; two of them mark a selection.
function marked(value) {
  const first = value.indexOf("|");
  const second = value.indexOf("|", first + 1);
  return [value.replace(/\|/g, ""), first, second < 0 ? first : second - 1];
}
function apply(text, change) {
  let result = text.slice(0, change.start) + change.text + text.slice(change.end);
  const { selectionStart: a, selectionEnd: b } = change;
  if (b > a) result = result.slice(0, b) + "|" + result.slice(b);
  return result.slice(0, a) + "|" + result.slice(a);
}
const enter = value => { const [t, a, b] = marked(value); return apply(t, source.newline(t, a, b)); };
const tab = (value, dedent) => { const [t, a, b] = marked(value); return apply(t, source.indent(t, a, b, dedent)); };
const brace = value => { const [t, a] = marked(value); return apply(t, source.closingBrace(t, a)); };

assert.equal(enter("    let x = 1;|"), "    let x = 1;\n    |");
assert.equal(enter("fn main() {|"), "fn main() {\n    |");
assert.equal(enter("fn main() {|}"), "fn main() {\n    |\n}");
assert.equal(enter("    foo(| )"), "    foo(\n        |\n    )");
assert.equal(enter("if a { // note|"), "if a { // note\n    |");
assert.equal(enter('let s = "{";|'), 'let s = "{";\n|');
assert.equal(enter("// see {|"), "// see {\n|");
assert.equal(enter("|\nx"), "\n|\nx");
assert.equal(enter("    a|bc|"), "    a\n    |");

assert.equal(tab("ab|", false), "ab    |");
assert.equal(tab("|a\nb|\nc", false), "|    a\n    b|\nc");
assert.equal(tab("|a\n\nb\n|c", false), "|    a\n\n    b\n|c");
assert.equal(tab("    |a\n    b|", true), "|a\nb|");
assert.equal(tab("x\n    foo|", true), "x\nfoo|");
assert.equal(tab("  |  a", true), "|a");

assert.equal(brace("{\n        |"), "{\n    }|");
assert.equal(brace("let a = A { b |"), "let a = A { b }|");
assert.equal(brace("|"), "}|");
console.log("Editor indentation: 18 checks passed.");

const file = "exercises/01_variables/variables1.rs";
const log = [
  "warning: unused variable: `y`",
  " --> " + file + ":2:9",
  "error[E0425]: cannot find value `x` in this scope",
  "  --> " + file + ":3:5",
  "error[E0425]: cannot find value `x` in this scope",
  "  --> " + file + ":3:5",
  "error: elsewhere",
  " --> exercises/other.rs:1:1",
  "error: could not compile `exercises`",
  "thread 'tests::t' (8220) panicked at " + file + ":7:9:",
  "assertion `left == right` failed",
].join("\n");
assert.deepEqual(JSON.parse(JSON.stringify(source.diagnostics(log, file))), [
  { severity: "warning", message: "unused variable: `y`", line: 2, column: 9 },
  { severity: "error", message: "cannot find value `x` in this scope", line: 3, column: 5 },
  { severity: "error", message: "assertion `left == right` failed", line: 7, column: 9 },
]);
assert.equal(source.offsetOf("ab\ncd\n", 2, 2), 4);
assert.equal(source.offsetOf("ab\ncd", 1, 99), 2);
console.log("Compiler diagnostics: parsed and located.");
