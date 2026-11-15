"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const vm = require("node:vm");
const {spawnSync} = require("node:child_process");

const script = fs.readFileSync(path.join(__dirname, "..", "AdvancedLessons.js"), "utf8");
const context = vm.createContext({});
vm.runInContext(script.replace(/^\.pragma library\s*/m, ""), context);
const lessons = [...context.traits, ...context.concurrency];
const solutions = {
  "advanced-article-summary": "pub trait Summary { fn summary(&self) -> String; } pub struct Article { pub title: String, pub author: String } impl Summary for Article { fn summary(&self) -> String { format!(\"{} — {}\", self.title, self.author) } }",
  "pro-scoped-parallel-sum": "pub fn parallel_sum(values: &[i64]) -> i64 { let (first, second) = values.split_at(values.len() / 2); std::thread::scope(|scope| { let left = scope.spawn(|| first.iter().sum::<i64>()); let right = scope.spawn(|| second.iter().sum::<i64>()); left.join().unwrap() + right.join().unwrap() }) }",
};

assert.deepEqual(lessons.map(lesson => lesson.id), Object.keys(solutions));
for (const lesson of lessons) {
  for (const key of ["topic", "goal", "description", "example", "hint", "source", "tests"])
    assert.ok(typeof lesson[key] === "string" && lesson[key].trim(), `${lesson.id}.${key}`);
  assert.match(lesson.source, /todo!\(\)/);
  assert.match(lesson.tests, /#\[test\]/);
}

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "rustling-advanced-"));
try {
  for (const lesson of lessons) for (const variant of ["source", "solution"]) {
    const file = path.join(tmp, `${lesson.id}-${variant}.rs`);
    const binary = path.join(tmp, `${lesson.id}-${variant}`);
    fs.writeFileSync(file, `${variant === "source" ? lesson.source : solutions[lesson.id]}\n${lesson.tests}\n`);
    const built = spawnSync("rustc", ["--edition=2021", "--crate-name", "advanced_test", "--test", file, "-o", binary],
      {encoding:"utf8", timeout:30000});
    assert.ifError(built.error);
    assert.equal(built.status, 0, `${lesson.id} ${variant}: ${built.stderr}`);
    const ran = spawnSync(binary, ["--test-threads=1"], {encoding:"utf8", timeout:10000});
    assert.ifError(ran.error);
    assert.equal(ran.status, variant === "solution" ? 0 : 101,
      `${lesson.id} ${variant}: ${ran.stdout}${ran.stderr}`);
  }
} finally { fs.rmSync(tmp, {recursive:true, force:true}); }
console.log("Trait and concurrency lessons: starter failures and solutions verified.");
