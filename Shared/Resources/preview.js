// Turns source text into a self-contained HTML page. Runs inside JavaScriptCore
// (see CodeRenderer.swift) after highlight.min.js, so `hljs` is a global.
// The page it returns contains no scripts: Quick Look shows it as static HTML.
var CodePreview = (function () {
  "use strict";

  var MAX_LINES = 20000;          // beyond this, show the start and say so
  var MAX_HIGHLIGHT_CHARS = 400000; // beyond this, skip colouring (keeps previews instant)
  // Beyond this, use the flat layout: one block of numbers beside one block of
  // code, no wrapping. A box per line takes WebKit seconds at 20,000 lines.
  var MAX_ROW_LINES = 5000;

  // Filled in by CodeRenderer from hljs/aliases.json: name or alias -> grammar file.
  var aliases = {};

  // Whole file names that say what they are.
  var FILENAMES = {
    "makefile": "makefile", "gnumakefile": "makefile", "justfile": "makefile",
    "dockerfile": "dockerfile", "containerfile": "dockerfile",
    "cmakelists.txt": "cmake",
    "gemfile": "ruby", "rakefile": "ruby", "podfile": "ruby", "fastfile": "ruby",
    "appfile": "ruby", "brewfile": "ruby", "vagrantfile": "ruby", "guardfile": "ruby",
    "dangerfile": "ruby", "gemfile.lock": "plaintext", "podfile.lock": "yaml",
    "package.swift": "swift", "build.gradle": "gradle", "jenkinsfile": "groovy",
    "procfile": "yaml", "caddyfile": "nginx", "nginx.conf": "nginx",
    ".bashrc": "bash", ".bash_profile": "bash", ".profile": "bash", ".zshrc": "bash",
    ".zprofile": "bash", ".zshenv": "bash", ".bash_aliases": "bash", ".envrc": "bash",
    ".env": "bash", ".gitconfig": "ini", ".editorconfig": "ini", ".npmrc": "ini",
    ".vimrc": "vim", ".gvimrc": "vim", ".clang-format": "yaml", ".prettierrc": "json",
    ".eslintrc": "json", ".babelrc": "json", ".swiftlint.yml": "yaml",
    "pipfile": "ini", "cargo.lock": "ini", "go.mod": "go", "go.sum": "plaintext",
    "license": "plaintext", "readme": "plaintext", "authors": "plaintext"
  };

  // Extensions highlight.js has no alias for, mapped to the closest grammar.
  var EXTENSIONS = {
    "m": "objectivec", "htm": "xml", "vue": "xml", "svelte": "xml", "astro": "xml", "xaml": "xml", "csproj": "xml",
    "fsproj": "xml", "vbproj": "xml", "props": "xml", "targets": "xml", "resx": "xml",
    "xib": "xml", "storyboard": "xml", "entitlements": "xml", "xcscheme": "xml",
    "jsonc": "json", "json5": "json", "ipynb": "json", "webmanifest": "json",
    "cjs": "javascript", "mts": "typescript", "cts": "typescript",
    "jl": "julia", "rmd": "markdown", "mk": "makefile", "mak": "makefile",
    "conf": "ini", "cfg": "ini", "env": "bash", "zsh-theme": "bash",
    "gitignore": "bash", "gitattributes": "bash", "dockerignore": "bash", "gitmodules": "ini",
    "hbs": "handlebars", "mustache": "handlebars", "svh": "verilog", "sv": "verilog",
    "vert": "glsl", "frag": "glsl", "geom": "glsl", "comp": "glsl", "wgsl": "rust",
    "metal": "cpp", "hlsl": "cpp", "cu": "cpp", "cuh": "cpp", "ino": "arduino",
    "sol": "javascript", "prisma": "graphql", "tfvars": "ini", "tf": "ini", "hcl": "ini",
    "mdown": "markdown", "mkd": "markdown", "mkdn": "markdown", "mdx": "markdown",
    "jsonl": "json", "ndjson": "json", "geojson": "json", "har": "json", "sarif": "json",
    "xsd": "xml", "xsl": "xml", "xslt": "xml", "gpx": "xml", "kml": "xml",
    "xcconfig": "ini", "bzl": "python", "bazel": "python", "star": "python",
    "gemspec": "ruby", "podspec": "ruby", "wat": "wasm", "wast": "wasm", "ll": "llvm", "bib": "latex",
    "csv": "plaintext", "tsv": "plaintext", "psv": "plaintext", "rst": "plaintext", "org": "plaintext",
    "srt": "plaintext", "vtt": "plaintext", "ics": "plaintext", "pbxproj": "plaintext",
    "lock": "plaintext", "log": "plaintext", "txt": "plaintext", "text": "plaintext",
    "strings": "plaintext", "nasm": "x86asm", "asm": "x86asm", "s": "armasm"
  };

  // #! interpreters for files without an extension.
  var SHEBANGS = [
    [/\b(ba|z|k|da|fi)?sh\b/, "bash"], [/\bpython[0-9.]*\b/, "python"],
    [/\b(node|deno|bun)\b/, "javascript"], [/\bruby\b/, "ruby"], [/\bperl\b/, "perl"],
    [/\bphp\b/, "php"], [/\blua\b/, "lua"], [/\bswift\b/, "swift"], [/\bosascript\b/, "applescript"],
    [/\bawk\b/, "awk"], [/\bRscript\b/, "r"], [/\btclsh\b/, "tcl"], [/\bpwsh\b/, "powershell"]
  ];

  // Own-property lookup, so names like "constructor" don't hit Object.prototype.
  function lookup(table, key) {
    return Object.prototype.hasOwnProperty.call(table, key) ? table[key] : "";
  }

  function grammarFor(name) {
    if (!name) return "";
    if (name === "plaintext") return "plaintext";
    return lookup(aliases, name.toLowerCase());
  }

  // Returns the grammar file name to use ("" means plain text).
  function resolve(filename, firstLine) {
    var lower = String(filename || "").toLowerCase();
    var named = lookup(FILENAMES, lower);
    if (named) return grammarFor(named) || named;
    if (/^dockerfile[.-]/.test(lower) || /\.dockerfile$/.test(lower)) return "dockerfile";
    if (/^makefile[.-]/.test(lower)) return "makefile";

    var dot = lower.lastIndexOf(".");
    if (dot > 0 || (dot === 0 && lower.length > 1)) {
      var ext = lower.slice(dot + 1);
      var mapped = lookup(EXTENSIONS, ext);
      var g = mapped ? grammarFor(mapped) || mapped : grammarFor(ext);
      if (g) return g;
    }

    var line = String(firstLine || "");
    if (line.slice(0, 2) === "#!") {
      for (var i = 0; i < SHEBANGS.length; i++) {
        if (SHEBANGS[i][0].test(line)) return grammarFor(SHEBANGS[i][1]);
      }
    }
    if (/^<\?xml\b/.test(line)) return "xml";
    return "plaintext";
  }

  function escapeHTML(s) {
    return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  }

  // highlight.js output is text plus nested <span class="…">. A span can run
  // across lines (block comments, template strings), so close the open spans
  // at every newline and reopen them on the next line.
  function splitLines(html) {
    var lines = [], open = [], current = "";
    var token = /(<span[^>]*>)|(<\/span>)|(\n)|([^<\n]+)/g, m;
    while ((m = token.exec(html)) !== null) {
      if (m[1]) { open.push(m[1]); current += m[1]; }
      else if (m[2]) { open.pop(); current += m[2]; }
      else if (m[3]) {
        lines.push(current + repeat("</span>", open.length));
        current = open.join("");
      } else current += m[4];
    }
    lines.push(current);
    return lines;
  }

  function repeat(s, n) { var out = ""; while (n-- > 0) out += s; return out; }

  function isBlank(lineHTML) { return lineHTML.replace(/<[^>]*>/g, "") === ""; }

  function displayName(grammar) {
    if (!grammar || grammar === "plaintext") return "Plain Text";
    var lang = typeof hljs !== "undefined" && hljs.getLanguage(grammar);
    return (lang && lang.name) || grammar;
  }

  function formatCount(n) {
    return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ",");
  }

  // options: { language, css, theme: "light" | "dark" | "", size: "4 KB",
  //            truncated: bool (file was larger than what was read) }
  function renderPage(text, options) {
    var o = options || {};
    var code = String(text).replace(/\r\n?/g, "\n");
    var language = o.language || "plaintext";

    var lines = code.split("\n");
    if (lines.length > 1 && lines[lines.length - 1] === "") lines.pop(); // final newline
    var totalLines = lines.length;
    var cut = totalLines > MAX_LINES;
    if (cut) { lines = lines.slice(0, MAX_LINES); }
    code = lines.join("\n");

    var body;
    var canHighlight = language !== "plaintext" && code.length <= MAX_HIGHLIGHT_CHARS &&
      typeof hljs !== "undefined" && hljs.getLanguage(language);
    if (canHighlight) {
      try {
        body = hljs.highlight(code, { language: language, ignoreIllegals: true }).value;
      } catch (e) {
        body = escapeHTML(code);
      }
    } else {
      body = escapeHTML(code);
    }

    var htmlLines = splitLines(body);
    var digits = String(htmlLines.length).length;
    var main;
    if (htmlLines.length > MAX_ROW_LINES) {
      var numbers = new Array(htmlLines.length);
      for (var n = 0; n < numbers.length; n++) numbers[n] = n + 1;
      main = '<main class="flat"><pre class="gutter" aria-hidden="true">' + numbers.join("\n") +
        '</pre><pre class="code">' + htmlLines.join("\n") + "</pre></main>";
    } else {
      var rows = new Array(htmlLines.length);
      for (var i = 0; i < htmlLines.length; i++) {
        var l = htmlLines[i];
        rows[i] = '<div class="l">' + (isBlank(l) ? l + "<br>" : l) + "</div>";
      }
      main = '<main class="code rows' + (o.wrap === false ? " nowrap" : "") + '" style="--digits:' + digits + '">' + rows.join("") + "</main>";
    }

    var meta = [displayName(language), formatCount(totalLines) + (totalLines === 1 ? " line" : " lines")];
    if (o.size) meta.push(o.size);

    var note = "";
    if (cut || o.truncated) {
      note = '<p class="note">Showing the first ' + formatCount(htmlLines.length) +
        " lines. Open the file to see the rest.</p>";
    } else if (language !== "plaintext" && !canHighlight && code.length > MAX_HIGHLIGHT_CHARS) {
      note = '<p class="note">This file is large, so it’s shown without colours.</p>';
    }

    var themeClass = o.theme === "dark" || o.theme === "light" ? ' class="' + o.theme + '"' : "";

    return "<!doctype html><html" + themeClass + "><head><meta charset=\"utf-8\">" +
      '<meta name="color-scheme" content="light dark">' +
      "<style>" + (o.css || "") + "</style></head><body>" +
      '<header class="meta">' + meta.map(escapeHTML).join('<span class="sep">·</span>') + "</header>" +
      main +
      note + "</body></html>";
  }

  return {
    setAliases: function (map) { aliases = map || {}; },
    resolve: resolve,
    renderPage: renderPage,
    splitLines: splitLines
  };
})();
