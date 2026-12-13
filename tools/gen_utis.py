#!/usr/bin/env python3
"""Writes the file types Code Preview handles into both Info.plists.

Quick Look picks a preview extension by the file's exact type identifier (UTI),
not by conformance, so "every code file" has to be spelled out:

  SYSTEM   types macOS (or Xcode) already declares. Listed as-is.
  THIRD    identifiers other popular apps declare for the same extensions
           (VS Code, BBEdit, ...). If one of those apps is installed, its UTI
           may win for that extension, so the extension accepts them too.
  IMPORTS  extensions macOS has no type for. The app declares them
           (UTImportedTypeDeclarations) as source code, and the extension
           also accepts the dynamic "dyn.*" type the system would otherwise
           assign, in case another app's declaration is what's in effect.

Text-like formats macOS or other apps already preview (Markdown, HTML,
CSV/TSV, property lists) are included too, so every technical file looks the
same. Binary property lists are converted to XML by FileLoader.

Run after editing the lists:  python3 tools/gen_utis.py
"""
import pathlib, plistlib

ROOT = pathlib.Path(__file__).resolve().parent.parent

SYSTEM = """
public.source-code public.script public.shell-script public.plain-text public.text public.data
public.c-source public.c-header public.c-plus-plus-source public.c-plus-plus-header
public.objective-c-source public.objective-c-plus-plus-source public.swift-source
public.python-script public.ruby-script public.perl-script public.php-script
public.bash-script public.zsh-script public.csh-script public.ksh-script public.tcsh-script
public.assembly-source public.ada-source public.fortran-source public.fortran-77-source
public.fortran-90-source public.fortran-95-source public.pascal-source public.make-source
public.module-map public.opencl-source public.protobuf-source public.patch-file
public.json public.xml public.yaml public.toml public.css public.log
public.mig-source
com.netscape.javascript-source com.sun.java-source com.apple.applescript.text
com.apple.rez-source com.apple.xcode.strings-text com.apple.xcode.entitlements-property-list
com.apple.dt.document.scheme com.apple.metal-source
com.apple.interfacebuilder.document.cocoa com.apple.dt.interfacebuilder.document.storyboard
com.microsoft.csharp-source
net.daringfireball.markdown public.html public.xhtml
public.comma-separated-values-text public.tab-separated-values-text public.delimited-values-text
public.utf8-tab-separated-values-text public.utf8-plain-text public.utf16-plain-text
com.apple.property-list com.apple.xcode.configsettings com.apple.ical.ics
public.tsx public.jsx public.typescript public.typescript-source public.javascript-source
public.rust-source public.go-source public.kotlin-source public.markdown public.sql public.lua-script
""".split()

THIRD = """
com.microsoft.typescript com.microsoft.typescript-jsx com.microsoft.f-sharp com.microsoft.ini
com.microsoft.powershell-script org.rust-lang.source org.go.source org.kotlinlang.source
org.scala.source org.lua.lua-source org.iso.sql org.haskell.haskell-source org.erlang.erlang-source
org.julialang.julia org.vim.vim-script org.fish.source org.ocaml.ocaml-source
org.codehaus.groovy-source org.gradle.source org.coffeescript.coffeescript tk.tcl.tcl-source
org.khronos.glsl.fragment-shader org.khronos.glsl.vertex-shader org.n8gray.makefile
org.n8gray.lisp org.n8gray.scheme-source org.n8gray.verilog org.n8gray.vhdl org.n8gray.awk
org.n8gray.bat org.n8gray.ini-source com.barebones.bbedit.scss-source com.barebones.bbedit.ini-configuration
org.tug.tex org.tug.latex org.arduino.ino-source org.asm.source org.nim-lang.source
""".split()

# Claimed by the Quick Look extension only (not the app's document types).
# .ts is typed by macOS as MPEG transport-stream video; claiming it gives
# TypeScript files a preview. Real video .ts files are binary and get declined.
QL_ONLY = """
public.mpeg-2-transport-stream
""".split()

# (identifier, description, extensions)
IMPORTS = [
    ("com.microsoft.typescript", "TypeScript source", "mts cts"),
    ("com.microsoft.typescript-jsx", "TypeScript JSX source", "tsx"),
    ("com.facebook.javascript-jsx", "JavaScript JSX source", "jsx"),
    ("app.codepreview.javascript-module", "JavaScript module", "mjs cjs"),
    ("org.rust-lang.source", "Rust source", "rs"),
    ("org.go.source", "Go source", "go"),
    ("org.kotlinlang.source", "Kotlin source", "kt kts"),
    ("org.scala.source", "Scala source", "scala sc sbt"),
    ("org.lua.lua-source", "Lua source", "lua"),
    ("org.iso.sql", "SQL source", "sql"),
    ("org.haskell.haskell-source", "Haskell source", "hs lhs"),
    ("org.erlang.erlang-source", "Erlang source", "erl hrl"),
    ("org.elixir-lang.source", "Elixir source", "ex exs"),
    ("org.julialang.julia", "Julia source", "jl"),
    ("org.vim.vim-script", "Vim script", "vim"),
    ("org.fish.source", "fish script", "fish"),
    ("org.ocaml.ocaml-source", "OCaml source", "ml mli"),
    ("com.microsoft.f-sharp", "F# source", "fs fsi fsx"),
    ("org.codehaus.groovy-source", "Groovy source", "groovy"),
    ("org.gradle.source", "Gradle script", "gradle"),
    ("org.coffeescript.coffeescript", "CoffeeScript source", "coffee"),
    ("tk.tcl.tcl-source", "Tcl source", "tcl"),
    ("com.microsoft.powershell-script", "PowerShell script", "ps1 psm1 psd1"),
    ("org.n8gray.bat", "Batch file", "bat cmd"),
    ("com.microsoft.ini", "INI configuration", "ini cfg conf properties"),
    ("org.n8gray.lisp", "Lisp source", "lisp el clj cljs cljc edn"),
    ("org.n8gray.scheme-source", "Scheme source", "scm rkt"),
    ("org.n8gray.verilog", "Verilog source", "v sv svh"),
    ("org.n8gray.vhdl", "VHDL source", "vhd vhdl"),
    ("com.barebones.bbedit.scss-source", "Sass source", "scss sass"),
    ("app.codepreview.less-source", "Less source", "less"),
    ("org.dartlang.dart", "Dart source", "dart"),
    ("org.r-project.r", "R source", "r rmd"),
    ("org.nim-lang.source", "Nim source", "nim"),
    ("org.ziglang.zig", "Zig source", "zig"),
    ("org.nixos.nix", "Nix expression", "nix"),
    ("org.hashicorp.hcl", "HCL configuration", "tf tfvars hcl"),
    ("org.graphql.graphql", "GraphQL schema", "graphql gql"),
    ("app.codepreview.vue", "Vue component", "vue"),
    ("app.codepreview.svelte", "Svelte component", "svelte"),
    ("app.codepreview.astro", "Astro component", "astro"),
    ("org.khronos.glsl.source", "GLSL shader", "glsl vert frag geom comp"),
    ("com.microsoft.hlsl", "HLSL shader", "hlsl"),
    ("org.cmake.cmake", "CMake script", "cmake"),
    ("com.docker.dockerfile", "Dockerfile", "dockerfile"),
    ("app.codepreview.env", "Environment file", "env"),
    ("app.codepreview.lock", "Lock file", "lock"),
    ("app.codepreview.diff", "Diff", "diff"),
    ("app.codepreview.nginx", "nginx configuration", "nginx"),
    ("app.codepreview.solidity", "Solidity source", "sol"),
    ("app.codepreview.d", "D source", "d"),
    ("app.codepreview.crystal", "Crystal source", "cr"),
    ("app.codepreview.elm", "Elm source", "elm"),
    ("app.codepreview.purescript", "PureScript source", "purs"),
    ("app.codepreview.reason", "Reason source", "re rei"),
    ("app.codepreview.prisma", "Prisma schema", "prisma"),
    ("app.codepreview.thrift", "Thrift IDL", "thrift"),
    ("app.codepreview.awk", "AWK script", "awk"),
    ("app.codepreview.jsonc", "JSON with comments", "jsonc json5"),
    ("app.codepreview.ipynb", "Jupyter notebook", "ipynb"),
    ("app.codepreview.makefile", "Makefile", "mk mak"),
    ("app.codepreview.gitconfig", "Git configuration", "gitignore gitattributes gitmodules editorconfig"),
    ("app.codepreview.handlebars", "Handlebars template", "hbs handlebars mustache"),
    ("app.codepreview.twig", "Twig template", "twig"),
    ("app.codepreview.erb", "ERB template", "erb"),
    ("app.codepreview.haml", "Haml template", "haml"),
    ("app.codepreview.pug", "Pug template", "pug"),
    ("app.codepreview.applescript", "AppleScript source", "applescript"),
    ("app.codepreview.wgsl", "WGSL shader", "wgsl"),
    ("app.codepreview.asm", "Assembly source", "asm nasm"),
    ("app.codepreview.markdown", "Markdown document", "md markdown mdown mkd mkdn mdx"),
    ("app.codepreview.csv", "Delimited text", "csv tsv psv"),
    ("app.codepreview.rst", "reStructuredText document", "rst"),
    ("app.codepreview.asciidoc", "AsciiDoc document", "adoc asciidoc"),
    ("app.codepreview.org", "Org document", "org"),
    ("app.codepreview.jsonl", "JSON data", "jsonl ndjson geojson har sarif"),
    ("app.codepreview.xml-data", "XML document", "xsd xsl xslt gpx kml"),
    ("app.codepreview.xcconfig", "Xcode build settings", "xcconfig"),
    ("app.codepreview.pbxproj", "Xcode project data", "pbxproj"),
    ("app.codepreview.subtitles", "Subtitles", "srt vtt"),
    ("app.codepreview.starlark", "Bazel build file", "bzl bazel star"),
    ("app.codepreview.ruby-spec", "Ruby package spec", "gemspec podspec"),
    ("app.codepreview.wat", "WebAssembly text", "wat wast"),
    ("app.codepreview.llvm", "LLVM IR", "ll"),
    ("app.codepreview.bibtex", "BibTeX database", "bib"),
]

B32 = "abcdefghkmnpqrstuvwxyz0123456789"


def dyn_uti(ext: str) -> str:
    """The type macOS assigns to an undeclared extension (conforming to public.data)."""
    bits = "".join(f"{b:08b}" for b in f"?0=6:1={ext}".encode())
    bits += "0" * (-len(bits) % 5)
    return "dyn.a" + "".join(B32[int(bits[i:i + 5], 2)] for i in range(0, len(bits), 5))


assert dyn_uti("sql") == "dyn.ah62d4rv4ge81g6pq"  # known value from the wild


def unique(items):
    seen = set()
    return [x for x in items if not (x in seen or seen.add(x))]


def main():
    imported = [
        {
            "UTTypeIdentifier": uti,
            "UTTypeDescription": desc,
            "UTTypeConformsTo": ["public.source-code", "public.plain-text"],
            "UTTypeTagSpecification": {"public.filename-extension": exts.split()},
        }
        for uti, desc, exts in IMPORTS
    ]
    ql_types = unique(
        SYSTEM + THIRD + QL_ONLY + [u for u, _, _ in IMPORTS]
        + [dyn_uti(e) for _, _, exts in IMPORTS for e in exts.split()]
    )

    app_plist = ROOT / "App/Info.plist"
    app = plistlib.loads(app_plist.read_bytes())
    app["UTImportedTypeDeclarations"] = imported
    app["CFBundleDocumentTypes"][0]["LSItemContentTypes"] = unique(
        SYSTEM[:4] + [u for u, _, _ in IMPORTS] + [x for x in SYSTEM[6:] if not x.startswith("com.apple.interfacebuilder")]
    )
    app_plist.write_bytes(plistlib.dumps(app, sort_keys=False))

    ql_plist = ROOT / "QuickLook/Info.plist"
    ql = plistlib.loads(ql_plist.read_bytes())
    ql["NSExtension"]["NSExtensionAttributes"]["QLSupportedContentTypes"] = ql_types
    ql_plist.write_bytes(plistlib.dumps(ql, sort_keys=False))

    print(f"{len(imported)} imported types, {len(ql_types)} Quick Look types")


if __name__ == "__main__":
    main()
