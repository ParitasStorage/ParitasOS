# Working on ParitasOS

Instructions for anyone, person or AI agent, changing this repository: the
Paritas OS image (a Debian system that boots from a USB stick and runs
from memory), its build, its boot test, the release tools and the USB
stick tool. The `paritas` program itself is the `runtime` submodule
([ParitasStorage/Paritas](https://github.com/ParitasStorage/Paritas));
when working in `runtime/`, follow `runtime/AGENTS.md` too.

## Layout

- `os/`: the image build (`build.sh`), its package list (`packages.txt`),
  the files laid over Debian (`overlay/`), the stick's default settings
  (`stick-config/`), the hardware check, and the boot test (`test/`).
- `crates/paritas-usb`: writes the OS to a USB stick.
- `tools/release/`: publishing a release (`.github/workflows/release.yml`
  builds, signs and publishes one from a version tag); `tools/deps/`: the dependency
  list.
- `demo/index.html`: the web page's demo as one file, and `docs/wiki/images/`: the
  moving pictures. Both are made from the runtime's page, by `tools/demo/` and
  `tools/pictures/`; never change one by hand, and make them again when the page
  they show changes.
- `brand/`: the logos and pictures of all the project's repositories, drawn
  by `brand/make.py`; never change one by hand.
- `docs/os.md` (the OS guide), `docs/adr/`, `docs/improvements.md`.
- `runtime/`: the submodule.

## Privacy and secrets: on every commit

- **No personal information** in the repository, its history or commit
  metadata: no names, personal email addresses, local paths (home
  folders, drive letters), host names or IP addresses of anyone's
  machines or networks, serial numbers of personal hardware, passwords.
  Use placeholders in docs and tests (`example.com`, `192.0.2.x`,
  `paritas.lan`, made-up serials).
- **Commit as the project's GitHub noreply identity**, set per command or
  in the repository's config; never a personal address. The same goes
  for commits in the submodule.
- **The pre-commit hooks scan for personal information** (in this
  repository and in the submodule's git folder). Never bypass them
  (`--no-verify`) and never edit their allowlist to get a commit through:
  remove the information instead.
- Before each commit, also read the staged diff (`git diff --cached`) for
  secrets: private keys, passwords (including test passwords for real
  machines), tokens, and local or link-local addresses.
- The release signing key's **private** half never enters any repository
  or image; it is given to the build only through `PARITAS_SIGNING_KEY`.
  The public keys are in three places that change together (`docs/os.md`,
  "The release keys"). Only the maintainer makes a key
  (`tools/release/second-key.sh`), and nobody else sees it.

## Keep these up to date with every change

- **`docs/os.md`** with every change to what the image does: its
  services, settings on the stick, boot, updates, hardware.
- **`docs/improvements.md`**: add an entry for every area for improvement
  found in the image, its build, releases or the USB tool (what was seen,
  why it matters), and remove an entry when it is done. The runtime's
  items go in `runtime/docs/improvements.md`.
- **`DEPENDENCIES.md`**: run `python3 tools/deps/update-deps.py
  --packages out/packages-<version>.tsv` after building an image (the
  build writes that list), and `python3 tools/deps/update-deps.py` after
  any change to a `Cargo.toml` or `Cargo.lock` or after moving the
  `runtime` submodule; commit the result with the change. `--check` fails
  when it is stale (including a package in `os/packages.txt` missing from
  it). It is used to track vulnerabilities, so it must match what ships.
- **`os/test/boot-test.sh`**: a check for each new behaviour of the image.

## Building and testing

- On Debian 13, as root: build the runtime (`cd runtime && cargo build
  --release`), then this repository's crates (`cargo build --release`),
  then the image (`os/build.sh <version>`, with `PARITAS_SIGNING_KEY` set
  to sign it), then boot-test it (`os/test/boot-test.sh
  out/paritas-<version>.img`). Every check must pass.
- `cargo fmt --all`, `cargo clippy --all-targets -- -D warnings` and
  `cargo test` must pass here and in `runtime/`, on Linux.

## Safety when testing

- Never run destructive tests (formatting, `wipefs`, writing images) on a
  machine's system disk or on the boot stick of a test machine running
  Paritas; use disks set aside for tests, and look at what a device is
  before writing to it.
- Never mount a running array's member disks directly.
- On test hardware, do not resize the boot stick's partition, and do not
  load kernel modules (filesystems such as ntfs3 or exfat, drivers)
  without asking the maintainer first.
- Power cuts, unplugging USB devices and stress tests on the test
  hardware are fine.

## Commits, pushes and releases

- Commit and push **only when asked**. Before pushing, check the authors
  and committers of every commit to be pushed
  (`git log --format='%h %ae | %ce | %s' origin/main..main`), in this
  repository and the submodule, and scan their diff for personal
  information again.
- Commit a runtime change in `runtime/` first (and push it there before
  this repository, when asked to push), then move the submodule to it
  here and commit that.
- Never publish a release, run `tools/release/publish.sh`, or create tags
  or GitHub releases without the maintainer asking.
