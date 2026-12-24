# Roadmap

What comes next, in order, for all three repositories. Last ranked 2026-12-23.
Names in *italics* are entries of the lists that say what was seen and what is
wanted: [the runtime's](https://github.com/ParitasStorage/Paritas/blob/main/docs/improvements.md)
unless marked OS ([this repository's](improvements.md)) or installer
([its own](https://github.com/ParitasStorage/Paritas-Installer/blob/main/docs/improvements.md)).
What is not named here comes later.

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

What people would miss early, and what a week of ordinary use on the ZimaBoard turns up. A part
that turns out large waits rather than holding it up.

| What | State |
| --- | --- |
| Fixes from real use: the week on the ZimaBoard, and changing a disk there | To do |
| A disk change goes on after a restart, instead of beginning again | Built, in test |
| The cache's disk in the Dashboard's disk list | Built, in test |
| Telling when a container has a newer image | Built, in test |
| A `.env` file beside a project's Compose file, for its passwords | Built, in test |
| Windows 11 in a virtual machine: Secure Boot and a TPM | Built, in test; Windows itself to be tried |
| A certificate of one's own for the web page | Built, in test |

## 0.7.0: A Second Copy

Parity covers a disk that fails, not theft, a fire or a file deleted for good. The last private
release before the beta has the simplest second copy, a safer way in, and what is left over from
0.6.0. Mirror Backup (1.2.0) goes further: versions, encryption, a server of a friend's.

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

## 0.9.9: The Beta

The beta of 1.0.0, and the first version that others run: **the repositories become public with
it**. It has everything 1.0.0 will have. It was tested on virtual machines and a ZimaBoard; the
rest of the hardware is what the beta is for (see the README, *Beta Testers Wanted*).

What it has is there. Every format on the disks and the stick has its version, and the boot test
updates a server from each release since 0.2.0, and takes it back (`BOOT_TEST_FROM`, see
[os.md](os.md)): the image of each new release is to be added.

Before strangers have it:

| What | State |
| --- | --- |
| A safer first setup: a code shown on the server's screen is needed to choose the first password | Built, in test: comes with 0.6.0 |
| The source code of the Debian packages comes with each release, as their licenses ask | Done |
| Known vulnerabilities in the crates: none left (`zip` and `time` raised), looked up at every change and weekly | Done |
| A security review of what the network reaches: logging in, uploads, files, the console, names given to programs | Done 2026-12-23; its four findings fixed. **A second person should do it again** |
| Made-up and damaged input for what reads disks, backups, release lists and hardware reports | Done |
| Guides for contributors | Done |
| The Installer's release workflow has run once | Done 2026-12-23: v0.1.0-rc.1, private |
| The name searched for: trademarks, and products called Paritas | To do, by the maintainer |

What is left is for the day itself:

1. OS: *The release key lives on the dev VM* (an offline copy, then that one deleted), and *The
   organisation does not require two-factor authentication*.
2. Installer: *It needs ParitasOS to be public*: a release candidate installed the way a user
   would, from the first public minute. *Microsoft Defender quarantined a test build*: reported to
   Microsoft with the public file.
3. Going public, in the order the [OS's list](improvements.md#priorities) gives. The user guide goes
   live as the wiki (`docs/wiki/`).

## 1.0.0: The First Public Release

Nothing new: what the beta shows to be wrong, put right.

1. **Hard disks**: *Spinning down has not been tried on a real hard disk*, *Detaching has not been tried
   on real hardware*, *Power cuts were tried on one board only*, *Measuring on real disks*, by testers or
   on the test board.
2. **Weeks of ordinary use** on several machines, and no lost file unexplained.
3. **Someone else reads the parity engine**, and the parts that face the network.
4. Installer: *A real drive was written on Windows only* (a Mac and a Linux PC).
5. OS: *The build is not reproducible*, so that others can check a release.

## 1.1.0: Nothing Lost

| What | Entry | Size |
| --- | --- | --- |
| Damaged files mended from parity | *Silent damage is found, not mended* | M |
| Share Snapshots, and getting deleted files back from a disk | *No Share Snapshots*, *No recovery of deleted…* | L |
| A bad block in doubt after a crash is not trusted | *Corrections trust parity* | M |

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

## Between Them: The First Week

What people coming from another system miss first, and small things that add up. They go into
whichever release is next, those the beta's testers ask for before the others:

- *Emptying a disk is a first version*, *Only one fixed address*.
- OS: *Docker and QEMU are in every image*, *The IPv4 link-local address changes at every
  boot*, *Two sticks written from one image file are alike*, *A stick cannot be rewritten
  from Paritas itself*.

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
