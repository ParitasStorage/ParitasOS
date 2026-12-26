# Security

Paritas keeps people's files, and its server is often reachable from their
whole network. Thank you for taking the time to report a weakness in it.

## Reporting a vulnerability

Please **do not open a public issue** for a security problem. Report it
privately instead, on GitHub: the repository's **Security** tab, then
**Report a vulnerability**. Only the maintainers see the report, and the
fix can be prepared with you in a private fork.

Please include, as far as you can:

- the release (`paritas --version`, or Settings › Update on the web page)
  and the hardware, if it matters;
- what an attacker needs first (a network connection to the server, a
  user's password, the web password, physical access to the stick);
- the steps to show it, and what it leads to.

Leave out anything personal from the diagnostics report or logs you
attach. Settings › Diagnostics removes serial numbers and addresses, but
check it.

## What to expect

- An answer within 7 days saying whether we can reproduce it.
- A fix in a release as soon as it can be made safely, with you told
  beforehand. Coordinated disclosure: please give us 90 days, or until a
  release with the fix is out if that is sooner, before you publish.
- Credit in the release notes and the advisory, unless you would rather
  not be named.

This is a small project without a bug bounty.

## Which versions

Only the newest release is fixed. Updates are installed from the web page
(Settings › Update) or with `paritas system update`, so please reproduce on
it when you can. Test releases (versions with a `-`, such as `0.2.0-rc.1`)
are not supported once the release they lead to is out.

## What is in scope

This repository (ParitasOS) builds the operating system image. These
belong here:

- the image and its configuration: services, their sandboxing, default
  settings, open ports, SSH, Samba and NFS settings;
- the boot stick: how settings are kept on it and restored;
- updates: the signing of releases, the updater's checks, rollback;
- the release workflow and build scripts.

The array, its server, the command line tool and the web page are in the
[runtime repository](https://github.com/ParitasStorage/Paritas), with its
own [security policy](https://github.com/ParitasStorage/Paritas/blob/main/SECURITY.md);
report there, or here if unsure.

A vulnerability in a Debian package that the image includes belongs with
[Debian's security team](https://www.debian.org/security/). Tell us as
well if Paritas ships an affected version or is configured so that it is
exposed, and we will make a release with the fixed package.

## Checking a release

Releases are signed with [minisign](https://jedisct1.github.io/minisign/).
These are the project's public keys, also in the runtime repository at
`crates/paritasd/release-key.pub`:

| ID | Public key | Signs |
| --- | --- | --- |
| `36277244B9519B1D` | `RWQdm1G5RHInNtI/2Rzq1VoGtmrdlPywdb0uHx87amgCFqLsOlVHGc6h` | every release so far |

<!-- For the second key, once a release brings it (docs/os.md, "The release keys"):
| `ID` | `PUBLIC KEY` | nothing yet: kept offline in case the first is lost or leaks. Servers know it since VERSION |
-->

```sh
minisign -Vm SHA256SUMS -P RWQdm1G5RHInNtI/2Rzq1VoGtmrdlPywdb0uHx87amgCFqLsOlVHGc6h
sha256sum -c SHA256SUMS
```

The updater refuses a release whose files do not match a signature by one of
the project's keys. Should a key be added, lost or leaked, it is said here and in the
notes of the release; [the OS guide](docs/os.md#the-release-keys) has what happens then.
