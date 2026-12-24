# Roadmap

What comes next, in order, for all three repositories. Last ranked 2026-12-23.
Names in *italics* are entries of the lists that say what was seen and what is
wanted: [the runtime's](https://github.com/ParitasStorage/Paritas/blob/main/docs/improvements.md)
unless marked OS ([this repository's](improvements.md)) or installer
([its own](https://github.com/ParitasStorage/Paritas-Installer/blob/main/docs/improvements.md)).
What is not named here comes later.

Every entry of the three lists was read through for this ranking, and some checked against the code.

**How it is ranked:**

1. What can cost someone their files.
2. What cannot be changed once others run it: formats on the disks and the
   stick, names, defaults. It has to come before the beta, 0.9.9.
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
*Fill evenly* made to work, and the security review's fixes. The ZimaBoard runs it.

## 0.6.0: What Real Use Shows

Released 2026-12-24, privately: a disk change that goes on after a restart, a setup code for the first
password, one's own HTTPS certificate, newer container images told of, `.env` files for Compose projects,
Secure Boot and a TPM for virtual machines, the cache in the Dashboard's disk list, a live demo and moving
pictures. The ZimaBoard runs it. Still to be tried: Windows 11 itself, and changing a disk on real
hardware.

## 0.7.0: Ready for Strangers

The last private release before the beta. First what has to be right before others run it, then the
simplest second copy: parity covers a disk that fails, not theft, a fire or a file deleted for good.

### Before the beta, in this order

| | What | Entry | Size |
| --- | --- | --- | --- |
| | **What can cost someone their files** | | |
| 1 | A bad block read while parity is in doubt after a crash is not put right with wrong data unsaid | *Corrections trust parity* | S |
| 2 | A disk whose contents are not known is not called empty | *Filesystems are found by `blkid`* | S |
| 3 | The mover, and emptying a disk, cannot be led astray by someone who may write to the share | *The mover and emptying a disk go by names* | M |
| 4 | A disk still being folded in is said to be unprotected | *Health does not mention a disk being folded in* | S |
| | **What cannot be changed later** | | |
| 5 | A removed user's number, which their files keep, is never given to another | *Users are system accounts* | S |
| 6 | A stick has an identity of its own, however it was written, and keeps it | OS: *Two sticks written from one image file are alike*, *The IPv4 link-local address changes at every boot* | S |
| 7 | The Installer says when there is a newer one: an old one cannot be told later | Installer: *It does not look for its own updates* | S |
| | **The first week, on hardware nobody has tried** | | |
| 8 | Kernel options kept on the stick | OS: *A misbehaving USB bridge cannot be given a quirk* | S |
| 9 | Disk health behind more USB enclosures | *USB bridges vary* | S |
| 10 | A device without a driver is told of, so that testers report it | *The Hardware pages are read, not watched* | S |
| 11 | The diagnostics report: words of one's own to hide, and the names of folders looked for in it, as strangers will post them | *The diagnostics report's redaction is by rule, not by understanding* | S |
| 12 | Fewer false alarms: slow USB sticks, and disks that refuse to spin down | *A slow flash stick is warned about…*, *A disk that refuses to spin down…* | S |
| 13 | What Windows asks at a public share is said where one is made | *A public share asks Windows for a user* | S |
| 14 | TRIM for the cache; a state cut off on a phone | *The cache is a first version*, *A long state is cut off in the Dashboard's disk list* | S |

1 to 7 hold the beta up; of the others, those that are not ready go into its first update.

### A second copy, a safer way in, and what 0.6.0 left

| What | Entry | Size |
| --- | --- | --- |
| File transfers on a schedule, with a history, and a warning when one fails | *File transfers are a first version* | M |
| Settings backed up to another computer too | *Stick backups stay on the server* | S |
| Logging in with a code from an authenticator app besides the password | *One web password, no users* | S |
| Shares for Time Machine (to be tried with a Mac) | *SMB permissions are share-wide* | S |
| Two cache disks that mirror each other | *The cache is a first version* | M |
| App templates put the passwords they make up in the `.env` file | *Docker is a first version* | S |
| The Console can be turned off | *The Console is a first version* | S |
| A virtual machine made from an existing disk image | *Virtual machines are a first version* | S |
| The web page's certificate gotten and renewed by Paritas (Let's Encrypt), for a domain of the user's | *The web certificate is made here, or brought* | M |

Mirror Backup (1.2.0) goes further than scheduled transfers: versions, encryption, a friend's server.

## 0.9.9: The Beta

The beta of 1.0.0, and the first version that others run: **the repositories become public with
it**. It has everything 1.0.0 will have. It was tested on virtual machines and a ZimaBoard; the
rest of the hardware is what the beta is for (see the README, *Beta Testers Wanted*).

What it has is there. Every format on the disks and the stick has its version, and the boot test
updates a server from each release since 0.2.0, and takes it back (`BOOT_TEST_FROM`, see
[os.md](os.md)): the image of each new release is to be added.

**Done for it:** the source code of the Debian packages with each release; no known vulnerability in
the crates, looked up at every change and weekly; a security review of what the network reaches, its
four findings fixed; made-up and damaged input for what reads disks, backups, release lists, hardware
reports and certificates; guides for contributors; the Installer's release workflow; a live demo, to
go online with the repositories.

What is left to build for it is in 0.7.0.

### To do, by the maintainer

| What | Why before |
| --- | --- |
| The release key offline, and gone from the dev VM (OS: *The release key lives on the dev VM*) | Lost, no update can be signed; leaked, anyone's can |
| Two-factor for the organisation (OS) | Whoever gets in is one approval from a signed release |
| The name searched for: trademarks, and products called Paritas | Renaming after the beta breaks every link and server |
| The Installer started as it is downloaded, on Windows, and on macOS and Linux if there is one (installer: *The released programs have not been started*) | It is the first thing anyone runs |
| 0.6.0 and 0.7.0 used on the ZimaBoard for a week, and a disk changed there | The fixes come before strangers do |

### On the day

1. Going public, in the order the [OS's list](improvements.md#priorities) gives. The user guide goes
   live as the wiki (`docs/wiki/`).
2. Installer: *It needs ParitasOS to be public*: a release candidate installed the way a user
   would, from the first public minute. *Microsoft Defender quarantined a test build*: reported to
   Microsoft with the public file, if it happens again.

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
5. Installer: *A real drive was written on Windows only* (a Mac and a Linux PC); *The programs are not
   signed*, if the beta's testers stumble over it.
6. OS: *The build is not reproducible*, so that others can check a release.

## 1.1.0: Nothing Lost

| What | Entry | Size |
| --- | --- | --- |
| Damaged files mended from parity | *Silent damage is found, not mended* | M |
| Share Snapshots, and getting deleted files back from a disk | *No Share Snapshots*, *No recovery of deleted…* | L |
| The server can be restarted, or crash, while the shares only wait | *A server that dies takes the shares with it* | M |
| Parity in doubt is made anew as soon as it can be | *Parity in doubt is recomputed only at a start* | M |

## 1.2.0: A Second Copy

| What | Entry | Size |
| --- | --- | --- |
| Mirror Backup: pairing, schedule, encryption, versions, restoring | *No Mirror Backup* | L |

It comes after snapshots, as a mirror is made from one.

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
   failed mount is tried once*, *A replacement disk's extra space is unused*, *A larger data disk's extra
   space waits for larger parity*, *Disks are added only with the array stopped*.
2. **The boot stick:** OS: *The boot loader is replaced in place*, *A stick cannot be rewritten from
   Paritas itself*; *The stick's wear is not followed over time*, *The clock is not written to the
   hardware clock*.
3. **Power:** telling the UPS to cut its power (*The UPS support is a first version*).
4. **Seeing more:** history on the Dashboard (*The Dashboard is fixed*), *Temperatures between health
   readings are not kept*, *Notifications that could not be sent are given up after a day*.
5. **Docker and machines:** live use of resources, Docker's data on the cache or moved with it; OS:
   *Docker and QEMU are in every image*.
6. *Emptying a disk is a first version*, *Only one fixed address*, *No erasing from Paritas*, *Mail and
   push TLS trust only the public authorities*.

## Later

In order: speed, once measured; Wi-Fi; *No backup of removable media*; *Points of failure are
not shown*; *No recovery of deleted or formatted-over files*; more than one array; *No SNMP
monitoring*; UGREEN's lights and fans; ARM; scale-out.

## What Only People Can Give

| Needed | For |
| --- | --- |
| Two or three SATA hard disks on the test board, or testers with some | 1.0.0: spin-down, pulling a disk, power cuts, speed |
| A UPS with a USB cable | Settings › UPS, tried with a simulated one only |
| A SAS2 or SAS3 card that may be lost, and Broadcom's files | Hardware › SAS Cards |
| A second server | 1.2.0: Mirror Backup between two homes |
| A Mac and a Linux PC | 1.0.0: the installer |
| The release key offline; two-factor for the organisation | **0.9.9** |
| Somebody to review the parity engine; people to test | 1.0.0 |
