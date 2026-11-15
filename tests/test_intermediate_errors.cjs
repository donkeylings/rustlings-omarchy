"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const vm = require("node:vm");
const {spawnSync} = require("node:child_process");

const script = fs.readFileSync(path.join(__dirname, "..", "IntermediateErrors.js"), "utf8");
const context = vm.createContext({});
vm.runInContext(script.replace(/^\.pragma library\s*/m, ""), context);
const lessons = context.lessons;
const solutions = {
  "intermediate-parse-age": "pub fn parse_age(text: &str) -> Result<u8, String> { text.trim().parse::<u8>().map_err(|_| String::from(\"invalid age\")) }",
  "intermediate-checked-sum": "pub fn checked_sum(values: &[i32]) -> Option<i32> { let mut total: i32 = 0; for &value in values { total = total.checked_add(value)?; } Some(total) }",
};

assert.equal(lessons.length, 2);
assert.deepEqual(Array.from(lessons, lesson => lesson.id), Object.keys(solutions));
for (const lesson of lessons) {
  for (const key of ["topic", "goal", "description", "example", "hint", "source", "tests"])
    assert.ok(typeof lesson[key] === "string" && lesson[key].trim(), `${lesson.id}.${key}`);
  assert.match(lesson.source, /todo!\(\)/);
  assert.match(lesson.tests, /#\[test\]/);
}

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "rustling-errors-"));
try {
  for (const lesson of lessons) for (const variant of ["source", "solution"]) {
    const file = path.join(tmp, `${lesson.id}-${variant}.rs`);
    const binary = path.join(tmp, `${lesson.id}-${variant}`);
    fs.writeFileSync(file, `${variant === "source" ? lesson.source : solutions[lesson.id]}\n${lesson.tests}\n`);
    const built = spawnSync("rustc", ["--edition=2021", "--crate-name", "error_test", "--test", file, "-o", binary],
      {encoding:"utf8", timeout:30000});
    assert.ifError(built.error);
    assert.equal(built.status, 0, `${lesson.id} ${variant}: ${built.stderr}`);
    const ran = spawnSync(binary, ["--test-threads=1"], {encoding:"utf8", timeout:10000});
    assert.ifError(ran.error);
    assert.equal(ran.status, variant === "solution" ? 0 : 101,
      `${lesson.id} ${variant}: ${ran.stdout}${ran.stderr}`);
  }
} finally { fs.rmSync(tmp, {recursive:true, force:true}); }
console.log("Error-handling lessons: starter failures and solutions verified for both puzzles.");
