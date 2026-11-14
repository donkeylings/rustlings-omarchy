"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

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
console.log("Rust syntax colors: 9 checks passed.");
