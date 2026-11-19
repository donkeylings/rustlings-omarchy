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
