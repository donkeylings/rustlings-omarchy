"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const source = fs.readFileSync(path.join(__dirname, "..", "Progress.js"), "utf8");
const progress = vm.createContext({});
vm.runInContext(source.replace(/^\.pragma library\s*/m, ""), progress);
const puzzles = [{id:"one"}, {id:"two"}, {id:"three"}];
const saved = {completed:{one:{project:"2026-11-14-beginner"}, two:{project:"puzzles/two"}}};
assert.equal(progress.count(saved, puzzles), 2);
assert.equal(progress.selected(puzzles, "", saved).id, "three");
assert.equal(progress.selected(puzzles, "one", saved).id, "one");
assert.equal(progress.next(puzzles, "one", saved).id, "three");
assert.equal(progress.next(puzzles, "three", {completed:{one:{}, two:{}, three:{}}}), null);
assert.equal(progress.projectKey("path", "2026-11-15", "beginner", puzzles[0], saved), "2026-11-14-beginner");
assert.equal(progress.projectKey("daily", "2026-11-15", "beginner", puzzles[0], saved), "2026-11-15-beginner");
assert.equal(progress.projectKey("path", "2026-11-15", "beginner", puzzles[2], saved), "puzzles/three");
assert.equal(progress.projectKey("path", "2026-11-15", "beginner", puzzles[0],
  {completed:{one:{project:"../../escape"}}}), "puzzles/one");
assert.equal(progress.projectKey("path", "2026-11-15", "beginner", puzzles[0],
  {completed:{one:{project:"2026-11-14-pro"}}}), "puzzles/one");
