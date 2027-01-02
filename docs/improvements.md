# Areas for improvement: the OS image

A running list of things noticed during development that should be improved
later, for the Paritas OS image: its build, hardware support, booting,
releases and the USB stick tool. Each entry says what was seen and why it
matters. Remove an entry when it is done (the commit that does it should say
so). The runtime's own list (the parity engine, the server, the web
interface, system settings) is in
[Paritas](https://github.com/ParitasStorage/Paritas/blob/main/docs/improvements.md).

## Priorities

Read through and ranked again 2026-12-23, with the other two lists. **0.9.9**, the beta of 1.0.0 and
the first version meant for others, is out since 2026-12-25, and 0.9.13 with its corrections since
2026-12-30. Every later update starts from it, so a
change to a format, a name or a default has to take along the servers that run it.

What is worked on in which order is in [the roadmap](roadmap.md). Of this list, **for 1.0.0**:

1. What the beta's testers find in the image, the boot drive or a release.
2. *The build is not reproducible*, with *The release workflow's builds are not reproducible*, so that
   others can check a release.

## OS image and USB stick

- **The static demo and the films are made by hand** (added 2026-12-23): `demo/index.html` and
  `docs/wiki/images/` are made again when someone thinks of it; `tools/demo/test.mjs` says that the
  demo is out of date, but no workflow runs it. The *Demo* workflow, which puts it on GitHub
  Pages, could make it too: then it need not be kept in the repository at all.
- **A copy of the stick is as old as the day it was made** (2026-12-25). *Settings › Boot Disk* makes
  another drive a copy of the one in use, while the server runs. What is changed after that is on the one in
  use only: a second drive could be left in, and be kept up to date, so that the server starts
  from it when the first fails. Two with the same name are told apart by the boot loader only as far as
  the firmware says which one it started, so that has to be made certain first.
- **The stick grows by rewriting its filesystem**, at the first start of one written from the image.
  The files are copied to memory and back, not resized in place, so a
  power cut in those seconds leaves a stick to write again; on a first
  start there is nothing to lose, but a stick grown later with
  `config/grow-stick` has its settings at stake (backed up on the array).
  Tried in QEMU (the boot test, a stick 2 GiB larger than the image); not
  yet on a stick written with Rufus or Etcher on real hardware.

- **UGREEN front-panel LEDs, fans and bay numbers.** On the DXP models
  the disk and network LEDs are driven over SMBus (I2C address 0x3a on the
  Intel i801 bus) and the fans by an ITE IT8613E. Paritas leaves both as the
  firmware set them. Driving the LEDs from paritasd through `i2c-dev` (no
  extra kernel module, so the signed kernel is kept) would show each bay's
  state and light a failed disk's bay; reading the fans (it87) would show
  them on the Dashboard; and naming disks by bay ("bay 3") would help
  replace the right one. Needs a unit to test, as does whether the BIOS
  watchdog must be turned off.
- **Packages are a first version** (added 2026-12-21, with `iperf3`). Each
  is a small image of files under `/usr`, inside the release. Not yet:
  - Services and settings in general: a package's units are left out, and
    nothing keeps its settings on the stick. Tailscale (added 2026-12-23)
    has both, but as a part of Paritas of its own: a unit in the image, and
    `tailscale.rs` in the runtime.
  - Tailscale's updates come with a release of Paritas only, also those that
    close a hole: `os/packages/tailscale.conf` fixes its version. Watch its
    security bulletins, and release for one that matters.
  - Tools for other jobs (a list to grow): asked for and added 2026-12-23
    are ncdu, tmux, GNU ddrescue, TestDisk, fio and nvme-cli. (restic is one too, for Mirror Backup.)
  - Large ones: every package takes room three times on the stick,
    installed or not (Tailscale about 30 MB each). They should be files of the release
    downloaded when wanted, and fetched for the new version before an
    update.
  - Programs using a library a removed package had go on with the old one
    until they end.
- **Wi-Fi is a first version** (2027-01-01: `paritas wifi`, *Settings › Network*). Tried with radios that the kernel makes up, not with a real adapter yet.
  Left: One network only, and no fixed address of its own on it. No networks with a login of one's own (WPA2-Enterprise) and no WEP. Virtual
  machines cannot have addresses of their own over it, as an access point takes one for each device; those on the private network work. The
  firmware of the four makers adds about 90 MB to the image, after what nothing can load is left out (`os/firmware-unused.sh`).
- **A release uploaded on the web page is held in memory** until it is on the stick, and has to fit with 64 MiB to spare: a server with 3 GB has about 720 MiB free
  for the 644 MiB of today's. When it does not fit, it is refused before it is sent. It could go to the stick at once instead, where there is room for it.
- **The network PARITAS is a first version** (2027-01-01: a new server without a cable opens it to be set up, `hotspot.rs`). Tried with radios that the kernel
  makes up, not with a real adapter and phone yet. Left: it is open, as nobody could be told a password: who sets up a `PARITAS` of their own nearby could ask for
  the home's password in its place. It is there for a server that was never set up only: one that was, and has lost its cable or its Wi-Fi, needs a screen
  and a keyboard. An adapter that cannot be a network (some USB ones) leaves the cable, or a screen.
- **USB-C controllers on NVIDIA cards are not managed.** Debian's kernel
  builds neither `i2c_nvidia_gpu` nor `ucsi_ccg`, and its signed kernel
  loads only Debian's modules, so the USB-C port of a GTX 16xx/RTX 20xx
  card works as USB but reports no roles or power. Only a kernel of
  Paritas's own (signed with its own key) would fix this.
- **Hardware support is checked at build time, for listed IDs.** PCI
  devices and USB disk bridges (since 2026-12-20) are; USB network
  adapters are not. The Hardware pages (PCI and USB devices, each with
  its driver or "none") show gaps on a real system, but nothing warns of
  a device left without a driver. The USB disk bridges are listed by ID
  from the kernel's tables and vendors' data. Tried: QEMU's `uas` disk,
  and a Seagate Backup Plus portable drive (`uas`, 5 Gbit/s) on a
  ZimaBoard, as parity, then the cache; it once dropped off a
  bus-powered hub under writes and needed replugging. Enclosures with
  JMicron, ASMedia and Realtek bridges are not yet tried.
- **All firmware is copied to RAM.** The system runs from RAM, so the
  graphics firmware for GPUs a server does not have still takes memory
  (adding the Intel, AMD and NVIDIA graphics firmware grew the system
  from 236 to 320 MB; 166 MB of files of the image's 921). The initrd no
  longer has the graphics drivers (2026-12-21: 103 MB down to 58).
  Loading the root file system from the stick instead of RAM, or
  firmware on demand, would spare small boards.
- **Edge and Chrome refuse `paritas.local` with only an IPv6 link-local
  address.** Cabled straight to a computer whose port has a fixed IPv4
  address (not 169.254.x.x), the server is reachable only by its IPv6
  link-local address, which browsers will not open by name or literal. A
  DHCP server on the server for such direct links (as some appliances
  offer), or announcing the IPv4 link-local address over mDNS only, would
  help.
- **A stick is updated in place on Linux only.** Paritas Installer makes
  new sticks on every system, but replacing the system on one while keeping
  its settings, for a server that no longer starts, is only in
  `paritas-usb update`. A recovery drive covers most of that need.
- **The boot test's machine froze twice while its kernel started** (seen
  2026-12-22), both times at the fifth start, before init, with one emulated
  processor no longer woken by its timer; the runs between and after passed.
  Not explained. The test machine was emulated in software then; with KVM, since, it was not
  seen again. Ruled out: chance alone in the kernel and emulator, as 300
  starts of the kernel and 60 of the whole stick, with the same hardware,
  had none. The test now saves what the processors and timers do when a
  start fails. Not seen on real hardware.
- **The build is not reproducible.** Package versions and file times
  depend on the day it runs. Pinning a Debian snapshot and setting
  `SOURCE_DATE_EPOCH` would make the same commit produce the same image.
- **No legacy BIOS boot, no arm64.** Only UEFI x86-64 boots. Older servers
  without UEFI need a BIOS boot loader (GRUB's `i386-pc` or syslinux) on
  the stick; arm64 boards need their own build.
- **Docker and QEMU are in every image.** Docker, containerd and Compose
  add about 80 MB to the system, and QEMU with its firmware about 30 more,
  copied into RAM at boot and kept three times on the stick (running, new,
  previous), whether they are used or not. Making them add-ons, as the
  optional packages are, would spare small boards and sticks. Their
  versions are Debian's, and change only with an OS update.
- **The updater reads only minisign's oldest kind of signature** (seen 2026-12-25), made with an Ed25519 key and `-l`.
  minisign means to stop supporting it one day, and since its version 2 makes keys of another kind
  unless told `-E`. The release workflow has version 0.11 from Ubuntu 24.04. The updater should learn the
  prehashed kind (BLAKE2b) long before it is needed: servers have to know it before a release can use it.
- **`paritas-usb` checks no signature** (seen 2026-12-25). It writes any zip that looks like a release. The updater and Paritas
  Installer do check.
- **The files of a published release can be changed.** A release waits for a maintainer's approval (the
  `release` environment), a `v*` tag cannot be moved or deleted, and the organisation requires two-factor
  authentication (2026-12-24). Not used: GitHub's immutable releases, which would also keep the files of
  a release as they were. The updater would refuse a changed one, as its signature would not match.
- **The deploy key for the runtime is still there** (seen 2026-12-25). The release workflow reads the runtime
  with it, as when that repository was private. It is public now, so the two lines in `release.yml` that name
  `RUNTIME_DEPLOY_KEY` can go, then the secret, then the key it belongs to.
- **The release workflow's builds are not reproducible.** The container image and Debian's mirror are not
  pinned, so the same tag built twice can differ (a snapshot mirror and
  an image digest would fix it). Anyone who can change the workflow
  could make it read the key; the environment's approval is what stands
  in the way. Keyless signing (Sigstore) would remove the stored key, but
  the updater would have to check those signatures.
- **The boot loader is replaced in place.** An update copies the release's
  `EFI/` files over those that differ (written beside, then renamed), and
  says so when it does, advising a fresh stick from `paritas-usb` if the
  power is not reliable: a power cut at that moment can leave the stick
  unable to start. They change rarely; Debian's shim and GRUB updates
  (Secure Boot revocations) will. A second copy of the boot loader would
  remove the risk.
- **Firmware for server cards is tried by the build only.** The firmware
  for server NICs and HBAs (Intel E810, Broadcom NetXtreme II, QLogic) is
  checked to be there, not on the hardware. And a board without a watchdog,
  or whose driver does not load, still waits for someone to restart it when
  an update hangs. (With one it works: on 2026-12-21 the test board was
  given a version whose server never came up; ten minutes later its
  watchdog had restarted it into the version before.)
- **Settings on FAT have no permissions.** Every file in `config/` is
  root-only by mount options, so no service other than root can own a file
  there. Fine for now; a service running as another user would need its own
  place.
- **The boot test's first part is the longest** (split into parts that run side
  by side on 2026-12-23, as the machine was idle for most of its 35 minutes). What is left of
  it that needs nothing of the rest, such as Docker, Tailscale and file transfers,
  could be parts too.