#!/usr/bin/env python3
"""Writes DEPENDENCIES.md: everything the Paritas OS image is built from,
for tracking vulnerabilities (Debian security advisories name source
packages and versions; RustSec names crates).

    python3 tools/deps/update-deps.py [--packages out/packages-<version>.tsv]
    python3 tools/deps/update-deps.py --check

--packages takes the package list an image build writes (os/build.sh) and
puts it in; without it, the Debian list already in DEPENDENCIES.md is kept.
Run it after building an image whose packages changed (os/packages.txt, or
a new build picking up Debian's updates), after any change to a Cargo.toml
or Cargo.lock, and after moving the runtime submodule; commit the result
with the change. --check fails if the Rust part or the runtime's commit is
out of date, or a package in os/packages.txt is missing from the list.

The runtime's own crates are listed in runtime/DEPENDENCIES.md (this uses
its generator for the crates here).
"""
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(ROOT, "runtime", "tools", "deps"))
cargo_deps = __import__("update-deps")

START = "<!-- debian packages: start -->"
END = "<!-- debian packages: end -->"

HEADER = """# Dependencies

Everything the Paritas OS image is built from, for tracking
vulnerabilities: check the packages and versions below against Debian's
security tracker (<https://security-tracker.debian.org/>, by source
package) and the crates against [RustSec](https://rustsec.org/).

**Generated** by `tools/deps/update-deps.py`: do not edit by hand. Run it
after building an image (`--packages out/packages-<version>.tsv`), after
any change to a `Cargo.toml` or `Cargo.lock`, and after moving the
`runtime` submodule, and commit the result with the change; `--check`
fails when this file is out of date.

## The runtime

The `paritas` program (array, server, command line, web interface) is the
`runtime` submodule ([ParitasStorage/Paritas](https://github.com/ParitasStorage/Paritas)),
at commit `{commit}`. Its crates are listed in
[`runtime/DEPENDENCIES.md`](runtime/DEPENDENCIES.md); its web interface
uses no JavaScript or CSS libraries.

"""

BUILD_TOOLS = """
## Build tools (not in the image)

The image is built on Debian 13 (trixie) with `mmdebstrap`,
`squashfs-tools`, `dosfstools`, `mtools`, `fdisk` and `zip`, and signed
with `minisign`; the programs with Rust (`rustup`, the toolchain named by
`rust-version` in each `Cargo.toml` or newer). The boot test runs QEMU
with OVMF. None of these is in the image.
"""


def runtime_commit():
    return subprocess.run(
        ["git", "-C", os.path.join(ROOT, "runtime"), "rev-parse", "HEAD"],
        check=True,
        capture_output=True,
        encoding="utf-8",
    ).stdout.strip()


def suite():
    with open(os.path.join(ROOT, "os", "build.sh"), encoding="utf-8") as f:
        m = re.search(r"^suite=(\S+)", f.read(), re.M)
    return m.group(1) if m else "?"


def wanted():
    """The packages os/packages.txt asks for."""
    out = []
    with open(os.path.join(ROOT, "os", "packages.txt"), encoding="utf-8") as f:
        for line in f:
            line = line.split("#", 1)[0].strip()
            if line:
                out.extend(line.split())
    return out


def debian_section(tsv):
    rows = []
    with open(tsv, encoding="utf-8") as f:
        for line in f:
            parts = line.rstrip("\n").split("\t")
            if len(parts) == 4:
                rows.append(parts)
    asked = set(wanted())
    version = os.path.basename(tsv)[len("packages-") : -len(".tsv")]
    sources = sorted({(r[2], r[3]) for r in rows})
    out = [
        START,
        f"## Debian packages ({suite()}, main and non-free-firmware)",
        "",
        f"From the image built as {version}: {len(rows)} packages from",
        f"{len(sources)} source packages. **Asked for** marks those named in",
        "`os/packages.txt`; the rest come with them. Debian's advisories name",
        "the source package.",
        "",
        "| Package | Version | Source | Source version | Asked for |",
        "|---|---|---|---|---|",
    ]
    for pkg, ver, src, srcver in rows:
        out.append(f"| {pkg} | {ver} | {src} | {srcver} | {'yes' if pkg in asked else ''} |")
    out.append(END)
    return "\n".join(out) + "\n"


def other_section():
    """Optional packages that are not Debian's: os/packages/*.conf with a url."""
    folder = os.path.join(ROOT, "os", "packages")
    rows = []
    for name in sorted(os.listdir(folder)):
        if not name.endswith(".conf"):
            continue
        with open(os.path.join(folder, name), encoding="utf-8") as f:
            lines = [l.strip() for l in f if "=" in l and not l.startswith("#")]
        conf = dict(l.split("=", 1) for l in lines)
        if conf.get("url"):
            rows.append(f"| {name[:-5]} | {conf['version']} | <{conf['url']}> | `{conf['sha256']}` | <{conf['advisories']}> |")
    return "\n".join(
        [
            "## Optional packages that are not Debian's",
            "",
            "Named in `os/packages/`, fetched by the image's build and used only with",
            "the SHA-256 below. Debian's advisories do not cover them.",
            "",
            "| Package | Version | From | SHA-256 | Advisories |",
            "|---|---|---|---|---|",
            *rows,
            "",
        ]
    )


def kept_debian(old):
    if START in old and END in old:
        return old[old.index(START) : old.index(END) + len(END)] + "\n"
    return START + "\n## Debian packages\n\nNot listed yet: build an image and run with `--packages`.\n" + END + "\n"


def generate(old, tsv):
    debian = debian_section(tsv) if tsv else kept_debian(old)
    return (
        HEADER.replace("{commit}", runtime_commit())
        + cargo_deps.cargo_section(ROOT)
        + "\n"
        + debian
        + "\n"
        + other_section()
        + BUILD_TOOLS
    )


def main():
    args = sys.argv[1:]
    tsv = None
    if "--packages" in args:
        tsv = args[args.index("--packages") + 1]
    path = os.path.join(ROOT, "DEPENDENCIES.md")
    try:
        with open(path, encoding="utf-8") as f:
            old = f.read().replace("\r\n", "\n")
    except FileNotFoundError:
        old = ""
    text = generate(old, tsv)
    if "--check" in args:
        problems = []
        if old != text:
            problems.append("the Rust crates or the runtime's commit changed")
        listed = set(re.findall(r"^\| (\S+) \| ", kept_debian(old), re.M))
        missing = [p for p in wanted() if p not in listed]
        if missing:
            problems.append("not in the Debian list (build an image): " + ", ".join(missing))
        if problems:
            print("DEPENDENCIES.md is out of date: " + "; ".join(problems), file=sys.stderr)
            print("run tools/deps/update-deps.py", file=sys.stderr)
            sys.exit(1)
        print("DEPENDENCIES.md is up to date")
        return
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print(f"wrote {path}")


if __name__ == "__main__":
    main()
