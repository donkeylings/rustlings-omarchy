"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

// Exercise the actual QML JavaScript with progress changing after a check.
const panel = fs.readFileSync(path.join(__dirname, "..", "Panel.qml"), "utf8");
const exerciseBinding = panel.match(/readonly property var exercise: \{([\s\S]*?)\n  \}/)[1];
const openEditor = panel.match(/  function openEditor\(\) \{[\s\S]*?\n  \}/)[0];
const context = vm.createContext({
  exercises: [{ id: "intro1" }, { id: "intro2" }, { id: "variables1" }],
  completed: [], selectedId: "", openingEditor: false, editorOpen: false,
  updateProc: { running: false }, ensureProc: { running: false },
  sourceFile: { reload() {} },
});
context.hostWidget = {
  selectExercise(id) { context.selectedId = id; return true; },
};
vm.runInContext(`
  function currentExercise() { ${exerciseBinding} }
  Object.defineProperty(this, "exercise", { get: currentExercise });
  ${openEditor}
`, context);

assert.equal(context.exercise.id, "intro1");
context.openEditor();
context.completed = ["intro1"];
assert.equal(context.exercise.id, "intro1", "completion must preserve the editor's exercise");
assert.ok(context.completed.includes(context.exercise.id), "Next button's completion condition must be true");

context.openingEditor = false;
context.selectedId = "intro2";
context.openEditor();
context.completed = ["intro1", "intro2"];
assert.equal(context.exercise.id, "intro2");
console.log("Panel navigation: implicit and explicit selections stay stable after completion.");
