# Code Preview

Press Space on a code file in Finder and see the code, highlighted and with line numbers, instead of a blank document icon.

Code Preview is a small macOS app with a Quick Look extension, in the spirit of [Markdown Preview](https://github.com/pluk-inc/markdown-preview) but for source code. It knows 190+ languages through [highlight.js](https://highlightjs.org), follows your Light or Dark appearance with colours taken from Xcode's default themes, and keeps line numbers out of anything you copy. The app itself is a short setup guide with a preview pane: drop any file on it or press ⌘O to see how it will look.

Requires macOS 14 Sonoma or later.

## Install

With [Homebrew](https://brew.sh):

```bash
brew install --cask jachymri/tap/code-preview
```

Or without Homebrew, paste this into Terminal. It downloads the latest build into Applications and opens it:

```bash
curl -fL https://github.com/jachymri/code-preview-macos/releases/latest/download/CodePreview.zip -o /tmp/CodePreview.zip && ditto -x -k /tmp/CodePreview.zip /Applications && open "/Applications/Code Preview.app"
```

Open Code Preview, click **Open System Settings**, turn on **Code Preview**, and press Space on a code file in Finder.

Long lines wrap by default. To scroll sideways instead, open Code Preview › Settings (⌘,) and turn off **Wrap long lines**.

## Build it yourself

You need Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen), which turns `project.yml` into the Xcode project.

```bash
brew install xcodegen
```

```bash
xcodegen generate && open CodePreview.xcodeproj
```

Pick the **CodePreview** scheme and press ⌘R. The project signs with "Sign to Run Locally", which is enough on your own Mac. If the extension doesn't show up in System Settings, choose your Apple ID team under Signing & Capabilities for both targets (a free account works) and build again. Before sharing the app with anyone, change the `com.example` bundle identifiers in `project.yml`.

To keep it installed, copy the built app (Product › Show Build Folder in Finder) to `/Applications` and open it once.

## Turn it on

Open the app once so macOS registers the extension, then turn on Code Preview in System Settings › General › Login Items & Extensions › Quick Look (on macOS Sonoma: Privacy & Security › Extensions › Quick Look). The app's **Open System Settings** button takes you there.

If Finder still shows the old icon, Quick Look is holding on to a cached answer. The app's **Reset Quick Look** button does the same as:

```bash
qlmanage -r && qlmanage -r cache
```

To check that macOS sees the extension, and which type a file has:

```bash
pluginkit -m -v -p com.apple.quicklook.preview | grep -i codepreview
```

```bash
mdls -name kMDItemContentType path/to/file
```

You can also preview a file straight from Terminal, which prints errors if something goes wrong:

```bash
qlmanage -p samples/example.rs
```

## How it works

Quick Look chooses an extension by the file's exact type identifier, so "every code file" has to be spelled out. `tools/gen_utis.py` holds that list. It covers the types macOS already knows (Swift, C, Python, JSON…), the identifiers other editors such as VS Code declare, and over 100 extensions macOS has no type for at all (Rust, Go, Kotlin, TSX, Vue, Terraform…). The app declares those as source code, and the extension also accepts the fallback type macOS would otherwise give them. Files without an extension (`Makefile`, `Dockerfile`, scripts with a `#!` line) arrive as plain data: the extension shows them if they're text and declines binary files, which should leave them to the standard preview.

When you press Space, the extension reads up to the first 2 MB of the file, works out the language from the file name, extension or `#!` line, and runs highlight.js inside JavaScriptCore. The answer is a static HTML page with no scripts. About 40 common languages load up front; the rest load the first time a file needs them. The page logic lives in `Shared/Resources/preview.js` and the look in `Shared/Resources/preview.css`. The app uses the same renderer for its preview pane.

To support another extension, add it to `IMPORTS` in `tools/gen_utis.py` and run it. If highlight.js doesn't recognise the extension, map it to a grammar in the `EXTENSIONS` table in `preview.js`.

## Known limits

Markdown, HTML, CSV and property lists are shown as source, like everything else (binary property lists are converted to XML). If another installed app also previews Markdown, macOS picks one of the two; turn the other off in the same Quick Look list in System Settings. macOS types every `.ts` file as MPEG transport-stream video, so the extension claims that type too: TypeScript files get a code preview, while real `.ts` videos (binary) lose their video preview. Files with an unusual extension that another installed app has declared as something other than text may also keep their old preview. A Quick Look window that's already open doesn't change colours if you switch between Light and Dark; reopen it.

## Development

```bash
python3 tools/gen_utis.py          # rewrite the type lists in both Info.plists
python3 tools/build_aliases.py     # rebuild hljs/aliases.json after updating highlight.js
python3 tools/check_contrast.py    # every text colour must stay at 4.5:1 or better
node tools/test_preview.mjs        # page logic, with a stand-in highlighter
node tools/test_preview.mjs --real # same, with the bundled highlight.js; writes samples/rendered-example.html
```

`tools/fileloader-test/main.swift` tests the file reading (encodings, binary detection, the 2 MB cut); the command to run it is at the top of the file.

highlight.js 11.12 is bundled under its BSD-3-Clause licence in `Shared/Resources/hljs/`.
