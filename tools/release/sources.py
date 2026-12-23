#!/usr/bin/env python3
"""The source code of the programs in a release's image.

    tools/release/sources.py out/sources-VERSION.tsv DIR

The image has programs under the GPL and other licenses that ask for their
source code to be given with them. os/build.sh lists the Debian source
packages the image was made from (sources-VERSION.tsv: name and version),
with those that its programs have parts of (Debian's Built-Using and
Static-Built-Using: the kernel of a signed kernel, the libraries of a Go
program). This downloads each into DIR, as Debian has it: a description
(.dsc), the original archive and Debian's changes.

Each file is checked against the SHA-256 in Debian's index, or, for a version
that Debian has replaced since, against the SHA-1 that its archive of old
versions (snapshot.debian.org) names it by. What is there already and right is
not downloaded again. Ends with an error if one is missing: a release is not
published without its sources.
"""

import hashlib
import json
import lzma
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

MIRRORS = [
    ("https://deb.debian.org/debian", "trixie"),
    ("https://deb.debian.org/debian", "trixie-updates"),
    ("https://security.debian.org/debian-security", "trixie-security"),
]
COMPONENTS = ["main", "non-free-firmware"]
SNAPSHOT = "https://snapshot.debian.org"
# A name or file name of Debian's: no path in it.
PLAIN = re.compile(r"[A-Za-z0-9][A-Za-z0-9.+~_:-]*")


def get(url, tries=4):
    """What is at `url`; asked for again if the server has a bad moment."""
    for left in reversed(range(tries)):
        try:
            with urllib.request.urlopen(url, timeout=120) as answer:
                return answer.read()
        except urllib.error.HTTPError as e:
            if e.code == 404 or not left:
                raise
        except OSError:
            if not left:
                raise
        time.sleep(5 * (tries - left))


def index():
    """Every source package Debian has now: its files, with their SHA-256."""
    found = {}
    for mirror, suite in MIRRORS:
        for component in COMPONENTS:
            url = f"{mirror}/dists/{suite}/{component}/source/Sources.xz"
            text = lzma.decompress(get(url)).decode()
            for entry in text.split("\n\n"):
                field = lambda name: re.search(rf"^{name}: (.*)$", entry, re.M)
                sums = re.search(r"^Checksums-Sha256: *\n((?: .*(?:\n|$))+)", entry, re.M)
                if not (field("Package") and field("Version") and sums):
                    continue
                files = [line.split() for line in sums[1].strip().split("\n")]
                found[field("Package")[1], field("Version")[1]] = [
                    (name, "sha256", digest, f"{mirror}/{field('Directory')[1]}/{name}")
                    for digest, _, name in files
                ]
    return found


def old(name, version):
    """The same from Debian's archive of old versions."""
    where = f"{SNAPSHOT}/mr/package/{name}/{urllib.parse.quote(version)}/srcfiles?fileinfo=1"
    answer = json.loads(get(where))
    return [
        (info[0]["name"], "sha1", digest, f"{SNAPSHOT}/file/{digest}")
        for digest, info in answer["fileinfo"].items()
        if info
    ]


def fetch(folder, file):
    name, kind, digest, url = file
    if not PLAIN.fullmatch(name):
        raise ValueError(f"{name!r} is not a file's name")
    path = folder / name
    right = lambda data: hashlib.new(kind, data).hexdigest() == digest
    if path.exists() and right(path.read_bytes()):
        return path.stat().st_size
    data = get(url)
    if not right(data):
        raise ValueError(f"{url} is not the file expected")
    path.write_bytes(data)
    return len(data)


def package(folder, known, name, version):
    if not PLAIN.fullmatch(name) or not PLAIN.fullmatch(version):
        raise ValueError(f"{name!r} {version!r} is not a package")
    files = known.get((name, version)) or old(name, version)
    if not any(f[0].endswith(".dsc") for f in files):
        raise ValueError("no description (.dsc) of it")
    return sum(fetch(folder, f) for f in files)


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    wanted = sorted({tuple(l.split("\t")) for l in Path(sys.argv[1]).read_text().splitlines()})
    folder = Path(sys.argv[2])
    folder.mkdir(parents=True, exist_ok=True)
    known = index()
    archived = [w for w in wanted if w not in known]
    print(f"{len(wanted)} source packages, {len(archived)} from the archive of old versions")
    total, failed = 0, []
    # A few at a time; the archive of old versions asks to be gentle with it.
    with ThreadPoolExecutor(4) as pool:
        jobs = {w: pool.submit(package, folder, known, *w) for w in wanted}
        for (name, version), job in jobs.items():
            try:
                total += job.result()
            except (OSError, ValueError, KeyError) as e:
                failed.append(f"{name} {version}: {e}")
    for why in failed:
        print(f"MISSING {why}", file=sys.stderr)
    print(f"{total / 1e6:.0f} MB in {folder}")
    sys.exit(bool(failed))


main()
