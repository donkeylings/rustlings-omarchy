"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const script = fs.readFileSync(path.join(__dirname, "..", "Drafts.js"), "utf8");
const drafts = vm.createContext({});
vm.runInContext(script.replace(/^\.pragma library\s*/m, ""), drafts);
const plain = (value) => JSON.parse(JSON.stringify(value));

// Missing or empty storage starts empty; malformed storage is reported, not replaced.
assert.deepEqual(plain(drafts.parse("")), {ok: true, data: {version: 1, drafts: {}}});
for (const bad of ["broken", "[]", "null", '{"version":2,"drafts":{}}', '{"version":1,"drafts":[]}'])
  assert.equal(drafts.parse(bad).ok, false, bad);

// Cursor-only entries and unchanged writes.
let data = drafts.empty();
let result = drafts.remember(data, "puzzles/sum-evens", 12, null, null, "2026-11-15T10:00:00Z");
assert.equal(result.changed, true);
assert.deepEqual(plain(drafts.entry(result.data, "puzzles/sum-evens")), {cursor: 12, at: "2026-11-15T10:00:00Z"});
assert.equal(drafts.remember(result.data, "puzzles/sum-evens", 12, null, null, "later").changed, false);
assert.equal(Object.keys(data.drafts).length, 0, "remember must not mutate its input");

// Unsaved text is stored with its base and dropped once the source is saved.
data = drafts.remember(result.data, "puzzles/sum-evens", 3, "fn edited", "fn saved", "t").data;
assert.equal(drafts.entry(data, "puzzles/sum-evens").text, "fn edited");
data = drafts.remember(data, "puzzles/sum-evens", 3, null, null, "t2").data;
assert.equal(drafts.entry(data, "puzzles/sum-evens").text, undefined);

// Invalid keys, cursors and oversized text are refused.
for (const key of ["../escape", "puzzles/../x", "2026-11-15-unknown", "/tmp/x", ""])
  assert.equal(drafts.remember(data, key, 0, null, null, "t").data, null, key);
assert.equal(drafts.remember(data, "puzzles/a", -1, null, null, "t").data, null);
assert.equal(drafts.remember(data, "puzzles/a", 1.5, null, null, "t").data, null);
const huge = "x".repeat(drafts.maxTextLength + 1);
assert.equal(drafts.remember(data, "puzzles/a", 0, huge, "", "t").data, null);
assert.equal(drafts.entry({version: 1, drafts: {"puzzles/a": {cursor: "1"}}}, "puzzles/a"), null);
assert.equal(drafts.entry({version: 1, drafts: {}}, "toString"), null);

// Restore: matching base restores, changed file reports a conflict, saved draft is a no-op.
const entry = {cursor: 50, text: "fn edited()", base: "fn saved()"};
assert.deepEqual(plain(drafts.restore(entry, "fn saved()")),
  {text: "fn edited()", cursor: 11, restored: true, conflict: null});
assert.deepEqual(plain(drafts.restore(entry, "fn external()")),
  {text: "fn external()", cursor: 13, restored: false, conflict: "fn edited()"});
assert.deepEqual(plain(drafts.restore(entry, "fn edited()")),
  {text: "fn edited()", cursor: 11, restored: false, conflict: null});
assert.deepEqual(plain(drafts.restore({cursor: 4}, "fn main() {}")),
  {text: "fn main() {}", cursor: 4, restored: false, conflict: null});
assert.deepEqual(plain(drafts.restore(null, "abc")), {text: "abc", cursor: 0, restored: false, conflict: null});

// Pruning drops the oldest cursor-only entries and keeps unsaved text.
data = drafts.empty();
data.drafts["puzzles/keep-text"] = {cursor: 0, at: "0000", text: "a", base: "b"};
for (let i = 0; i < drafts.maxEntries + 5; i++)
  data.drafts[`puzzles/p${String(i).padStart(3, "0")}`] = {cursor: 0, at: String(1000 + i)};
data = drafts.remember(data, "puzzles/newest", 0, null, null, "9999").data;
const keys = Object.keys(data.drafts);
assert.equal(keys.length, drafts.maxEntries);
assert.ok(keys.includes("puzzles/keep-text"));
assert.ok(keys.includes("puzzles/newest"));
assert.ok(!keys.includes("puzzles/p000"));
