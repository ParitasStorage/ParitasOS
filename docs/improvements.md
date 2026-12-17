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

1. *The release key lives on the dev VM.* Back it up and keep it off the
   desktop (offline, or CI's secrets) before it signs anything public: a
   key lost means no update can ever be signed again, and one leaked
   means anyone's can.
2. *A new version that hangs is not restarted.* Arm the hardware watchdog
   until a new version is up, so the fallback to the previous version
   works without someone at the box; with it, *The boot loader is
   replaced in place* (writing it only when it changed).
3. *Firmware is limited.* Common server NICs and HBAs must work out of
   the box.
4. *No release is published yet.* Last: publish, and make the
   repositories public (the owner's decision).

**Soon after:** *`paritas-usb` is Linux only* (most first sticks are
written on Windows), *The IPv4 link-local address changes at every boot*,
*Hardware support is checked by PCI ID only, at build time*, *The build
is not reproducible*.

**Roadmap:** *Wi-Fi cannot be used*; *UGREEN front-panel LEDs, fans and
bay numbers*; *No legacy BIOS boot, no arm64*.

## OS image and USB stick

- **UGREEN front-panel LEDs, fans and bay numbers.** On the DXP models
  the disk and network LEDs are driven over SMBus (I2C address 0x3a on the
  Intel i801 bus) and the fans by an ITE IT8613E. Paritas leaves both as the
  firmware set them. Driving the LEDs from paritasd through `i2c-dev` (no
  extra kernel module, so the signed kernel is kept) would show each bay's
  state and light a failed disk's bay; reading the fans (it87) would show
  them on the Dashboard; and naming disks by bay ("bay 3") would help
  replace the right one. Needs a unit to test, as does whether the BIOS
  watchdog must be turned off.
- **Wi-Fi cannot be used.** The image has Wi-Fi drivers and firmware
  (Realtek RTL8852BE and others) and the regulatory database, but nothing
  to join a network: no wpa_supplicant or iwd, no country setting, and no
  page for it. A Wi-Fi panel on Settings › System would make boards
  without a wired link usable.
- **USB-C controllers on NVIDIA cards are not managed.** Debian's kernel
  builds neither `i2c_nvidia_gpu` nor `ucsi_ccg`, and its signed kernel
  loads only Debian's modules, so the USB-C port of a GTX 16xx/RTX 20xx
  card works as USB but reports no roles or power. Only a kernel of
  Paritas's own (signed with its own key) would fix this.
- **Hardware support is checked by PCI ID only, at build time.** Devices
  on USB (network adapters, SATA bridges), and the system's own report
  of devices without a driver, are not covered. A Settings › Hardware
  page listing every device with its driver (or "no driver"), and a
  warning when a device has none, would show gaps on real systems.
- **All firmware is copied to RAM.** The system runs from RAM, so the
  graphics firmware for GPUs a server does not have still takes memory
  (adding the Intel, AMD and NVIDIA graphics firmware grew the system
  from 236 to 320 MB, and the initrd, which copies GPU firmware too, from
  57 to 103 MB). Loading the root file system from the stick instead of
  RAM, keeping GPU firmware out of the initrd, or firmware on demand,
  would spare small boards.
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
- **No release is published yet.** `tools/release/publish.sh` publishes
  a signed build on GitHub, and the updater reads GitHub's release list;
  nothing is published, and the repository is private, so the list cannot
  be read without a token. Until then, updates are installed from a zip.
- **The release key lives on the dev VM.** It was made there
  (`~/.paritas-release/paritas.key`, no password, so builds can sign by
  themselves): it should be kept offline, or in CI's secrets, with a
  backup, and the build should sign in CI rather than on a desktop.
- **The boot loader is replaced in place.** An update copies the release's
  `EFI/` files over those that differ (written beside, then renamed): a
  power cut at that moment can leave the stick unable to start. They
  change rarely; Debian's shim and GRUB updates (Secure Boot revocations)
  will. A second copy of the boot loader, or writing it only when it
  changed and with the user told, would narrow it.
- **A new version that hangs is not restarted.** A failed update falls
  back to the previous version at the next start, which happens by itself
  only if the kernel panics (`panic=30`); a system that hangs in user
  space waits for someone to restart it. A hardware watchdog (most boards
  have one), armed until the new version is up, would restart it.
- **Settings on FAT have no permissions.** Every file in `config/` is
  root-only by mount options, so no service other than root can own a file
  there. Fine for now; a service running as another user would need its own
  place.
- **Firmware is limited** to `firmware-linux-free`, Realtek's and the
  graphics firmware (Intel, AMD, NVIDIA). Common NICs and HBAs need more
  (`firmware-misc-nonfree`, `firmware-bnx2x`, `firmware-qlogic`), at some
  cost in image size.
- **Software emulation only in tests.** The dev VM has no nested
  virtualization, so the boot test runs QEMU without KVM (still under a
  minute per boot). Boot problems specific to real firmware (USB hubs,
  slow sticks, Secure Boot with enrolled keys) need the hardware tests.
