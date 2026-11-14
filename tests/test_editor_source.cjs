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
