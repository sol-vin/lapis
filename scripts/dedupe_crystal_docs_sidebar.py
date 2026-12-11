#!/usr/bin/env python3
"""
Deduplicates the repeated Crystal `crystal docs` `<div class="types-list">...</div>`
sidebar tree across a generated HTML documentation directory (and any nested
version subdirectories such as `_gh_pages/4.8-stable`).

Why:
  Crystal's HTML doc generator embeds the full 200-480 KB `<div class="types-list">`
  sidebar verbatim into every single `.html` file (~2,200-4,500 files), producing
  1-2+ GB per version and exceeding GitHub Pages' 1 GB uncompressed site limit.

How:
  1. Extracts the canonical root `<div class="types-list"><ul>...</ul></div>`
     markup from `<doc_root>/index.html` (where all links are root-relative).
  2. Prepends `window.__lapisSidebarHtml` + a `DOMContentLoaded` hydration hook
     to `<doc_root>/js/doc.js` BEFORE CrystalDocs' own `DOMContentLoaded` listener,
     rewriting `href="` with `CrystalDocs.base_path` and restoring `.current` +
     ancestor `.open` classes identically to static server-rendered HTML.
  3. Replaces `<div class="types-list">...</div>` in every `.html` file under
     `<doc_root>` (non-recursively skipping nested version roots that have their
     own `js/doc.js`) with `<div class="types-list" data-current-id="..."></div>`,
     shrinking each `.html` file from ~470 KB to ~8 KB (~35-50 MB total).
"""

import json
import os
import re
import sys

TYPES_LIST_START = '<div class="types-list">'
CURRENT_LI_RE = re.compile(r'<li[^>]*\bclass="[^"]*\bcurrent\b[^"]*"[^>]*\bdata-id="([^"]+)"')
HYDRATION_MARKER = "/* __LAPIS_SIDEBAR_DEDUPE__ */"


def strip_nested_li_by_prefix(html: str, name_prefix: str) -> str:
    needle = f'data-name="{name_prefix}'
    while True:
        attr_idx = html.find(needle)
        if attr_idx == -1:
            break
        li_start = html.rfind("<li", 0, attr_idx)
        if li_start == -1:
            break
        pos = li_start
        depth = 0
        n = len(html)
        li_end = -1
        while pos < n:
            next_open = html.find("<li", pos)
            next_close = html.find("</li>", pos)
            if next_close == -1:
                break
            if next_open != -1 and next_open < next_close:
                depth += 1
                pos = next_open + 3
            else:
                depth -= 1
                pos = next_close + 5
                if depth == 0:
                    li_end = pos
                    break
        if li_end == -1:
            break
        html = html[:li_start] + html[li_end:]
    return html


def find_matching_div_end(html: str, start_idx: int) -> int:
    """Given index of `<div class="types-list">`, returns index right after its matching `</div>`."""
    pos = start_idx
    depth = 0
    n = len(html)
    while pos < n:
        next_open = html.find("<div", pos)
        next_close = html.find("</div>", pos)
        if next_close == -1:
            return -1
        if next_open != -1 and next_open < next_close:
            depth += 1
            pos = next_open + 4
        else:
            depth -= 1
            pos = next_close + 6
            if depth == 0:
                return pos
    return -1


def dedupe_doc_root(doc_root: str) -> tuple[int, int]:
    index_html_path = os.path.join(doc_root, "index.html")
    doc_js_path = os.path.join(doc_root, "js", "doc.js")
    if not (os.path.isfile(index_html_path) and os.path.isfile(doc_js_path)):
        return (0, 0)

    with open(doc_js_path, "r", encoding="utf-8") as f:
        doc_js = f.read()

    with open(index_html_path, "r", encoding="utf-8") as f:
        index_html = f.read()

    sidebar_inner = None
    s_idx = index_html.find(TYPES_LIST_START)
    if s_idx != -1:
        e_idx = find_matching_div_end(index_html, s_idx)
        if e_idx != -1:
            inner = index_html[s_idx + len(TYPES_LIST_START) : e_idx - len("</div>")].strip()
            if inner.startswith("<ul"):
                sidebar_inner = inner

    if sidebar_inner is None and HYDRATION_MARKER not in doc_js:
        return (0, 0)

    if sidebar_inner is not None and HYDRATION_MARKER not in doc_js:
        # Remove any initial `current` / `open` classes on index.html's root sidebar
        clean_sidebar = re.sub(
            r'(<li\s+class=")([^"]*)"',
            lambda m: m.group(1)
            + " ".join(c for c in m.group(2).split() if c not in ("current", "open"))
            + '"',
            sidebar_inner,
        )
        # Strip MethodBinds entries if present in legacy pre-rendered root trees
        clean_sidebar = strip_nested_li_by_prefix(clean_sidebar, "godot::methodbinds")
        hydration_js = (
            f"{HYDRATION_MARKER}\n"
            f"window.__lapisSidebarHtml = {json.dumps(clean_sidebar)};\n"
            "document.addEventListener('DOMContentLoaded', function() {\n"
            "  var tl = document.querySelector('.types-list');\n"
            "  if (!tl || tl.firstElementChild || !window.__lapisSidebarHtml) return;\n"
            "  var bp = (window.CrystalDocs && CrystalDocs.base_path) ? CrystalDocs.base_path : '';\n"
            "  var html = bp ? window.__lapisSidebarHtml.replace(/href=\"/g, 'href=\"' + bp) : window.__lapisSidebarHtml;\n"
            "  tl.innerHTML = html;\n"
            "  var curId = tl.getAttribute('data-current-id');\n"
            "  if (curId) {\n"
            "    var items = tl.querySelectorAll('li[data-id]');\n"
            "    for (var i = 0; i < items.length; i++) {\n"
            "      if (items[i].getAttribute('data-id') === curId) {\n"
            "        items[i].classList.add('current');\n"
            "        var p = items[i];\n"
            "        while (p && p !== tl) {\n"
            "          if (p.tagName === 'LI' && p.classList.contains('parent')) p.classList.add('open');\n"
            "          p = p.parentElement;\n"
            "        }\n"
            "        break;\n"
            "      }\n"
            "    }\n"
            "  }\n"
            "});\n"
        )
        doc_js = hydration_js + doc_js
        with open(doc_js_path, "w", encoding="utf-8", newline="\n") as f:
            f.write(doc_js)

    files_patched = 0
    bytes_saved = 0

    for cur_root, dirs, files in os.walk(doc_root):
        # Do not cross into nested version doc roots that have their own `js/doc.js`
        if cur_root != doc_root and os.path.isfile(os.path.join(cur_root, "js", "doc.js")):
            dirs[:] = []
            continue
        dirs[:] = [d for d in dirs if d != ".git"]
        for fn in files:
            if not fn.endswith(".html"):
                continue
            fp = os.path.join(cur_root, fn)
            try:
                with open(fp, "r", encoding="utf-8") as f:
                    txt = f.read()
            except Exception:
                continue
            idx = txt.find(TYPES_LIST_START)
            if idx == -1:
                continue
            end_idx = find_matching_div_end(txt, idx)
            if end_idx == -1:
                continue
            block = txt[idx:end_idx]
            m = CURRENT_LI_RE.search(block)
            cur_attr = f' data-current-id="{m.group(1)}"' if m else ""
            replacement = f'<div class="types-list"{cur_attr}></div>'
            new_txt = txt[:idx] + replacement + txt[end_idx:]
            if len(new_txt) < len(txt):
                with open(fp, "w", encoding="utf-8", newline="\n") as f:
                    f.write(new_txt)
                files_patched += 1
                bytes_saved += len(txt) - len(new_txt)

    return (files_patched, bytes_saved)


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: dedupe_crystal_docs_sidebar.py <docs_or_gh_pages_dir>", file=sys.stderr)
        return 1
    target = os.path.abspath(sys.argv[1])
    if not os.path.isdir(target):
        return 0

    total_files = 0
    total_saved = 0
    # Dedupe target itself and any immediate version subdirectories (`_gh_pages/<ver>`)
    candidates = [target]
    for entry in sorted(os.listdir(target)):
        sub = os.path.join(target, entry)
        if os.path.isdir(sub) and entry != ".git" and os.path.isfile(os.path.join(sub, "js", "doc.js")):
            candidates.append(sub)

    for cand in candidates:
        fp, saved = dedupe_doc_root(cand)
        total_files += fp
        total_saved += saved

    mb_saved = total_saved / (1024.0 * 1024.0)
    print(f"[DocsDedupe] Deduplicated sidebar across {total_files} HTML files in {target} (saved {mb_saved:.1f} MB)!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
