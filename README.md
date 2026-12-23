<h1>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="brand/logo-dark.svg">
    <img src="brand/logo-light.svg" alt="Paritas OS" height="64">
  </picture>
</h1>

A free, open source operating system for NAS devices, inspired by Unraid.

This repository is Paritas OS: the operating system image (a stripped-down
Debian that boots from a USB stick), `paritas-usb`, which writes it to a
stick, and the releases. The `paritas` program it runs (the parity engine,
the server, the command line and the web interface) is in
[Paritas](https://github.com/ParitasStorage/Paritas), included here as the submodule `runtime/`; clone with
`git clone --recurse-submodules`.

> *Paritas*: Latin for "equality", and a nod to the parity protection at the heart of the project.

## Getting Started

1. **Download [Paritas Installer](https://github.com/ParitasStorage/Paritas-Installer/releases)**
   for Windows, macOS or Linux. It downloads Paritas OS and writes it to a
   USB drive of 16 GB or more, which your server starts from.
2. Choose **Fresh Install**, the drive and a password, plug the drive into the server
   (64-bit Intel or AMD, with UEFI), and start from it.
3. Open `https://paritas.local` on a computer in the same network, log in
   with that password, and set the server up on its web page.

If a server's USB drive is lost or failing, choose **Recovery Drive**
instead: the new drive takes the server's settings back from the backups on
its array, by itself. The files on the array are not on the USB drive, and
are not touched.

Later versions are installed from the web page (*Settings › Update*). This
repository's own releases are what the installer and the update page
download.

## Recommendations to Minimize Data Loss Chances

Paritas is in early development: whatever you store on it, keep a copy
elsewhere. The rest makes losing data less likely, the most important first.

### For Any NAS

- **Parity is not a backup.** It covers disks that fail, and nothing else:
  not a deleted or overwritten file, ransomware, theft, fire or a mistake.
  Follow 3-2-1: three copies of what matters, on two kinds of storage, one of
  them somewhere else.
- **Try restoring** from your backup now and then. One never restored from is
  a hope.
- **Use a UPS**, and have clean power. Power cuts are what storage survives
  worst: they interrupt writes, and wear on disks. Connect its data cable too,
  so that the server can shut down before the battery is empty.
- **Do not wait to replace a disk.** Reallocated, pending or unreadable
  sectors that grow in number mean that it is failing. A cable costs less than
  a disk: errors on the link (CRC) usually come from it or its connector.
- **Keep a spare disk**, as large as your largest parity disk, so that a
  rebuild starts the same day. While a disk is missing, the next one to fail
  counts.
- **Mix the disks**: of different batches or makers, bought at different
  times, so that they do not wear out together.
- **Test a disk before you trust it**, new ones too: many that fail do so in
  their first weeks.
- **Keep disks cool and still**: hard disks below about 45 °C (113 °F), with
  air moving over them, and mounted firmly.
- **Prefer SATA, SAS or NVMe to USB** for disks that stay. USB cables,
  adapters and hubs drop out, and several disks at once with them. Avoid USB
  sticks and SMR hard disks as parity: every write to the array goes there.
- **Use ECC memory** if the board takes it. Bad memory damages files before
  any parity or checksum sees them.
- **Give each person and device only what it needs.** What a computer can
  write to, ransomware on it can encrypt. Do not open the server to the
  internet; reach it through a VPN (*Settings › Remote Access*).

### For Paritas

- **Use two parity disks** from about five data disks on, or if the disks are
  large. With two, any two disks may fail at once, or one may show an
  unreadable sector while another is being rebuilt.
- **Turn on notifications** (*Settings › Notifications*), by email or to your
  phone, and send a test. A failing disk that nobody hears of is how arrays
  are lost.
- **Leave the scheduled parity check on** (every 30 days at first) and the
  disks' extended self-tests (every 90 days): they find sectors that went bad
  in files nobody opens, while parity can still mend them. A scheduled check
  only reports. If it finds that parity disagrees with the data, look for the
  cause first (memory, a cable, a disk) and repair parity after that.
- **Remember what waits on the cache.** The cache is one disk, not protected
  by parity: new files on it have no second copy until the mover has run, and
  shares kept on the cache never do. Do not use the cache for what you cannot
  lose, or run the mover often.
- **Do not write to an array disk outside Paritas.** Mounting one for writing
  in another system changes it without its parity. Mount it read-only: each
  data disk has an ordinary filesystem (XFS, ext4 or Btrfs), readable on any
  Linux computer, so even with more disks lost than parity covers, the files
  on the others are still there.
- **Choose Btrfs for files that must not change unnoticed.** It keeps
  checksums, and refuses to hand out a damaged file. Parity knows that
  something differs, not which file is wrong.
- **Rebuild onto another disk, not the one that failed.** Use one you have
  tested, and keep the old one as it is until the rebuild is done and a parity
  check has passed: most of it can often still be read.
- **Look twice before erasing.** Where you choose a disk, the page names it by
  its model and serial number: compare them with its label.
- **Shut down from the web page**, not by the power switch. Paritas recovers
  from a power cut, and then checks what was being written; but a disk can
  lose what it said it had stored. With a UPS set up on *Settings › UPS*, it
  shuts down by itself when the power stays away.
- **Keep the settings, too.** They are on the USB stick, with backups on every
  data disk. Download one now and then (*Settings › Boot Disk*) and keep it
  elsewhere, with a note of which disk is in which place.
- **Install updates when the array is well**: all disks there, and no rebuild
  or check running. The version before is kept, and can be started again.

## Goals

- **Mixed-drive parity array**: combine disks of different sizes and add them one at a time, protected by one or two parity drives.
- **Disk health monitoring**: watch every disk continuously where possible (and periodically otherwise) for signs of failure: SMART attributes and self-tests where the disk supports them, I/O errors and timeouts seen by the array, and slow responses, with alerts before a disk fails outright.
- **Power-loss safety**: abrupt power loss should be avoided (a UPS is recommended), but when it happens the system recovers as cleanly as possible, without losing data: on-disk metadata is never left half-written, writes are tracked so only the affected parts of the array need their parity repaired, and interrupted operations resume where they left off.
- **Cache pools**: SSDs (and NVMe drives) act as a cache in front of the array, as in Unraid. A pool can hold more than one cache disk.
- **Storage tiers**: group disks into tiers by speed, for example a RAM disk as tier 1 (fastest), SSDs as tier 2 (fast) and HDDs as tier 3 (standard). By default there are two tiers: the HDD parity array, plus an optional SSD cache in front of it. A tier can run in a read-only caching mode, where it holds copies of data from slower tiers: reads are served from the copy, while writes always go to a durable tier first and the copy is refreshed afterwards. RAM tiers only ever use this mode, so losing power loses no data.
- **Shares**: user shares spanning disks, exported over SMB and NFS.
- **Containers**: first-class Docker/OCI app management from the web UI.
- **Virtual machines**: KVM/QEMU with hardware passthrough, managed from the web UI.
- **Web UI**: a built-in, mobile-friendly administration page for managing everything from the browser.
- **Unassigned disks**: built into the web UI, what Unraid's Unassigned Devices add-on provides: see every disk that is not in the array or a pool, and mount, unmount, format and share it (USB drives, spare disks, a disk with data to copy in), mount remote SMB and NFS shares, and spin disks down or detach them for hot-swapping.
- **Disk preclear (burn-in)**: built into the web UI, what Unraid's Preclear Disks add-on provides: test a new disk before it joins the array by reading it all, writing it all, and reading it back to check, comparing its SMART data before and after, so a weak disk fails on the bench rather than in the array. A disk does not need clearing to join a Paritas array (it is folded into parity as it is), so here this is purely a health check.
- **Hot-swap replacement**: replacing a failed disk from the web UI can first spin the old disk down and detach it, so it can be pulled from a hot-swap bay and the new disk put in its place without shutting down.
- **Chassis layout view**: arrange drive bays in a front or top-down view of the server in the web UI, matching the physical chassis, so admins can see exactly where each drive is (for example, which bay holds a failed disk).
- **Phased disk spin-up**: an option in the web UI to start disks in stages, so many drives don't draw peak power at once.
- **Minimal, appliance-style OS**: a Debian base stripped to the essentials (no compilers, desktop or unneeded services), for less attack surface, a small USB image and fast boot, with a read-only system image and configuration kept separately on the USB stick.
- **USB boot media tool**: [Paritas Installer](https://github.com/ParitasStorage/Paritas-Installer) writes Paritas to a USB stick, which the server boots from, on Windows, macOS and Linux.
- **Plugins**: extend the system without forking it.

## Roadmap

The larger things to come, those that keep files safe first. The whole plan,
release by release, is in [docs/roadmap.md](docs/roadmap.md).

- **Larger parity disks**: exchange a parity disk for a larger one, so that
  larger data disks can follow.
- **Share Snapshots**: a share as it was an hour, a day or a week ago, taken
  by itself as often as you choose, and as many kept as you choose.
- **Mirror Backup**: shares copied by themselves to another Paritas server,
  your own at another place or a friend's, encrypted so that the friend cannot
  read them. Copying by hand is there already (*File Transfer*), as is a
  private network between two homes (*Remote Access*); Mirror Backup adds the
  pairing, the schedule, the encryption and the versions.
- **A second cache disk**, so that files waiting for the array have a copy.
- **Encrypted array**: disks that give nothing away when sent back or stolen.
- **Encrypted shares**: single shares with a passphrase of their own, locked
  until someone unlocks them.

## Status

Early development; not for real data yet. The parity engine works end to
end: `paritas` can create an array, build its parity, and serve each data
disk as a block device (`/dev/ublkb0`, …) through ublk, surviving disk
failures, bad sectors (corrected from parity) and crashes, and
`paritas replace` rebuilds a failed disk onto a new one. `paritas serve`
runs as a systemd service with a local control API (status, replace, stop),
mounts each data disk's filesystem at `/mnt/disk1`, `/mnt/disk2`, …
(`paritas format` makes one), and user shares spanning the disks at
`/mnt/user/<share>` (`paritas share`), shared over SMB (public, secure or
private, with users from `paritas user`) and NFS. `paritas web` serves a web page
showing the array, the space on each disk and the shares, from which a
logged-in administrator can format a new disk, manage shares and users,
watch each disk's health (SMART and temperature), replace a failed disk,
and stop and start the array, over HTTPS from the network or on
localhost. `os/build.sh` builds the Paritas OS, a stripped-down Debian
that boots from a USB stick and runs from RAM with its settings kept on the
stick, and `paritas-usb` writes it to a stick (see [the OS guide](docs/os.md)).
See the [command-line reference](https://github.com/ParitasStorage/Paritas/blob/main/docs/cli.md) and the
[design](https://github.com/ParitasStorage/Paritas/blob/main/docs/design/parity-array.md).
Working on it: [AGENTS.md](AGENTS.md); what it is built from, for
tracking vulnerabilities: [DEPENDENCIES.md](DEPENDENCIES.md).

## License

[GPL-3.0](LICENSE)

Paritas is an independent project and is not affiliated with or endorsed by Lime Technology, Inc. "Unraid" is a trademark of its respective owner.
