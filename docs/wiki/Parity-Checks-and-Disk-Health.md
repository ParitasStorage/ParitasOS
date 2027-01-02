# Parity Checks and Disk Health

## Parity checks

A check reads every disk and compares parity with the data. It finds trouble
while it is still small, and makes sure that a rebuild would work.

One runs by itself every 30 days. Change that, or start one, on **Storage ›
Settings**. The shares stay available: the check slows down while they are used, can
be paused, and goes on after a restart.

**Only at night:** beside the schedule, choose **Change…**, then **Only in quiet hours**. The check
that runs by itself then pauses in the morning and goes on the next night, until it is through. One that you
start runs at any time.

**If it finds mismatches:** a few after a hard power cut are parity that was not
written in time. Otherwise, find the cause first: look at every disk's health, the
cables, and test the memory. A check that only
reports changes nothing.

**Do not start a check that repairs right away.** With one parity disk it takes what is on the data disks as right, and
makes parity agree with it. If a file is damaged, parity still has what it takes to repair it, and has not
afterwards. So look at the files that are named first, and with [file checksums](#file-checksums) repair the damaged
ones. Only then run a check that changes something.

There are two that do:

| Choose | When |
| --- | --- |
| **Repair it** | A disk gives wrong data. With two parity disks, the wrong one is found and put right. |
| **Make parity anew** | Parity is out of date, as after a power cut or a crash, and the files are fine. The data stays as it is. |

Take care not to mix them up: *Repair it* can give files that were just written their old contents back, if it is parity
that is out of date.

The check names the files where it found something. With two parity disks it can tell
which disk is wrong. With one it cannot: it names the files at that place on every disk,
and one of them may be damaged. That is where checksums help.

## File checksums

A disk says when it cannot read something. Rarely, a disk, a cable or bad memory changes
a file *without a word*. Only looking finds that.

On **Storage › Settings**, under *File Checksums*, choose **Every 90 days**, or
**Compare Now**. The first time takes a checksum of every file. Each time after, every
file is read and compared. It takes hours, gives way to everything else, and wakes the
disks, so once in a season is enough. [Pools](Pools.md#checks) are left out, as they have checks of their own.

**If a file is damaged**, you are told its name:

1. Choose **Repair from Parity** beside it. Its old contents are made anew from parity and the other disks,
   and written only if the checksum says that they are right.
2. If that does not work, put it back from your backup. The page says why. On an [encrypted](Encryption.md) disk, the
   server needs the passphrase for it.
3. Look for the cause: the disk's page, its cable, and the memory (memtest86+ from a USB
   drive, overnight).
4. If you open the file and it is right after all, choose **It Is Right**.

## Disk health

Each disk's page (**Storage › Array**, then the disk) shows what the disk says of
itself. What matters:

| Value | Meaning |
| --- | --- |
| Reallocated | Bad places the disk replaced from its spares. A few that stay the same are no alarm; a number that grows is. |
| Pending | Places it could not read, and waits to rewrite. |
| Uncorrectable | Places it could not read at all. |
| Link errors | Trouble between disk and server: nearly always the cable. |
| Temperature | Below about 45 °C (113 °F) is good for a hard disk. |

You are told when one of them gets worse. **Acknowledge** says that you know: you
hear of it again only if it gets worse still.

**Self-tests.** Under **Storage › Settings**, disks can test themselves in
turns, every 90 days for example. An extended test reads the whole disk and finds
failing places before a rebuild needs them.

## Spin down

Disks nobody uses can stop, to save power and noise: **Storage › Settings**. Half
an hour is a fair start. Each start wears a disk a little, so do not choose a very
short time.

## Spin Up

A disk takes about three times its usual power while it starts. With many disks and a small power supply, let them start one after
another, or a few at a time, or keep to a power limit for the whole server: **Storage › Settings**, *Spin Up*. Files on the last disks then open
later. It does not count for the moment the server is turned on, as Paritas does not run yet then. This has not been tried yet with real
SATA disks that sleep.
