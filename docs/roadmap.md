# Roadmap

What comes next, in order, for all three repositories. Last ranked 2026-12-23; brought up to date after
the release of 0.9.13, 2026-12-30.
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

Mirror Backup, which comes later, goes further than scheduled transfers: versions, encryption, a friend's server.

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
  0.1.0-rc.3, out since 2026-12-28, differs in taking the second release key, and in one library with a known fault renewed.
  Nobody has started it on macOS or Linux yet (installer: *The released programs were started on Windows only*).
- 0.9.9 was installed over the internet on the ZimaBoard, from 0.8.0: 923 files were compared after it, and all
  were the same.

**Should it happen again:** installer: *Microsoft Defender quarantined a test build*, reported to
Microsoft with the public file.

## 0.9.10: Two Faults of the Beta

Released 2026-12-26, as a pre-release. Both faults were in 0.9.9 and before it, both needed a power cut within
about half a minute, and neither touched the files on the disks:

- **A setting changed just before could be lost**, and with the list of shares every share. Each setting has a whole
  copy beside it now, which the next start takes ([os.md](os.md#booting), *Booting*).
- **The boot drive could stop starting** after an update, or after going back to the version before. What was put in place
  is on the drive now before it is said to be done.

Also in it: a transfer that ran past midnight left out the next night; a server with a beta is told of the next one. The build and
the updater can take a second release key, should the first be lost; that key came with 0.9.12.

Gone through once more before the release, the corrections had ten weak places themselves, which were put right. The
full-system test cuts the power at the worst moments now (its parts *cuts* and *torn*): 646 checks. On the ZimaBoard
the power was cut right after changes, and nothing was lost.

## 0.9.11: Shutting Down, and a Share's Disks

Released 2026-12-27, as a pre-release. What the beta showed on the test board and in the full-system test:

- **A shutdown could take five minutes** and leave the array unclean, if Docker had given up on a container and left its files
  mounted. So could one that came as a virtual machine started. No files were lost by it.
- **Docker could come up without its containers** after a stop of the service that was refused, as a disk was in use.
- **A share could be given the wrong disk** on the page, where a disk had been taken out of the array before.

The full-system test has a part for it now (*stops*): 669 checks, with updates from all nine earlier versions. On the ZimaBoard
Docker's fault was made on purpose, and the array stopped in 9 seconds.

## 0.9.12: The Second Release Key

Released 2026-12-28, as a pre-release. It brings the second release key, and nothing else: should the first be lost, a
version signed with the second one is taken by every server that has 0.9.12 or later. 0.9.13 brings it too, and is signed with the first,
so it took this one's place on GitHub on 2027-01-01, and stays there: servers older than these two need it.

## 0.9.13: Two Faults After a Power Cut

Released 2026-12-30, as a pre-release. Both were in every version before it, and were found by cutting the power in the middle of things:

- **A file could be on two data disks**, if the power was cut while the mover ran or a disk was emptied. The share shows one of
  them, and the other was out of date once that was changed. The move is ended now where it was; the server looks for such pairs once, and
  `paritas share doubles` lists them.
- **Parity could stay wrong after a crash**, if a disk was added to the array while it was stopped: that it was to be made right was
  forgotten.

The full-system test cuts the power three times while the mover runs now: 697 checks, and updates from all eleven earlier versions.

Known and not in it: a server that is killed, or crashes, just while it moves files itself hangs until the machine is reset
(runtime: *The server's own files*). No file was lost by that in nineteen tries. It is mended on the development branch, and comes once that was tried for longer.

## 1.0.0: The First Public Release

Nothing new: what the beta shows to be wrong, put right. In order: what can cost files, what cannot be changed later, what
many people meet, the rest. **Who:** *code* is work for the project itself; *hardware* needs the thing named;
*outsiders* are people who are not in the project.

| # | What | Why | Size | Who |
| --- | --- | --- | --- | --- |
| 1 | 0.9.10 released. Done 2026-12-26 | Settings could be lost with 0.9.9 | S | Code |
| 2 | A share stops using a disk that is gone with nothing to stand in for it. Done on `development` | With 0.9.9 new files may go to the missing disk, and fail | S | Code |
| 3 | Real hard disks: a large one rebuilt, one pulled out, one with bad sectors, spinning down, speed (*Spinning down has not been tried on a real hard disk*, *Detaching has not been tried on real hardware*, *Measuring on real disks*, *The read error budget is simple*) | None of it was done with a SATA disk. After more than 20 repaired reads a disk is taken out, which one bad patch may reach | M | Hardware: two or three SATA disks, one of them bad |
| 4 | Power cuts with SATA disks whose write cache is on (*Power cuts were tried on one board only*) | The 94 so far were with USB drives and eMMC | M | Hardware: the same, and a smart outlet |
| 5 | The health of a disk whose USB enclosure always says that it sleeps (*Spinning down has not been tried on a real hard disk*, *USB bridges vary*) | It is never read, so nobody is told that the disk fails. Seen with a real drive | S | Code, and that drive |
| 6 | Someone else reads the parity engine, and what faces the network (*Nobody else has reviewed it*) | Everything rests on it | L | Outsiders |
| 7 | Weeks of ordinary use on several machines, and no lost file unexplained | It finds what no test thinks of | L | Outsiders |
| 8 | A second release key. Done 2026-12-28, with 0.9.12 | If the only one is lost or leaks, no server can be updated safely again. It has to be known to the servers before that | S | The maintainer makes it; code, in the server and the Installer |
| 9 | Settings it does not know are kept (*Going back a version drops newer settings*) | Whoever goes back from 1.1.0 loses what was set there. Only 1.0.0 itself can prevent that | S | Code |
| 10 | The Installer as it is downloaded: started on a Mac and on Linux, a drive written on all three systems; whether it is signed (installer: *The released programs were started on Windows only*, *A real drive was written on Windows only*, *The programs are not signed*) | It is the first thing anyone runs | M | Hardware: a Mac and a Linux PC. Signing: the maintainer, as it costs money every year |
| 11 | The full-system test updates a server from 0.8.0 and 0.9.9, and takes it back | People run those | S | Code |
| 12 | What was tried with stand-ins only: a UPS, a SAS card's firmware, Windows 11 in a virtual machine, Time Machine, Let's Encrypt, more USB enclosures (*The UPS support is a first version*, *Updating SAS cards has not been tried on a real card*, *Virtual machines are a first version*, *USB bridges vary*). Until then, the page for SAS cards should say that it is untried, which it does not yet | An update that fails can cost the card | M | Hardware, outsiders; code for the sentence |
| 13 | The same source gives the same image (OS: *The build is not reproducible*, *The release workflow's builds are not reproducible*) | So that others can check a release. The first to be left out if time is short | M | Code |

## 1.1.0: Nothing Lost

**Proposed, not decided:** Mirror Backup comes with 1.1.0, and not in a release of its own. It is made from snapshots,
and both are on the same branch, tested as one. If it was not tried between two homes by then, it is called *new: not your
only copy*, as [the guide](wiki/Mirror-Backup.md) does.

| # | What | Why | Size | Who |
| --- | --- | --- | --- | --- |
| 1 | Mirror Backup: more is noticed when copies are removed (*What is noticed when old copies are removed is coarse*) | After a month, the way back is gone | S | Code |
| 2 | Without parity, changing a disk goes on past a place that cannot be read, and tells of it (*An array without parity is a first version*) | A disk that fails is the reason to change it, and that is where it ends | M | Code |
| 3 | Two disks that drop out one after another lose only what was being written (*Two disks that drop out one after another lose more than they have to*) | 64 MiB or more are taken as they are for each such place | M | Code |
| 4 | Mirror Backup between two homes: a slow line, terabytes, removing within the hour, and a whole server got back (*What Mirror Backup cannot do yet*) | A backup is proven by getting it back | M | The maintainer, and one other home |
| 5 | Mirror Backup reads some of the copies back after each run (the same) | A damaged copy is found only when it is needed | M | Code |
| 6 | Mirror Backup knows of shares that are renamed or deleted (*Shares are renamed and deleted without a look at Mirror Backup*) | The first ends the sending; the second may delete a friend's copies | S | Code |
| 7 | What is new in the engine, on real disks: adding in use, growing, the server crashing, a boot drive copied | It writes to disks that are in use, and was tried mostly on virtual ones | M | Hardware: the ZimaBoard, SATA disks |
| 8 | Someone else reads what changed in the engine since 1.0.0 | Whoever read 1.0.0 saw the older one | M | Outsiders |
| 9 | From 1.0.0 to 1.1.0 and back in the full-system test, with snapshots, copies and an array without parity | Versions before 1.1.0 refuse an array without parity, which people should know before they go back | S | Code |
| 10 | The allowlists tried with a public IPv6 address, with containers, and in the full-system test (*What the allowlists do not do*) | So far they have tests of their code and of the page only. One that shuts out too much, or too little, is noticed by nobody | S | Code; a connection with public IPv6 |
| 11 | A file keeps its checksum when it is moved to another disk (*Silent damage is found by comparing, and mended when asked*) | Until the next comparison, damage to it is neither found nor repaired | M | Code |
| 12 | Told when the place for copies is full, and to the owner of the copies too when much was removed (*What Mirror Backup cannot do yet*) | Those whose copies they are do not know | S | Code |
| 13 | Snapshots of a share with a million files, and the room they take (*What snapshots of shares cannot do yet*) | Minutes for each, and a disk that fills up without a reason to be seen | M | Code, better on the ZimaBoard |
| 14 | *Previous Versions* in a real Windows 11 | Most people will use that | S | The maintainer |
| 15 | A disk that did not mount is tried again from the page (*A failed mount is told of late*) | The wait grows to an hour | S | Code |
| 16 | Files that a parity check names are repaired from there, and with two parity disks both are tried (*Silent damage is found by comparing, and mended when asked*) | They are only named today | M | Code |
| 17 | Less memory for each data disk (*Memory grows with the number of data disks*) | 1.6 GB with 24, and 20 MB for each are not explained | S | Code |
| 18 | Quiet hours for comparing checksums and for self-tests (*A check slows down by a fixed share*) | Parity checks have them | S | Code |
| 19 | The first copy on a disk that is carried over (*What Mirror Backup cannot do yet*) | A terabyte takes a home weeks to send | M | Code |
| 20 | README, roadmap and the decisions (ADRs) say what is built | Testers and reviewers go by them | S | Code |

**Done for it, on the branch `development`:**

- Mirror Backup, but for the table above: encrypted copies of shares on another Paritas server, on a schedule, with old
  versions removed once a month and a way back, and a new server in the place of a lost one. How it is used is in
  [the guide](wiki/Mirror-Backup.md), and why it is made with restic in the runtime's `docs/adr/0006-mirror-backup.md`.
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
- The server is shut down and restarted from the web page.
- Disks spin up one after another, or a few at a time, and wait for each other above a power limit for the whole server.
  Not tried yet with real SATA disks that sleep.
- A template for ESPHome.
- Wi-Fi: a network is joined on *Settings › Network* or with `paritas wifi`, and a new server without a cable opens the network `PARITAS` to be set up
  from a phone. Not tried with a real adapter yet.
- Only the networks the server is in, private ones and Tailscale reach it, unless more is allowed: the allowlists, on
  *Settings › Remote Access*. Containers are open at first.
- Shares of other computers are mounted over SMB, to read and write or to read only, and come back by themselves when that computer
  was away (*Shares › Remote Shares*). Not tried yet with a real NAS, Windows or a Mac.
- *Tools › Deleted Files* brings deleted files back from a disk with XFS, to another disk.
- *Tools › Open Files* lists the files in use, by whom and by what, and an array that cannot stop says which files are in the way.
- *Storage › Array* draws what each disk is attached to: controllers, SAS shelves one behind the other, and USB hubs. Pointing at
  one shows which disks go away with it.
- Several arrays, each with parity of its own, made, stopped and started while the others go on (*Storage › Array*, *Arrays*). A share
  is moved from one to the other with its files.
- Pools with Btrfs beside the arrays (*Storage › Pools*), also for Docker's data and the disks of virtual machines.
- Several people log in to the web page, as administrator, as viewer, or as user with the File Explorer alone.
- *Quick Actions* at the top of every page: an array stopped or started, the server shut down or rebooted.
- Notifications go to a syslog server too.
- Encrypted disks in arrays, pools and the cache (*Storage › Encryption*, [the guide](wiki/Encryption.md)), also for an array that
  has files: one disk after the other is emptied, encrypted and used again. Being built, and not tried on real disks.

## After That: The Large Ones

In this order, each in a release of its own:

| Release | What | Entry | Size |
| --- | --- | --- | --- |
| 1.2.0 | Several arrays: on `development` since 2026-12-27 (runtime ADR 0008) | *Several arrays are half built* | L |
| With it, or after it | Pools beside the arrays with parity: with Btrfs, on `development` since 2027-01-01 (runtime ADR 0009) | *What pools cannot do yet* | L |
| 1.3.0 | Getting deleted files back from a disk: with XFS on `development` since 2026-12-30 | *Deleted files come back from XFS only*, *No recovery of deleted or formatted-over files* | L |
| 1.4.0 | Several people on the web page, with less than all rights: on `development` since 2026-12-31 | *Logins to the web page: what is not there*, *Every file is an administrator's* | L |
| 1.5.0 | Encrypted array, cache and pools: being built on `development` since 2027-01-01 (runtime ADR 0010); encrypted shares | *No encrypted array*, *No encrypted shares* | L, a new format |
| With it, or after it | Unlocking by itself with the board's TPM, for a server that is to start alone after a power cut; safe only with Secure Boot and a signed image, which come first | *No encrypted array*; runtime ADR 0010 | M |
| After it | A pool as the cache; files moved by age or when it is full, for each share | *A pool cannot be the cache, and there are no tiers* | M |
| After that | Disks over the network: volumes for other computers over NVMe-oF (TCP) and iSCSI, then using such disks here; RDMA and Fibre Channel with hardware to test | *No disks over the network: NVMe-oF, iSCSI* | L |

If Mirror Backup gets a release of its own after all, it is 1.2.0, and each of these comes one later. With several web users go
two small things: Tailscale's own certificate for the server's name there (*Remote access is Tailscale only*), and groups of users
(*SMB permissions are share-wide*).

Encryption comes after the four above it: a mistake in it loses files as surely as a failed disk, so it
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

In order: speed, once measured; *No backup of removable media*; *Points of failure are
not shown*; *No SNMP monitoring*; UGREEN's lights and fans; ARM; scale-out.

## What Only People Can Give

| Needed | For |
| --- | --- |
| Two or three SATA hard disks on the test board, one of them with bad sectors, or testers with some | 1.0.0: rebuilding, pulling a disk, power cuts, spin-down, speed |
| A UPS with a USB cable | Settings › UPS, tried with a simulated one only |
| A SAS2 or SAS3 card that may be lost, and Broadcom's files | Tools › Hardware › SAS Cards |
| A second home with a Paritas server | 1.1.0: Mirror Backup between two homes |
| A Mac and a Linux PC | 1.0.0: the installer |
| Somebody to review the parity engine; people to test | 1.0.0, and what is new in the engine for 1.1.0 |
| A PC with Windows 11, a Mac | Previous Versions, Time Machine |
