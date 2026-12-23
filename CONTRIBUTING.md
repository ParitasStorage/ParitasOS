# Contributing to Paritas

Thank you. The most useful thing right now is **trying Paritas on your hardware** and telling how
it went, good or bad: see *Beta Testers Wanted* in the [README](README.md#beta-testers-wanted). Only
use disks whose files you have elsewhere.

There are three repositories, and issues for all of them are kept here:

| Change | Where |
| --- | --- |
| The image, its packages and drivers, starting up, releases, the user guide | ParitasOS (this one) |
| The array, shares, the web page, the `paritas` command | [Paritas](https://github.com/ParitasStorage/Paritas/blob/main/CONTRIBUTING.md) |
| The program that writes the USB drive | [Paritas-Installer](https://github.com/ParitasStorage/Paritas-Installer/blob/main/CONTRIBUTING.md) |

## Before you write code

Open an issue first for anything larger than a fix, so that nobody works in vain. The
[roadmap](https://github.com/ParitasStorage/ParitasOS/blob/main/docs/roadmap.md) says what comes
when, and [docs/improvements.md](docs/improvements.md) what is left to do, with the reasons.

A bug that can lose files goes before everything else. If you found one, please
[report it](https://github.com/ParitasStorage/ParitasOS/issues/new/choose) even without a fix. A
weakness in security goes to the private form in [SECURITY.md](SECURITY.md), not into an issue.

## Building and testing

You need Debian 13 on x86-64 (a virtual machine will do) and root on it. [docs/os.md](docs/os.md)
has the details; in short:

```sh
git clone --recurse-submodules https://github.com/ParitasStorage/ParitasOS && cd ParitasOS
(cd runtime && cargo build --release)
sudo os/build.sh                              # the image, in out/
sudo os/test/boot-test.sh out/paritas-*.img   # starts it in QEMU and tries everything
```

The user guide is in `docs/wiki/`; `python3 tools/wiki/wiki.py` checks its links.

## A pull request

- One thing at a time, with a test for it. What touches the disks is tested on real or virtual
  disks, not only read through.
- Say in it what you ran, and what you could not try.
- No personal information in files, logs, pictures or commit messages: addresses, names of
  machines, serial numbers. Commit with an e-mail address you want to be public, such as GitHub's
  `noreply` one.
- [AGENTS.md](AGENTS.md) has the rules in full: which documents go with which change, and how the
  code is laid out. They hold for people and for AI tools alike. If a tool wrote part of your
  change, say so, and be sure that you understand it: you answer for it.

Your contribution is under the project's license, [GPL-3.0](LICENSE).
