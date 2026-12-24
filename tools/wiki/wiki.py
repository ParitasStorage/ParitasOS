#!/usr/bin/env python3
"""The wiki's pages (docs/wiki/), checked, and made ready for GitHub's wiki.

    python tools/wiki/wiki.py             check: every link leads somewhere,
                                          every page is in the sidebar, and
                                          every picture is there and used
    python tools/wiki/wiki.py export DIR  write them to DIR as the wiki wants
                                          them (links without ".md"), with
                                          their pictures

GitHub keeps a wiki in a repository of its own, ParitasOS.wiki.git, which is
there once the repository is public and its first page was made on the web.
Until then the pages are only staged here. docs/wiki/README.md says how they
are published.
"""

import re
import shutil
import sys
from pathlib import Path

WIKI = Path(__file__).resolve().parents[2] / "docs" / "wiki"
LINK = re.compile(r"(\[[^\]]*\]\()([^)#\s]+)(#[^)]*)?(\))")


def pages():
    # README.md is for this folder, not for the wiki.
    return {
        p.name: p.read_text(encoding="utf-8")
        for p in sorted(WIKI.glob("*.md"))
        if p.name != "README.md"
    }


def check(all_pages):
    wrong = []
    linked = set()
    # The README of the repository shows one of them.
    readme = (WIKI.parents[1] / "README.md").read_text(encoding="utf-8")
    shown = set(re.findall(r"docs/wiki/(images/[^)\s]+)", readme))
    for name, text in all_pages.items():
        for _, target, _, _ in LINK.findall(text):
            if "://" in target:
                continue
            if target.startswith("images/"):
                shown.add(target)
                if not (WIKI / target).is_file():
                    wrong.append(f"{name}: there is no picture {target}")
                continue
            if target not in all_pages:
                wrong.append(f"{name}: {target} is not a page")
            if name == "_Sidebar.md":
                linked.add(target)
        if not name.startswith("_") and not text.startswith("# "):
            wrong.append(f"{name}: does not begin with a title")
    for name in all_pages:
        if not name.startswith("_") and name not in linked:
            wrong.append(f"{name}: is not in _Sidebar.md")
    for picture in sorted((WIKI / "images").iterdir()):
        if f"images/{picture.name}" not in shown:
            wrong.append(f"images/{picture.name}: no page shows it")
    return wrong


def for_github(text):
    def link(m):
        target = m[2] if "://" in m[2] else m[2].removesuffix(".md")
        return m[1] + target + (m[3] or "") + m[4]

    return LINK.sub(link, text)


def main():
    all_pages = pages()
    wrong = check(all_pages)
    if wrong:
        sys.exit("\n".join(wrong))
    if sys.argv[1:2] == ["export"] and len(sys.argv) == 3:
        out = Path(sys.argv[2])
        out.mkdir(parents=True, exist_ok=True)
        for name, text in all_pages.items():
            (out / name).write_text(for_github(text), encoding="utf-8", newline="\n")
        shutil.copytree(WIKI / "images", out / "images", dirs_exist_ok=True)
        print(f"{len(all_pages)} pages written to {out}")
    elif len(sys.argv) == 1:
        print(f"{len(all_pages)} pages: every link leads to one")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
