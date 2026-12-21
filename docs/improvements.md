# Areas for improvement: the OS image

A running list of things noticed during development that should be improved
later, for the Paritas OS image: its build, hardware support, booting,
releases and the USB stick tool. Each entry says what was seen and why it
matters. Remove an entry when it is done (the commit that does it should say
so). The runtime's own list (the parity engine, the server, the web
interface, system settings) is in
[Paritas](https://github.com/ParitasStorage/Paritas/blob/main/docs/improvements.md).

## Priorities

Reranked 2026-12-17, with the runtime's list: what cannot be put right
once a release is out comes first, as the first release is what every
later update starts from.

**Before a first release:**

1. *The release key lives on the dev VM.* Move it into the release
   workflow's secret and an offline backup before it signs anything
   public: a key lost means no update can ever be signed again, and one
   leaked means anyone's can.
2. *The watchdog and firmware are tried in QEMU only*: the watchdog of
   an update that hangs on the test board, and a server NIC or HBA that
   needs firmware, once one is at hand (the watchdog and firmware for
   common NICs and HBAs were added 2026-12-17).
3. *Releases cannot be read while the repository is private.* Last: make
   the repositories public (the owner's decision), then publish 0.1.0.

**Soon after:** *`paritas-usb` is Linux only* (most first sticks are
written on Windows), *The IPv4 link-local address changes at every boot*,
*Hardware support is checked by PCI ID only, at build time*, *The build
is not reproducible*.

**Roadmap:** *Packages cannot be installed* (a curated **Packages** page);
*Wi-Fi cannot be used*; *UGREEN front-panel LEDs, fans and
bay numbers*; *No legacy BIOS boot, no arm64*.

## OS image and USB stick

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
- **Packages cannot be installed.** The system is an image in memory:
  `apt install` works until the next restart, then is gone. Wanted: a
  **Packages** page (and `paritas package`) listing the tools Paritas
  supports, each installed, updated and removed with a click, which stay
  installed across restarts *and OS updates*, without losing their
  settings or data. The plan:
  - *A curated list*, kept in this repository: name, description, size,
    Debian packages, what to start, and where its settings and data are.
    Not all of Debian: only what was tried with each release.
  - *Each package an image of its own* (a squashfs of its files under
    `/usr`), built by the release workflow for each OS version against
    the same Debian packages, signed with the release key and checked
    before use, as releases are. `systemd-sysext` lays such images over
    `/usr` at boot and takes them off again; whether it works over
    live-boot's overlay, and with units and users a package brings, is the
    first thing to try.
  - *What is installed is a setting on the stick* (so it is in the
    settings' backups), with the images beside it, or on Docker's disk
    for large ones, as the stick is small and each takes memory.
  - *Data and settings stay outside the images*: settings in
    `config/packages/<name>/` on the stick, data in the `appdata` share.
    Removing a package asks whether to keep them.
  - *Updating the OS* fetches the images for the new version first and
    refuses, or says which packages will be missing, if one is not
    there; the previous version keeps its own, so rolling back works.
  - *First `iperf3`*, small (one program, two libraries, no data),
    installed on the page, run from the web page's Console, and still
    there after an update and a rollback in the boot test. Then one with
    a service and settings (Tailscale), which tries the rest.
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
  fixed and the stick has no setting for extra parameters.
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
- **`paritas-usb` is Linux only.** Most people write their first stick
  on Windows or macOS, where only the raw image works, through Rufus,
  Etcher or `dd`, which cannot keep settings when updating. A Windows (and
  macOS) build, ideally with a simple window, matters most here. It should
  also offer the releases published on GitHub (downloading and checking
  the chosen one), besides a zip or folder already downloaded.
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
- **Docker is in every image.** Docker, containerd and Compose add about
  80 MB to the system, which is copied into RAM at boot and kept three
  times on the stick (running, new, previous), whether Docker is used or
  not. Making it an add-on (a second squashfs, loaded only when Docker is
  on) would spare small boards and sticks. Its version is Debian's, and
  changes only with an OS update.
- **The release key lives on the dev VM.** It was made there
  (`~/.paritas-release/paritas.key`, no password, so builds can sign by
  themselves). The release workflow (`.github/workflows/release.yml`,
  added 2026-12-20) signs in GitHub Actions instead, once the key is its
  `release` environment's secret (docs/os.md, "Releasing from GitHub
  Actions"); then the copy on the VM should go, with an offline backup
  kept.
- **Releases can be protected only once the repositories are public**
  (added 2026-12-21). The organisation is on GitHub's Free plan, where
  environment secrets, required reviewers and tag rulesets work in public
  repositories only: until then a run tries the build, and signing is
  done by hand. GitHub Team would allow the whole run while private.
- **The organisation does not require two-factor authentication**
  (added 2026-12-21). Whoever can push a `v*` tag or change the workflow
  is one approval from a signed release: require 2FA for members
  (Settings › Authentication security) before the first release.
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
- **The watchdog and firmware are tried in QEMU only.** An update's first
  boot arms the hardware watchdog until the server is up (10 minutes),
  tried with QEMU's i6300esb; a board whose watchdog driver does not load,
  or one without a watchdog, still waits for someone to restart it. The
  firmware for server NICs and HBAs (Intel E810, Broadcom NetXtreme II,
  QLogic) is checked by the build only, not on the hardware.
- **Settings on FAT have no permissions.** Every file in `config/` is
  root-only by mount options, so no service other than root can own a file
  there. Fine for now; a service running as another user would need its own
  place.
- **Software emulation only in tests.** The dev VM has no nested
  virtualization, so the boot test runs QEMU without KVM (still under a
  minute per boot). Boot problems specific to real firmware (USB hubs,
  slow sticks, Secure Boot with enrolled keys) need the hardware tests.
