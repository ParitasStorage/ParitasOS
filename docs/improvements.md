# Areas for improvement: the OS image

A running list of things noticed during development that should be improved
later, for the Paritas OS image: its build, hardware support, booting,
releases and the USB stick tool. Each entry says what was seen and why it
matters. Remove an entry when it is done (the commit that does it should say
so). The runtime's own list (the parity engine, the server, the web
interface, system settings) is in
[Paritas](https://github.com/ParitasStorage/Paritas/blob/main/docs/improvements.md).

## Priorities

Read through and ranked again 2026-12-23, with the other two lists. The repositories become
public with **0.9.9**, the beta of 1.0.0 and the first version others run; the
versions before it are private test releases. So what cannot be put right once 0.9.9 is
out comes first: every later update starts from it.

What is worked on in which order is in [the roadmap](roadmap.md). Of this list, **before 0.9.9**:

1. By the maintainer: *The release key lives on the dev VM* (with an offline backup
   made, delete that copy: a key lost means no update can ever be signed again, and
   one leaked means anyone's can), and *The organisation does not require two-factor
   authentication*.
2. *Two sticks written from one image file are alike* and *The IPv4 link-local address changes at
   every boot* (both: a stick with an identity of its own), as testers will write sticks with other
   programs, and what a stick is known by should not change later.
3. *A misbehaving USB bridge cannot be given a quirk*: kernel options kept on the stick, the first
   thing asked of someone whose hardware does not work.

**On the day**, in this order: a scan of the whole history of each
repository for personal information; make them public; turn on what only
public ones have (*Releases can be protected only once the repositories are
public*); the branding GitHub takes only then: each repository's social
preview (its `social.png`, uploaded in *Settings › General*), and the
organisation's page (`brand/org-profile.md`, as `profile/README.md` of a
public repository named `.github`); the live demo, which the README links to (*Settings ›
Pages*, source *GitHub Actions*, then run the *Demo* workflow); a release candidate installed the way a
user would, from the installer's list and then the web page's, over the internet (*Releases
cannot be read while the repository is private*); then 0.9.9, marked as a pre-release.

## OS image and USB stick

- **The static demo and the films are made by hand** (added 2026-12-23): `demo/index.html` and
  `docs/wiki/images/` are made again when someone thinks of it; `tools/demo/test.mjs` says that the
  demo is out of date, but no workflow runs it. The *Demo* workflow, which puts it on GitHub
  Pages, could make it too: then it need not be kept in the repository at all.
- **Two sticks written from one image file are alike.** Which drive with
  Paritas on it the system comes from is told by its volume ID (2026-12-23;
  before, the first found was taken, and a board started an older system from
  a drive left plugged in). Sticks made by Paritas Installer or `paritas-usb`
  have one of their own, but those written with Rufus, Etcher or `dd` have
  the image's. It could be made anew when the partition first grows.
- **A stick cannot be rewritten from Paritas itself.** The image has no
  `sfdisk` (Debian's `fdisk` package) or `paritas-usb`, though the system
  runs from RAM and could rewrite its own stick (as done by hand for the
  test board on 2026-12-17, with both copied in): a way to move to a
  larger or new stick, or to fix the partition of one written from the
  image file, without a second computer.

- **The stick grows by rewriting its filesystem** (done 2026-12-21: a
  stick written from the image grows to fill itself at its first start).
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
    are ncdu, tmux, GNU ddrescue, TestDisk, fio and nvme-cli. restic or
    BorgBackup would need a page of their own to be of use to most.
  - Large ones: every package takes room three times on the stick,
    installed or not (Tailscale about 30 MB each). They should be files of the release
    downloaded when wanted, and fetched for the new version before an
    update.
  - Programs using a library a removed package had go on with the old one
    until they end.
- **Wi-Fi cannot be used.** The image has Wi-Fi drivers and firmware
  (Realtek RTL8852BE and others) and the regulatory database, but nothing
  to join a network: no wpa_supplicant or iwd, no country setting, and no
  page for it. A Wi-Fi panel on Settings › Network would make boards
  without a wired link usable.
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
- **A misbehaving USB bridge cannot be given a quirk.** The kernel keeps
  known-bad bridges off `uas`; for one it does not know (resets under
  load, disks dropping), the fix is a kernel parameter
  (`usb-storage.quirks=VID:PID:u`), but the boot menu's kernel line is
  fixed and the stick has no setting for extra parameters (graphics that stay black, or an IOMMU
  to be turned on, need them too). A file in `config/`, read by the boot menu, would do; not for the
  menu's last entry, which should start whatever is in it.
- **All firmware is copied to RAM.** The system runs from RAM, so the
  graphics firmware for GPUs a server does not have still takes memory
  (adding the Intel, AMD and NVIDIA graphics firmware grew the system
  from 236 to 320 MB; 166 MB of files of the image's 921). The initrd no
  longer has the graphics drivers (2026-12-21: 103 MB down to 58).
  Loading the root file system from the stick instead of RAM, or
  firmware on demand, would spare small boards.
- **The IPv4 link-local address changes at every boot.** networkd picks
  it from the machine ID, which is made new at each boot (the system runs
  fresh from RAM), so the 169.254.x.x address differs each time (seen on
  the ZimaBoard). Keeping the machine ID on the stick, or setting
  `IPv4LLStartAddress=` from the MAC address, would keep it stable.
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
- **Releases cannot be read while the repository is private.** The
  first, v0.1.0-rc.1, is published (a pre-release, built and signed by
  the release workflow), but the updater reads GitHub's release list
  without a token, which a private repository refuses: until it is
  public, updates are installed from a zip.
- **Docker and QEMU are in every image.** Docker, containerd and Compose
  add about 80 MB to the system, and QEMU with its firmware about 30 more,
  copied into RAM at boot and kept three times on the stick (running, new,
  previous), whether they are used or not. Making them add-ons, as the
  optional packages are, would spare small boards and sticks. Their
  versions are Debian's, and change only with an OS update.
- **The release key lives on the dev VM.** It was made there
  (`~/.paritas-release/paritas.key`, without a password). The release
  workflow signs with its own copy, the `release` environment's secret
  (v0.1.0-rc.1 was signed so), so the VM's is no longer needed: it should
  go once an offline backup is kept.
- **Releases can be protected only once the repositories are public**
  (added 2026-12-21). The organisation is on GitHub's Free plan, where
  environment secrets, required reviewers and tag rulesets work in public
  repositories only: until then a run tries the build, and signing is
  done by hand. GitHub Team would allow the whole run while private.
- **The organisation does not require two-factor authentication**
  (added 2026-12-21). Whoever can push a `v*` tag or change the workflow
  is one approval from a signed release: require 2FA for members
  (Settings › Authentication security) before 0.9.9.
- **The release workflow's builds are not reproducible.** It ran for
  v0.1.0-rc.1 (the deploy key, the `release` environment and publishing
  with the workflow's token worked; the environment has no required
  reviewer yet). Its builds are not reproducible: the container image and Debian's mirror are not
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