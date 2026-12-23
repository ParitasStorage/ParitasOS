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
   stick, names, defaults. It has to come before 1.0.0.
3. What most people meet in their first week.
4. New features, those that keep files safe first.
5. Speed and polish. Nothing is made faster before it is measured on real
   hard disks.

Each milestone is a release: its parts are committed as each passes the whole
boot test, and it is released when the last one has. **Size:** S is a small
change, M a feature with its page and tests, L several of those.

## 0.3.0: Every Day

Mostly there: Tailscale, File Transfer, a UPS, SAS cards, packages, files named
by a parity check, checksums. Left:

| What | Entry | Size |
| --- | --- | --- |
| Larger parity disks, and all of a larger data disk used | *A larger data disk's extra space waits for larger parity*, *A replacement disk's extra space is unused* | M |
| The boot test in a third of the time | (below) | M |
| Shares open to anyone open from Windows | *Samba takes a guest only without any name* | S |

The boot test comes early as every later step waits for it: 35 minutes now,
nearly all of it waiting, so parts of it can run beside each other.

## 0.4.0: Nothing Lost

| What | Entry | Size |
| --- | --- | --- |
| Damaged files mended from parity | *Silent damage is found, not mended* | M |
| Share Snapshots, and a recycle bin for shares | *No Share Snapshots*, *No recovery of deleted…* | L |
| Checking and repairing a disk's filesystem | *No erasing, checking or repairing from Paritas* | M |
| A fixed block size for each array | *Block size can change* | S, format |
| A disk taken out no longer says it is a member | *Folded-out disks keep their old superblock*, *A replaced disk still calls itself a member* | S |
| No moment in which array disks can be written to | *Partitions are writable for a moment…* | S |
| A bad block in doubt after a crash is not trusted | *Corrections trust parity* | M |
| A shutdown that ends what holds the disks | *Shutdown can be killed while refused* | S |
| Restoring the settings from an uploaded backup | *A backup cannot be uploaded to restore it* | S |

**Needs hardware** (two or three SATA hard disks on the test board): *Spinning down
has not been tried on a real hard disk*, *Detaching has not been tried on real
hardware*, *Power cuts were tried on one board only*, *Measuring on real disks*.

## 0.5.0: A Second Copy

| What | Entry | Size |
| --- | --- | --- |
| Two cache disks that mirror each other | *The cache is a first version* | M |
| Mirror Backup: pairing, schedule, encryption, versions, restoring | *No Mirror Backup* | L |
| Settings backed up to the other server too | *Stick backups stay on the server* | S |
| Time servers, which both must agree on | *No time servers setting* | S |

It comes after snapshots, as a mirror is made from one.

## 0.6.0: Who May Do What

| What | Entry | Size |
| --- | --- | --- |
| Several people on the web page, with less than all rights | *One web password, no users*, *Every file is the administrator's* | L |
| The Console can be turned off | *The Console is a first version* | S |
| A certificate browsers trust | *The web certificate is self-signed*, *Remote access is Tailscale only* | M |
| Groups of users; Time Machine | *SMB permissions are share-wide* | M |

## 0.7.0: Locked

| What | Entry | Size |
| --- | --- | --- |
| Encrypted array | *No encrypted array* | L, format |
| Encrypted shares | *No encrypted shares* | L |

Last of the large ones: a mistake in it loses files as surely as a failed disk, so it
is built on repairs, snapshots and backups that are there already.

## 0.8.0: The First Week

What people coming from another system miss first, and small things that add up:

- Windows 11 in a virtual machine (a TPM), importing a disk of one (*Virtual machines
  are a first version*); telling of updates for containers (*Docker is a first version*).
- *A share's used space is not shown*, *Shares cannot be renamed*, *A rebuild shows no
  speed or time left*, *Emptying a disk is a first version*.
- *The boot hold is not a setting*, *Only one fixed address*, *No digest or quiet hours*,
  *Restoring needs a restart, and replaces everything*.
- OS: *Docker and QEMU are in every image*, *The IPv4 link-local address changes at every
  boot*, *Two sticks written from one image file are alike*, *A stick cannot be rewritten
  from Paritas itself*.

## 1.0.0: For Everyone

Nothing new: what must be right before others rely on it.

1. **Release candidates run for weeks**, on more than one machine, with files that may
   be lost.
2. **Someone else reads the parity engine**, and the parts that face the network.
3. **Formats and names are frozen**: every setting and on-disk format has its version, and
   an update from each earlier one is tested.
4. OS: *The release key lives on the dev VM* (an offline copy, then that one deleted), *The
   organisation does not require two-factor authentication*, *The build is not
   reproducible*.
5. Installer: *A real drive was written on Windows only* (a Mac and a Linux PC), *Microsoft
   Defender quarantined a test build*.
6. Going public, in the order the [OS's list](improvements.md#priorities) gives. The wiki
   (`docs/wiki/`) goes live with it.

## After 1.0.0

In order: speed, once measured; Wi-Fi; *No backup of removable media*; *Points of failure are
not shown*; *No recovery of deleted or formatted-over files*; more than one array; *No SNMP
monitoring*; UGREEN's lights and fans; ARM; scale-out.

## What Only People Can Give

| Needed | For |
| --- | --- |
| Two or three SATA hard disks on the test board | 0.4.0: spin-down, pulling a disk, power cuts, speed |
| A UPS with a USB cable | Settings › UPS, tried with a simulated one only |
| A SAS2 or SAS3 card that may be lost, and Broadcom's files | Hardware › SAS Cards |
| A second server | 0.5.0: Mirror Backup between two homes |
| A Mac and a Linux PC | The installer |
| The release key offline; two-factor for the organisation | 1.0.0 |
| Somebody to review the parity engine; a few people to test | 1.0.0 |
