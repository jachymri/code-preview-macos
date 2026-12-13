// Tests Shared/Resources/preview.js (language picking, line splitting, page
// output) with a stand-in for highlight.js.   node tools/test_preview.mjs
//
// To test against the real highlight.js too, run:  node tools/test_preview.mjs --real
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";

const root = path.join(path.dirname(new URL(import.meta.url).pathname), "..");
const read = p => fs.readFileSync(path.join(root, p), "utf8");
const real = process.argv.includes("--real");

const ctx = vm.createContext({});
if (real) {
  vm.runInContext(read("Shared/Resources/hljs/highlight.min.js"), ctx);
} else {
  // Same output shape as highlight.js: escaped text plus nested spans.
  ctx.hljs = {
    getLanguage: n => (["swift", "rust", "javascript", "bash", "python"].includes(n) ? { name: n[0].toUpperCase() + n.slice(1) } : undefined),
    highlight: code => ({
      value: code
        .replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
        .replace(/\/\*[\s\S]*?\*\//g, m => `<span class="hljs-comment">${m}</span>`)
        .replace(/"([^"\n]*)"/g, '<span class="hljs-string">"$1"</span>')
        .replace(/\b(let|func|fn)\b/g, '<span class="hljs-keyword">$1</span>'),
    }),
  };
}
vm.runInContext(read("Shared/Resources/preview.js"), ctx);
vm.runInContext(`CodePreview.setAliases(${read("Shared/Resources/hljs/aliases.json")})`, ctx);
const CP = ctx.CodePreview;

// Language picking
const cases = {
  "main.rs": "rust", "app.tsx": "typescript", "x.mts": "typescript", "Package.swift": "swift",
  "Makefile": "makefile", "Dockerfile": "dockerfile", "Dockerfile.dev": "dockerfile",
  "CMakeLists.txt": "cmake", "Gemfile": "ruby", ".zshrc": "bash", ".gitignore": "bash",
  "App.vue": "xml", "config.toml": "ini", "notes.txt": "plaintext", "LICENSE": "plaintext",
  "view.h": "c", "thing.mm": "objectivec", "a.yml": "yaml", "Info.plist": "xml",
  "unknownfile": "plaintext", "x.weirdext": "plaintext", "foo.constructor": "plaintext",
  "toString": "plaintext", "View.m": "objectivec", "a.hpp": "cpp", "a.cc": "cpp", "a.cxx": "cpp",
  "a.ino": "arduino", "a.c": "c", "a.cpp": "cpp", "a.go": "go", "a.kt": "kotlin", "a.py": "python",
};
for (const [file, want] of Object.entries(cases)) {
  assert.equal(CP.resolve(file, ""), want, file);
}
assert.equal(CP.resolve("deploy", "#!/usr/bin/env bash"), "bash");
assert.equal(CP.resolve("tool", "#!/usr/bin/python3"), "python");
assert.equal(CP.resolve("run", "#!/usr/bin/env node"), "javascript");

// A span that crosses lines is closed and reopened on each line.
const split = CP.splitLines('a<span class="c">/* one\ntwo\nthree */</span>b');
assert.deepEqual(JSON.parse(JSON.stringify(split)), [
  'a<span class="c">/* one</span>',
  '<span class="c">two</span>',
  '<span class="c">three */</span>b',
]);

// Page output
const src = 'let a = "x" /* multi\nline */\n\n<tag> & done\n';
const page = CP.renderPage(src, { language: real ? "rust" : "swift", css: "/*css*/", theme: "dark", size: "1 KB" });
assert.match(page, /^<!doctype html><html class="dark">/);
assert.ok(page.includes("<style>/*css*/</style>"));
assert.equal((page.match(/<div class="l">/g) || []).length, 4, "4 lines (final newline dropped)");
assert.ok(page.includes("&lt;tag&gt; &amp; done"), "source is escaped");
assert.ok(page.includes('<div class="l"><br></div>'), "blank line keeps its height");
assert.ok(page.includes("4 lines"));
assert.ok(page.includes("1 KB"));
assert.ok(!/<script/i.test(page), "no scripts in the page");
assert.ok(page.includes("--digits:1"));

// Plain text and auto theme
const plain = CP.renderPage("<b>hi</b>", { language: "plaintext" });
assert.match(plain, /^<!doctype html><html><head>/);
assert.ok(plain.includes("&lt;b&gt;hi&lt;/b&gt;"));
assert.ok(plain.includes("Plain Text"));

// Long files are cut, with a note.
const long = Array.from({ length: 20005 }, (_, i) => `line ${i}`).join("\n");
const longPage = CP.renderPage(long, { language: "plaintext" });
assert.equal((longPage.match(/<div class="l">/g) || []).length, 0, "big files use the flat layout");
assert.ok(longPage.includes('<pre class="gutter" aria-hidden="true">1\n2\n'));
assert.ok(longPage.includes("\n20000</pre>"));
assert.ok(longPage.includes("line 19999</pre>"));
assert.ok(longPage.includes("Showing the first 20,000 lines"));
assert.ok(longPage.includes("20,005 lines"));

// Wrapping can be turned off
assert.ok(CP.renderPage("a\n", { language: "plaintext" }).includes('class="code rows"'), "wraps by default");
assert.ok(CP.renderPage("a\n", { language: "plaintext", wrap: false }).includes('class="code rows nowrap"'), "no-wrap class");

// CRLF line endings
assert.equal((CP.renderPage("a\r\nb\r\n", { language: "plaintext" }).match(/<div class="l">/g) || []).length, 2);

// With --real, write a sample page to look at in a browser.
if (real) {
const out = path.join(root, "samples", "rendered-example.html");
const css = read("Shared/Resources/preview.css");
fs.writeFileSync(out, CP.renderPage(read("samples/Example.swift"), { language: "swift", css, size: "2 KB" }));
console.log("wrote", path.relative(root, out));
}
console.log(`all tests passed${real ? " (real highlight.js)" : " (stand-in highlighter)"}`);
