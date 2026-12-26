# Roadmap

What comes next, in order, for all three repositories. Last ranked 2026-12-23; brought up to date after
the release of 0.9.9, 2026-12-25.
Names in *italics* are entries of the lists that say what was seen and what is
wanted: [the runtime's](https://github.com/ParitasStorage/Paritas/blob/main/docs/improvements.md)
unless marked OS ([this repository's](improvements.md)) or installer
([its own](https://github.com/ParitasStorage/Paritas-Installer/blob/main/docs/improvements.md)).
What is not named here comes later.

Every entry of the three lists was read through for this ranking, and some checked against the code.

**How it is ranked:**

1. What can cost someone their files.
2. What cannot be changed once others run it: formats on the disks and the
   stick, names, defaults. It came before the beta, 0.9.9. Since then, a change to one of them has
   to take along the servers that run it.
3. What most people meet in their first week.
4. New features, those that keep files safe first.
5. Speed and polish. Nothing is made faster before it is measured on real
   hard disks.

Each milestone is a release: its parts are committed as each passes the whole
boot test, and it is released when the last one has. **Size:** S is a small
change, M a feature with its page and tests, L several of those.

## 0.5.0: When Something Goes Wrong

Released 2026-12-24 (UTC), privately: a recycle bin for shares, checking and repairing a disk's
filesystem, restoring parts of a settings backup, renaming a share, choosing the time servers,
*Fill evenly* made to work, and the security review's fixes.

## 0.6.0: What Real Use Shows

Released 2026-12-24, privately: a disk change that goes on after a restart, a setup code for the first
password, one's own HTTPS certificate, newer container images told of, `.env` files for Compose projects,
Secure Boot and a TPM for virtual machines, the cache in the Dashboard's disk list, a live demo and moving
pictures. Still to be tried: Windows 11 itself.

## 0.7.0: Ready for Strangers

Released 2026-12-24. First what had to be right before others run it:

- *Files:* a bad block read while parity is in doubt after a crash is told of; a disk with data that
  is not known is not called empty; the mover and emptying a disk cannot be led astray; a disk being
  added is said to be unprotected until it is done.
- *What cannot be changed later:* a removed user's number is never given to another; a boot drive has
  a volume ID and a machine ID of its own, and keeps them; the Installer says when there is a newer one.
- *Hardware nobody has tried:* kernel options with one try, health behind more USB enclosures, devices
  without a driver told of, a diagnostics report without folder names and words of one's own, fewer
  false alarms, TRIM for the cache.

Then the simplest second copy, and a safer way in: file transfers on a schedule, the settings too;
two-step login; a cache on two disks that mirror each other; shares for Time Machine; the web page's
certificate from Let's Encrypt; machines from an existing disk image; passwords of app templates beside
their Compose file; a Console that can be turned off.

Still to be tried with the real thing: a Mac's Time Machine, Let's Encrypt with a real domain, a mirror
of real SSDs, USB enclosures of the makers named.

Mirror Backup (1.2.0) goes further than scheduled transfers: versions, encryption, a friend's server.

## 0.8.0: What Use Shows

Released 2026-12-25 (UTC). Small things found by using 0.7.0, before the beta:

- The array's identity, generation and dirty regions are on the Array page only, no longer in the
  header of every page. Parity in doubt is told of on the Dashboard and the Array page.
- A stack that names a share there is none of is not started, and the share can be made at once. Before,
  what it wrote there was in memory, and lost at a restart.
- How far the download of a stack's images is, and links to its web pages that work.
- Every included stack was run for real, and what was wrong with eight of them put right: AdGuard Home and
  the reverse proxy could not start, as the server had their ports; Syncthing could not write its settings;
  Paperless could not write to its folder in a share.
- Port 53 is free on the server, for a DNS server in a container.
- Registries of one's own for Docker, with a login, a certificate authority of their own, or in place of Docker
  Hub.
- **Storage › Actions**: guides through replacing a disk, adding one, moving to a larger one, taking one out, a second
  parity disk and a cache.
- A shorter menu: the storage pages in four entries, *Hardware* and *Packages* under *Tools*, and a closed
  group shows the badge of what is in it.
- Release notes in a window of their own, as they are meant to look.
- Twelve more templates for Docker: Plex, Immich, Pi-hole, Wiki.js, MediaWiki, Homer, n8n, Node-RED, Ollama with
  Open WebUI, Actual Budget, Memos and TasmoAdmin; graphics (Intel, AMD) for those that can use them.
- Templates for virtual machines, with Home Assistant OS as the first.
- The drives in the chassis view can stand upright.
- Docker's data can go on the cache. Moved in the seconds in which the array starts, it stayed where it was
  but was said to have moved: starting, stopping and moving Docker take turns now.
- Half the memory with many disks: 1.6 GB with 24 busy data disks, measured, where 0.7.0 took 3.2.

## 0.9.9: The Beta

Released 2026-12-25, as a pre-release: the beta of 1.0.0, and the first version meant for others. The
repositories are public since 2026-12-24. It is 0.8.0 with what its use showed put right, and has
everything 1.0.0 will have. It was tested on virtual machines and a ZimaBoard; the
rest of the hardware is what the beta is for (see the README, *Beta Testers Wanted*).

Every format on the disks and the stick has its version, and the boot test
updates a server from each release since 0.2.0, and takes it back (`BOOT_TEST_FROM`, see
[os.md](os.md)): the image of each new release is to be added.

**Done for it:** the source code of the Debian packages with each release; no known vulnerability in
the crates, looked up at every change and weekly; a security review of what the network reaches, its
four findings fixed; made-up and damaged input for what reads disks, backups, release lists, hardware
reports and certificates; guides for contributors; the Installer's release workflow; a [live
demo](https://paritasstorage.github.io/ParitasOS/); two-factor for the organisation; releases that
wait for an approval, and version tags that cannot be moved or deleted.

**Put right since 0.8.0** (2026-12-25), found by the full-system test, on the ZimaBoard and while building what
comes later:

- Several disks that vanish at the same moment (a cable, a controller, a power supply) gave read errors although
  parity covered them all. They are made up for at the first read now.
- What was written last to a disk that is lost for good was said to be safe. The program that waits gets an error now.
- Disks that come back one after another are all used again, without starting the array anew; and parity that
  was in doubt after a crash is made right as soon as every disk is back.
- A disk that does not mount is tried again, and told of.
- A virtual machine that does nothing takes a tenth of the processor time it took.
- After a crash of the server, a container that had a file open on a data disk kept the array from coming back until
  the whole server was started again. And one that Docker left running kept the array from stopping.
- A new partition table's backup is on the disk before the first one is touched, should the power fail between.
- A clock set by hand is kept by the server's own clock while it is off.
- A registry that is busy for a moment is asked again; the included stacks get the server's time zone; an image
  written to a disk is read back and compared.

**Seen to by the maintainer:**

- The release key is offline: a backup with a passphrase, tried by signing with it. The copy on the development
  machine is deleted. GitHub's release workflow has its own, which waits for an approval.
- The name was searched for: no live trademark for software was found in the registers of the EU and the US.
- Paritas Installer 0.1.0-rc.2 was started on Windows as it is downloaded, and Windows Defender did not complain.
  Nobody has started it on macOS or Linux yet (installer: *The released programs were started on Windows only*).
- 0.9.9 was installed over the internet on the ZimaBoard, from 0.8.0: 923 files were compared after it, and all
  were the same.

**Should it happen again:** installer: *Microsoft Defender quarantined a test build*, reported to
Microsoft with the public file.

## 1.0.0: The First Public Release

Nothing new: what the beta shows to be wrong, put right.

1. **Hard disks**: *Spinning down has not been tried on a real hard disk*, *Detaching has not been tried
   on real hardware*, *Power cuts were tried on one board only*, *Measuring on real disks*, by testers or
   on the test board.
2. **Weeks of ordinary use** on several machines, and no lost file unexplained.
3. **Someone else reads the parity engine**, and the parts that face the network (*Nobody else has
   reviewed it*).
4. What was tried with stand-ins only: *Updating SAS cards has not been tried on a real card*, *The UPS
   support is a first version*, Windows 11 in a virtual machine, disks in more USB enclosures.
5. Installer: *The released programs were started on Windows only* and *A real drive was written on Windows
   only* (a Mac and a Linux PC); *The programs are not signed*, if the beta's testers stumble over it.
6. OS: *The build is not reproducible*, so that others can check a release.

## 1.1.0: Nothing Lost

| What | Entry | Size |
| --- | --- | --- |
| Getting deleted files back from a disk | *No recovery of deleted…* | L |
| Less memory for each data disk: it was measured with 8, 16 and 24, and is not all explained | *Memory grows with the number of data disks* | S |

**Done for it, on the branch `development`:**

- The server can crash while the shares only pause for a few seconds: the next one goes on with its devices.
- Share Snapshots: a share as it was in the last hours, days, weeks and months, in the File Explorer and in Windows'
  *Previous Versions*. None is taken while nothing changed, so disks can sleep.
- A damaged file is repaired from parity: made anew, compared with its old checksum, and written only if that is
  right.
- An array of data disks alone, with parity added later: for who begins with one disk, or empties an old NAS
  before its disks are free. It is said to be unprotected wherever its state is shown.
- A disk that does not mount is tried again, and told of.
- Parity a crash left in doubt is made anew as soon as every disk is back, without a restart.
- A disk that comes back is shown as coming back, without a button to replace it.
- A disk's page shows its temperatures of the last three days.
- An image written to a disk is read back and compared.
- A clock set by hand stays right while the server is off.
- The included stacks use the server's time zone.
- A registry that is busy for a moment is asked again.
- Mail and push: a certificate authority of one's own.
- The cache's disks test themselves on the schedule too.
- A data disk that was larger than parity can use the rest of itself once parity is larger.
- Scheduled parity checks keep to quiet hours: they pause outside them, and go on the next night.
- The page takes up to six parity disks, as the command does.
- A new boot drive is made by the server itself, as a copy of the one in use, while it runs.
- A disk is added while the shares stay in use: the array is not stopped for it.
- A disk that cannot be added is refused at once, without the array being opened for it.
- A disk that is not in the array, or a data disk's filesystem, is erased from the page: its name has to be
  typed, and a disk in use is refused.
- The Dashboard shows the processor, the memory, the network and the disks over the last hour or day; what each
  container and virtual machine takes of the processor and the memory is shown where they are listed.

## 1.2.0: A Second Copy

| What | Entry | Size |
| --- | --- | --- |
| Mirror Backup: pairing, schedule, encryption, versions, restoring | *No Mirror Backup* | L |

It comes after snapshots, as a mirror is made from one.

**Begun, on the branch `development`:** a server takes in the encrypted copies of others, by `paritas mirror
receive`: each server has a login and a folder of its own, and can add copies, not change or remove them. And
it sends its shares, encrypted, on a schedule (`paritas mirror send`), and gets files back, all of it on
*Tools › Mirror Backup* too. A new server takes the place of a lost one with the key. Old
versions are removed once a month, if the server that keeps them allows it, with a way back. Not yet tried between
two homes. How it is used is in
[the guide](wiki/Mirror-Backup.md), and why it is restic in the runtime's `docs/adr/0006-mirror-backup.md`.

## 1.3.0: Who May Do What

| What | Entry | Size |
| --- | --- | --- |
| Several people on the web page, with less than all rights | *One web password, no users*, *Every file is the administrator's* | L |
| Tailscale's own certificate for the server's name there | *Remote access is Tailscale only* | S |
| Groups of users | *SMB permissions are share-wide* | S |

## 1.4.0: Locked

| What | Entry | Size |
| --- | --- | --- |
| Encrypted array | *No encrypted array* | L, format |
| Encrypted shares | *No encrypted shares* | L |

Last of the large ones: a mistake in it loses files as surely as a failed disk, so it
is built on repairs, snapshots and backups that are there already.

## Between Them: Small Things That Add Up

They go into whichever release is next, those the beta's testers ask for before the others. In
order:

1. **Keeping disks in use:** *Changing a disk is a first version* (a new disk that comes late), *A
   replacement disk's extra space is unused*.
2. **The boot stick:** OS: *The boot loader is replaced in place*, *A copy of the stick is as old as the day it was
   made*; *The stick's wear is not followed over time*.
3. **Power:** telling the UPS to cut its power (*The UPS support is a first version*).
4. **Being told:** *Notifications that could not be sent are given up after a day*.
5. **Docker and machines:** Docker's data moved when its place is changed; OS:
   *Docker and QEMU are in every image*.
6. *Emptying a disk is a first version*, *Only one fixed address*.

## Later

In order: speed, once measured; Wi-Fi; *No backup of removable media*; *Points of failure are
not shown*; *No recovery of deleted or formatted-over files*; more than one array; *No SNMP
monitoring*; UGREEN's lights and fans; ARM; scale-out.

## What Only People Can Give

| Needed | For |
| --- | --- |
| Two or three SATA hard disks on the test board, or testers with some | 1.0.0: spin-down, pulling a disk, power cuts, speed |
| A UPS with a USB cable | Settings › UPS, tried with a simulated one only |
| A SAS2 or SAS3 card that may be lost, and Broadcom's files | Tools › Hardware › SAS Cards |
| A second server | 1.2.0: Mirror Backup between two homes |
| A Mac and a Linux PC | 1.0.0: the installer |
| Somebody to review the parity engine; people to test | 1.0.0 |
