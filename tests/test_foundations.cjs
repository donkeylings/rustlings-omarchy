"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const vm = require("node:vm");
const { spawnSync } = require("node:child_process");
const root = path.join(__dirname, "..");
function load(filename, globals = {}) {
  const source = fs.readFileSync(path.join(root, filename), "utf8");
  assert.match(source, /^\.pragma library\r?\n/);
  const context = vm.createContext(globals);
  vm.runInContext(source.replace(/^\.(pragma|import).*$/gm, ""), context, {filename});
  return context;
}
const foundations = load("Foundations.js");
const daily = load("Puzzles.js", {Foundations: foundations});
const lessons = foundations.lessons;
let checks = 0;
function check(name, test) { test(); checks++; console.log(`PASS ${name}`); }
check("ten complete zero-level daily puzzles", () => {
  assert.equal(lessons.length, 10);
  assert.equal(new Set(lessons.map(p => p.id)).size, 10);
  for (const p of lessons) {
    for (const key of ["id", "title", "description", "theory", "example", "hint", "source", "tests", "solution"])
      assert.ok(typeof p[key] === "string" && p[key].trim(), `${p.id}.${key}`);
    assert.match(p.source, /TODO:/);
    assert.doesNotMatch(p.source, /\b(?:todo|unimplemented|panic)!/);
    assert.notEqual(p.source, p.solution);
    assert.match(p.tests, /#\[test\]/);
  }
});
check("Foundations is a level in the existing daily catalog", () => {
  assert.deepEqual(Array.from(daily.levels), ["foundations", "beginner", "intermediate", "advanced", "pro"]);
  assert.equal(daily.puzzles.foundations, lessons);
  for (const level of ["beginner", "intermediate", "advanced", "pro"]) assert.equal(daily.puzzles[level].length, 3);
});
check("stable within local day; ten-day rotation covers every Foundations puzzle", () => {
  const chosen = new Set();
  for (let i = 0; i < 10; i++) {
    const early = new Date(2026, 10, 12 + i, 0, 1);
    const late = new Date(2026, 10, 12 + i, 23, 59);
    assert.equal(daily.puzzleFor(early, "foundations"), daily.puzzleFor(late, "foundations"));
    assert.equal(daily.puzzleFor(early, "foundations"), daily.puzzleFor(new Date(2026, 10, 22 + i), "foundations"));
    chosen.add(daily.puzzleFor(early, "foundations").id);
  }
  assert.equal(chosen.size, 10);
  assert.equal(daily.puzzleFor(new Date(2026, 10, 12), "unknown"), daily.puzzleFor(new Date(2026, 10, 12), "beginner"));
  assert.ok(daily.puzzleFor(new Date(1960, 0, 1), "foundations"));
});
const compiler = spawnSync("rustc", ["--version"], {encoding:"utf8", timeout:10000});
if (compiler.error && compiler.error.code === "ENOENT") {
  console.log("SKIP Rust compilation/execution: rustc is not installed.");
} else {
  assert.ifError(compiler.error);
  assert.equal(compiler.status, 0, compiler.stderr);
  console.log(compiler.stdout.trim());
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "rustling-foundations-"));
  try {
    for (const lesson of lessons) for (const variant of ["source", "solution"]) {
      check(`${lesson.id}: ${variant} compiles and ${variant === "source" ? "fails assertions" : "passes tests"}`, () => {
        const source = path.join(tmp, `${lesson.id}-${variant}.rs`);
        const binary = path.join(tmp, `${lesson.id}-${variant}`);
        fs.writeFileSync(source, `${lesson[variant]}\n${lesson.tests}\n`);
        const built = spawnSync("rustc", ["--edition=2021", "--crate-name", "foundation_test", "--test", source, "-o", binary], {encoding:"utf8", timeout:30000});
        assert.ifError(built.error);
        assert.equal(built.status, 0, built.stderr);
        const ran = spawnSync(binary, ["--test-threads=1"], {encoding:"utf8", timeout:10000});
        assert.ifError(ran.error);
        const output = ran.stdout + ran.stderr;
        assert.equal(ran.status, variant === "solution" ? 0 : 101, output);
        assert.match(output, variant === "solution" ? /test result: ok\./ : /assertion .*failed/);
      });
    }
  } finally { fs.rmSync(tmp, {recursive:true, force:true}); }
}
console.log(`Foundations: ${checks} checks passed.`);
