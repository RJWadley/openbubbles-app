#!/usr/bin/env python3
"""Strip duplicate `impl SseDecode/SseEncode for <TY>` blocks from frb_generated.rs.

Works around a flutter_rust_bridge 2.3.0 codegen bug where adding new modules
causes a handful of primitive Option/tuple impls to be emitted twice, producing
E0119 conflicting-implementation errors.

Run after `flutter_rust_bridge_codegen generate`.
"""
import re
import sys
from pathlib import Path

PATH = Path(sys.argv[1] if len(sys.argv) > 1 else
            "rust/src/frb_generated.rs")

src = PATH.read_text()

# Capture `impl SseDecode for X {` or `impl SseEncode for X {` and the matching
# closing brace at column 0. Block ends at the next `\n}\n` at column 0.
pattern = re.compile(
    r"^(impl (?:SseDecode|SseEncode) for [^{]+\{.*?\n\})\n",
    re.MULTILINE | re.DOTALL,
)

seen = set()
removed = 0
out = []
last = 0
for m in pattern.finditer(src):
    block = m.group(1)
    head = block.split("{", 1)[0].strip()
    if head in seen:
        # Keep everything up to but not including this block, then skip it.
        out.append(src[last:m.start()])
        last = m.end()
        removed += 1
    else:
        seen.add(head)
out.append(src[last:])

new = "".join(out)
PATH.write_text(new)
print(f"removed {removed} duplicate impl blocks from {PATH}")
