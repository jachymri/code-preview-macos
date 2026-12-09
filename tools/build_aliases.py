#!/usr/bin/env python3
"""Builds Shared/Resources/hljs/aliases.json from the grammar files, by reading
them as text (nothing is executed). Maps every grammar name and alias to the
file in languages/ that defines it. Run after updating highlight.js:

    python3 tools/build_aliases.py
"""
import json, pathlib, re

root = pathlib.Path(__file__).resolve().parent.parent / "Shared/Resources/hljs"

# When two grammars claim the same alias (arduino also claims "cc" and "hpp",
# mercury claims "m"), the ones bundled in highlight.min.js win: those are the
# mainstream languages.
core = {n.replace("_", "-") for n in re.findall(r"grmr_(\w+)", (root / "highlight.min.js").read_text())}
files = sorted((root / "languages").glob("*.min.js"),
               key=lambda f: (f.name.removesuffix(".min.js") not in core, f.name))

mapping = {}
for f in files:
    grammar = f.name.removesuffix(".min.js")
    text = f.read_text(encoding="utf-8")
    assert f'registerLanguage("{grammar}"' in text, f.name
    mapping.setdefault(grammar, grammar)
    for group in re.findall(r'aliases:\[([^\]]*)\]', text):
        for alias in re.findall(r'"([^"]+)"', group):
            mapping.setdefault(alias.lower(), grammar)
(root / "aliases.json").write_text(json.dumps(mapping, sort_keys=True) + "\n")
print(len(mapping), "aliases")
