"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const { execFileSync } = require("node:child_process");

const script = fs.readFileSync(path.join(__dirname, "..", "RustSyntax.js"), "utf8");
const syntax = vm.createContext({});
vm.runInContext(script.replace(/^\.pragma library\s*/m, ""), syntax);
const colors = {keyword:"#123456", type:"#234567", string:"#345678",
  comment:"#456789", number:"#567890", macro:"#678901"};

const html = syntax.toHtml('pub fn answer() -> i32 {\n    // <img src="bad">\n    42\n}\n', colors);
assert.match(html, /color:#123456[^>]*>pub/);
assert.match(html, /color:#234567[^>]*>i32/);
assert.match(html, /color:#567890[^>]*>42/);
assert.match(html, /&lt;img&nbsp;src=&quot;bad&quot;&gt;/);
assert.doesNotMatch(html, /<img/);
assert.match(syntax.toHtml('"// not a comment"', colors), /color:#345678/);
assert.match(syntax.toHtml('/* outer /* inner */ end */', colors), /color:#456789/);
assert.equal(syntax.lineNumbers('a\nb\n'), '1\n2\n3');
assert.equal(syntax.toHtml('x'.repeat(40001), colors), '');
const prose = syntax.toProseHtml('Use if n > 0 { n + 1 } and Vec<i32>. <img src="bad">', colors);
assert.match(prose, /color:#123456[^>]*>if/);
assert.match(prose, /color:#234567[^>]*>Vec/);
assert.match(prose, /color:#567890[^>]*>0/);
assert.match(prose, /Use <span/);
assert.doesNotMatch(prose, /&nbsp;/);
assert.match(prose, /&lt;img src=/);
assert.match(prose, /&quot;bad&quot;/);
assert.doesNotMatch(prose, /<img/);
const metadata = fs.readFileSync(path.join(__dirname, "..", "upstream", "info.toml"), "utf8");
const hint = metadata.match(/name = "primitive_types4"[\s\S]*?hint = """([\s\S]*?)"""/)[1];
const hintHtml = syntax.toProseHtml(hint, colors);
for (const url of [
  "https://doc.rust-lang.org/book/ch04-03-slices.html",
  "https://doc.rust-lang.org/nomicon/coercions.html",
]) {
  assert.ok(hintHtml.includes(`<a href="${url}">${url}</a>`));
}
// Check every bundled hint using the same TOML parser as the wrapper.
const exercises = JSON.parse(execFileSync("python3", ["-c",
  "import json, sys, tomllib; print(json.dumps(tomllib.load(open(sys.argv[1], 'rb'))['exercises']))",
  path.join(__dirname, "..", "upstream", "info.toml"),
], { encoding: "utf8" }));
let linkedHints = 0;
let hintLinks = 0;
for (const exercise of exercises) {
  const hint = exercise.hint || "";
  const expected = (hint.match(/https?:\/\/[^\s]+/g) || [])
    .map(url => url.replace(/[.,;:!?)]+$/, ""));
  const rendered = syntax.toProseHtml(hint, colors);
  const actual = Array.from(rendered.matchAll(/<a href="([^"]+)">([^<]+)<\/a>/g));
  assert.deepEqual(actual.map(link => link[1]), expected, `${exercise.name}: all hint URLs must be clickable`);
  assert.deepEqual(actual.map(link => link[2]), expected, `${exercise.name}: link text must preserve the URL`);
  if (expected.length) linkedHints++;
  hintLinks += expected.length;
}
console.log(`Hint links: ${hintLinks} URLs across ${linkedHints} hints checked (${exercises.length} hints scanned).`);
assert.equal(syntax.toProseHtml('See (https://example.com/a_(b)). Then https://example.com/?a=1&b=2#part!', colors),
  'See (<a href="https://example.com/a_(b)">https://example.com/a_(b)</a>). Then <a href="https://example.com/?a=1&amp;b=2#part">https://example.com/?a=1&amp;b=2#part</a>!');
assert.doesNotMatch(syntax.toProseHtml('javascript:alert(1) <a href="bad">bad</a>', colors), /<a /);
assert.doesNotMatch(syntax.toHtml('https://example.com', colors), /<a /);
assert.equal(syntax.toProseHtml('x'.repeat(40001), colors), '');
console.log("Rust syntax colors and prose passed.");
