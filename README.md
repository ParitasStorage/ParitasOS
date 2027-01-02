<h1>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="brand/logo-dark.svg">
    <img src="brand/logo-light.svg" alt="Paritas OS: a free, open source NAS operating system" height="64">
  </picture>
</h1>

**Paritas OS is a free, open source NAS operating system for home and small
office servers.** It turns an ordinary PC into network storage that keeps
your files when a disk fails: disks of different sizes work together,
protected by one or more parity disks, and each keeps a filesystem of its own that
any Linux computer can read. It starts from a USB drive, is managed from a web
page, and runs Docker containers and virtual machines. If you know Unraid, you
will feel at home; Paritas is free software (GPL-3.0), with no license to buy
and no account to make.

[Live demo](https://paritasstorage.github.io/ParitasOS/) ·
[Get started](#getting-started) ·
[Test the beta](#beta-testers-wanted) ·
[What has been tested](#what-has-been-tested) ·
[Questions](#questions) ·
[Roadmap](docs/roadmap.md) ·
[User guide](docs/wiki/Home.md)

![A look around the web page: the dashboard with the disks drawn in their server, the array, the shares, apps to install and virtual machines](docs/wiki/images/tour.webp)

*The web page, with a made-up server. **[Look around in the live
demo](https://paritasstorage.github.io/ParitasOS/)**: nothing to install, and nothing in it can
break.*

## What It Does

| | |
| --- | --- |
| **Storage** | Mix disks of any size. One parity disk covers one failed disk, two cover two, up to six\*. Begin with one disk, unprotected, and add parity later\*. Add a disk, while the shares are in use\*, replace one, take one out, or move to larger ones, led step by step; the rest stays protected and in use. Several arrays\*, and pools\* that keep everything on two or three disks. |
| **Looking after files** | Snapshots of shares\*, also as *Previous Versions* in Windows. Deleted files brought back from a disk with XFS\*. Scheduled parity checks that name the files at a mismatch, checksums that find silent damage, and repair from parity\*, disk health (SMART) with self-tests, and a clean shutdown when a UPS runs low. |
| **Keeping files secret** | Encrypted disks\* (LUKS2): a disk that is sent in, sold or stolen cannot be read without your passphrase. For a whole array, also one that has files, for the cache and for pools. |
| **Sharing** | Shares that span disks, over SMB (Windows, macOS) and NFS, for everyone or for some. Time Machine for Macs. An SSD as a cache in front of them, or two that mirror each other. Shares of other computers, used here as folders\*. |
| **Apps** | Docker, with Compose stacks, 31 ready-made ones to choose from, and registries of your own. Virtual machines (KVM), one with Home Assistant ready made, with their screen in the browser, and USB and PCI devices passed through. |
| **Access** | A web page for all of it, on a phone too. Only your own networks reach the server, unless you allow more\*, and you from anywhere with Tailscale. Other people log in with their own name, to see or do less than you\*. Two-step login, and a certificate from Let's Encrypt. File transfers from and to other computers over SFTP, SCP, FTP and SMB, also on a schedule, for a second copy. Encrypted copies on another Paritas server (*Mirror Backup*\*). Notifications by email, push and syslog\*. |
| **The system** | A small Debian that runs from memory, so the USB drive rests. Signed updates that go back by themselves if they do not start. Settings backed up to the disks. |

\* Under development, and not in a release yet.

Nearly everything on the web page can also be done with the [`paritas`
command](https://github.com/ParitasStorage/Paritas/blob/main/docs/cli.md).

### How It Fits Together

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/architecture-dark.svg">
  <img src="docs/images/architecture-light.svg" alt="Computers and browsers come in over the network to file sharing, Docker, virtual machines and file tools. All of them work on the shares. A share's files lie on the cache first, on the data disks of the array, which a parity engine and its parity disks protect, or in a pool. The web page, the command line, notifications, updates and the boot drive run all of it.">
</picture>

*Green places keep your files when a disk fails. The orange one does only with two disks that mirror each other. **Some of what is shown is
under development and not in a release yet**: it has a dashed outline, or a \*.*

### Array or Pool?

An array and a pool are **two separate places for files**. Each has disks of its own, and keeps files safe in its own way. Every share is in one
or the other, and looks the same on your computers either way.

| | Array | Pool *(under development)* |
| --- | --- | --- |
| **How files lie on it** | Each whole on one disk | Each on two disks, or on three |
| **What keeps them when a disk fails** | Parity disks: the lost files are worked out from the others | The other copy |
| **Room, with four disks of 4 TB** | 12 TB with one parity disk | 8 TB with two copies |
| **Speed** | Reads as fast as one disk, writes slower | Usually faster: there is no parity to keep right |
| **Disks** | Any sizes. Idle ones can spin down | Any sizes. All of them stay on |
| **Good for** | Films, photos, backups: what is kept | Docker, virtual machines, databases: what is worked on |

- **They do not depend on each other for safety.** Parity does not cover a pool, and if one of the two fails, the files in the other are as they were.
- **Nothing moves between them by itself.** You can move a whole share from one to the other.
- **The cache is neither.** It stands in front of the array: new files go there first, and the mover takes them to the array daily. In a pool, files stay.
- **You do not need a pool.** An array is a complete setup, with or without a cache. A common one is an array of large hard disks, and a pool of two SSDs for
  apps. For now, a pool needs an array beside it that is started.

More in the guide: [How Parity Works](docs/wiki/How-Parity-Works.md), [Pools](docs/wiki/Pools.md) and [Cache](docs/wiki/Cache.md).

## Beta Testers Wanted

Paritas works, and has been tested hard on little hardware. **What it needs now is
other people's computers.** If you have a spare PC and a few disks, you can help it to
1.0.0:

1. **Use disks and files you can afford to lose.** This is a beta: nothing on it should be
   the only copy.
2. [Install it](#getting-started), and use it as you would: make an array, share folders, pull
   out a disk, cut the power, update it. With 0.9.9, tick *Show development versions* on *Settings ›
   Update*: without it, your server does not tell you of the next beta.
3. [Tell us](https://github.com/ParitasStorage/ParitasOS/issues/new/choose) what happened,
   **also when all went well**: "it works on this board with these disks" is worth a lot.
   *Settings › Diagnostics* makes a report to add, without passwords, serial numbers or
   addresses, and without folder names or words you choose. Read it before you share it.

Most wanted, as nobody has tried them yet:

- **SATA and SAS hard disks**: spinning down, pulling one from a hot-swap bay, rebuilding a
  large one, and how fast it all is.
- **SAS cards** (LSI, Avago, Broadcom), and updating their firmware.
- **A real UPS** on a USB cable.
- **Graphics cards** and other PCI cards given to a virtual machine; **Windows** in one.
- **UGREEN NASync** and other NAS boxes with an Intel or AMD processor.
- **macOS and Linux** computers making the USB drive, and a **Mac** keeping its Time Machine backups
  on a share.
- **A domain of your own**: a certificate from Let's Encrypt, with your DNS provider.
- **Weeks of ordinary use.**

A security problem is reported [privately](SECURITY.md) instead.

## What Has Been Tested

Every change passes all of this before it is kept:

- **Over 690 checks on a started system.** The image that is released starts in a virtual
  machine with USB disks, more than ten times over, and is used through its web page, command
  line and network: arrays made, disks pulled and replaced, crashes, settings restored to a new
  USB drive, updates that fail and go back, containers, virtual machines, file transfers.
- **Over 500 tests of the programs themselves**, among them the parity engine's: written to
  while disks fail, return, cannot be read or stop answering, and cut off at the worst moments,
  with parity worked out again by separate code and compared.
- **64 tests of the web page** in a real browser.

On real hardware, a ZimaBoard (a small Intel board) with USB drives and its built-in eMMC:

- **94 power cuts under load**, 80 of them in one night, 6 while a disk was being taken out of the
  array and one while a disk was being changed. Every finished file read back exactly, and parity
  agreed at the end.
- A USB hub failing with several of the array's disks on it, disks unplugged and put back.
- A disk taken out of the array while it was in use, and one changed for a larger one.
- A 1 TB USB hard disk as parity and as the cache, which spins down when idle.
- Updates from one version to the next, and starting from a new USB drive. The update to 0.9.9 came over the
  internet; 923 files compared after it were the same.
- Paritas Installer writing USB drives on Windows, with an earlier build. The one before the one to download
  now, 0.1.0-rc.2, was started there. Neither has written a drive yet, and 0.1.0-rc.3 differs only in taking a second key.

**Not tested yet**, beyond simulation: everything under *Most wanted* above. No one outside the
project has reviewed the parity engine. Both are what the beta is for.

## Getting Started

### What You Need

| | Minimum | Recommended |
| --- | --- | --- |
| **Processor** | 64-bit Intel or AMD, 2 cores, with UEFI | 4 cores, from 2016 or later; VT-x or AMD-V for virtual machines |
| **Memory** | 4 GB | 8 GB with Docker, 16 GB or more with virtual machines |
| **Boot drive** | USB, 8 GB | USB, 16 to 32 GB, from a known maker |
| **Disks** | 2: one for parity, one for files. (1 is enough to begin, without protection) | 3 or more on SATA, SAS or NVMe, and an SSD as a cache |
| **Network** | Wired | Wired, 1 Gbit/s or faster |

The disks and the boot drive are erased. Not supported: ARM, and PCs without UEFI. Wi-Fi is under development.
[More about each, and how it was measured](docs/wiki/Installation.md#what-you-need).

### Install It

1. **Download [Paritas Installer](https://github.com/ParitasStorage/Paritas-Installer/releases)**
   for Windows, macOS or Linux. It downloads Paritas OS and writes it to the USB
   drive, which your server starts from.
2. Choose **Fresh Install**, the version, the drive and a password. **Until 1.0.0, tick *Show development versions*** where you choose the
   version: every release before it is a test version, and is not listed otherwise.
   Then plug the drive into the server, and start from it.
3. Open `https://paritas.local` on a computer in the same network, log in
   with that password, and set the server up on its web page.

The [user guide](docs/wiki/Home.md) goes on from there: [first
setup](docs/wiki/First-Setup.md), [how parity works](docs/wiki/How-Parity-Works.md),
[adding](docs/wiki/Add-a-Disk.md), [replacing](docs/wiki/Replace-a-Failing-Disk.md) and
[enlarging](docs/wiki/Move-to-Larger-Disks.md) disks, and [what to do when something does not
work](docs/wiki/Troubleshooting.md).

If a server's USB drive is lost or failing, choose **Recovery Drive**
instead: the new drive takes the server's settings back from the backups on
its array, by itself. The files on the array are not on the USB drive, and
are not touched.

## Questions

**Is Paritas a free alternative to Unraid?** It has the same idea at heart: disks of any size, each
with its own filesystem, and dedicated parity. It is written from scratch, is free software, and
is much younger. It has no app store of its own (it uses Docker Compose), and no ZFS pools.

**How is it different from RAID, or ZFS?** RAID and ZFS spread every file over all disks: faster,
but disks should be alike, all of them spin, and losing one disk too many loses everything. With
Paritas a file lies whole on one disk. Idle disks can rest, disks can be added one by one, and if
too many fail, the others still have their files. The price is speed: a file is read as fast as
one disk, and written slower than that.

**Can I use disks of different sizes?** Yes. Only the parity disk has to be at least as large as
the largest of the others.

**What happens when a disk fails?** Its files stay available, made from the others, while you put a
new disk in and it is rebuilt. You are told by email or push.

**Can I read my disks without Paritas?** Yes. Each data disk has an ordinary XFS, Btrfs or ext4
partition, which any Linux computer can mount.

**Which hardware does it run on?** PCs with a 64-bit Intel or AMD processor and UEFI, among them many
NAS boxes. Not on ARM, such as a Raspberry Pi. [More on hardware](docs/os.md#hardware-support).

**Can it take over my Unraid, TrueNAS or Synology disks?** Not as they are. Copy the files over the
network with *File Transfer*, or from a single disk with XFS, Btrfs, ext4 or NTFS connected to the
server.

**Does it encrypt my disks?** No released version does. It is [under development](docs/wiki/Encryption.md): arrays, also ones that have
files, the cache and pools, with a passphrase that you type in after each start. It has not been tried on real disks yet.

**Does it send anything home?** No. It asks GitHub for new versions, if you let it, and says nothing
of your server. It talks to others only for what you set up, such as Docker images, notifications or
a certificate.

**Is parity a backup?** No. It covers failed disks, not deleted files, ransomware, theft or fire. See
the next section.

## Recommendations to Minimize Data Loss Chances

Paritas is a beta: whatever you store on it, keep a copy elsewhere. The rest makes losing data less likely, the most important first.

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
- **Leave the scheduled parity check on** (every 30 days at first), and turn on the
  disks' extended self-tests (every 90 days, say): they find sectors that went bad
  in files nobody opens, while parity can still mend them. A scheduled check
  only reports. If it finds that parity disagrees with the data, look for the
  cause first (memory, a cable, a disk) and repair parity after that.
- **Turn on snapshots**\* for what people work in (*Shares › Edit…*). They bring back what was deleted,
  overwritten or encrypted by ransomware, which parity does not. They are on the same disks, so they are
  no backup. (\* Not in a release yet.)
- **Remember what waits on the cache.** Parity does not protect it: on one disk, new
  files have no second copy until the mover has run, and shares kept on the
  cache never do. Give it two disks that mirror each other, or do not use it
  for what you cannot lose.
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
- **Shut down from the web page** (*Settings › System*), not by the power switch. Paritas recovers
  from a power cut, and then checks what was being written; but a disk can
  lose what it said it had stored. With a UPS set up on *Settings › UPS*, it
  shuts down by itself when the power stays away.
- **Keep the settings, too.** They are on the USB stick, with backups on every
  data disk. Download one now and then (*Settings › Boot Disk*) and keep it
  elsewhere, with a note of which disk is in which place.
- **Install updates when the array is well**: all disks there, and no rebuild
  or check running. The version before is kept, and can be started again.

## Roadmap

The larger things to come, those that keep files safe first. The whole plan,
release by release, is in [docs/roadmap.md](docs/roadmap.md). The beta is out since 2026-12-25; its
newest version is 0.9.13, of 2026-12-30. Next is 1.0.0: nothing new in it, but what the beta shows to be wrong put right. After that:

- **[Mirror Backup](docs/wiki/Mirror-Backup.md)**: shares copied by themselves to another Paritas server,
  your own at another place or a friend's, encrypted so that the friend cannot
  read them, with their versions, and got back from there. It is built, not yet tried between two homes. Copying to another computer on a schedule is there (*File
  Transfer*), as is a private network between two homes (*Remote Access*); Mirror
  Backup adds the pairing, the encryption and the versions.
- **[Several arrays](docs/wiki/Several-Arrays.md)** in one server, such as one of SSDs beside one of hard disks, and **[pools](docs/wiki/Pools.md)** beside them. Both are built.
- **Getting deleted files back** from a disk, where neither the recycle bin nor a snapshot has them. It is built for disks with XFS.
- **Several people on the web page**, with less than all rights. It is built.
- **[Encrypted disks](docs/wiki/Encryption.md)**: disks that give nothing away when sent back or stolen. Being built, and not yet tried on real disks.
- **Encrypted shares**: single shares with a passphrase of their own, locked
  until someone unlocks them.

## The Project

| Repository | What it is |
| --- | --- |
| **ParitasOS** (this one) | The operating system image, its packages, releases and user guide. **Start here.** |
| [Paritas](https://github.com/ParitasStorage/Paritas) | What runs inside: the parity engine, the server, the command line and the web page, in Rust. Included here as the submodule `runtime/`. |
| [Paritas-Installer](https://github.com/ParitasStorage/Paritas-Installer) | Makes the USB drive, on Windows, macOS and Linux. |

To build it yourself, clone with `git clone --recurse-submodules` and read [the OS
guide](docs/os.md). How the array works on the disks is in the
[design](https://github.com/ParitasStorage/Paritas/blob/main/docs/design/parity-array.md).
Working on it: [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md); what it is built from, for tracking
vulnerabilities: [DEPENDENCIES.md](DEPENDENCIES.md); in short, for language models:
[llms.txt](llms.txt).

> *Paritas*: Latin for "equality", and a nod to the parity protection at the heart of the project.

## License

[GPL-3.0](LICENSE)

The image also has Debian packages under licenses of their own. Each is in the image, at
`/usr/share/doc/<package>/copyright`. **Their source code comes with every release**, in the
`paritas-<version>-sources-*.tar` files beside it. The source code of Paritas itself is these repositories, at the
release's tag. Firmware for network, graphics and storage hardware comes from its makers without
source code, as Debian distributes it.

Paritas is an independent project and is not affiliated with or endorsed by Lime Technology, Inc. "Unraid" is a trademark of its respective owner.
