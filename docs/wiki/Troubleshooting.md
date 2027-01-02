# Troubleshooting

## The web page does not open

1. Use `https://`, and wait two minutes after the start.
2. Try the address shown on the server's own screen instead of the name.
3. Is the network cable's light on? Is your computer in the same network, not in the
   guest Wi-Fi?
4. On the server's screen, log in as `root` and run `paritas system show`.
5. Only from outside your home? Then the server may [not let you in](Remote-Access.md#who-may-reach-the-server).

## The server does not start from the USB drive

- Is the drive first in the BIOS, as a *UEFI* device? Turn *Legacy* or *CSM* off.
- Try another port: a USB 2 one, straight on the board.
- Make the drive again, or use another one.
- The boot menu's last entry shows messages while it starts: photograph where it stops.

## The array does not start

**Storage › Array** says why.

| It says | Do |
| --- | --- |
| A disk was not found | Check its cable and power, then **Start array**. If it is not there, you are asked whether to start without it. |
| More disks missing than parity covers | Find what they share: a cable, a hub, the power supply. See [Replace a Failing Disk](Replace-a-Failing-Disk.md). |
| Out of date | A disk was away while others were written. Read before you choose **Accept as it is…** |

## The shares are gone after a start

If you have [encrypted disks](Encryption.md#unlock-the-server), the server waits for its passphrase. Type it on **Storage ›
Encryption**. Docker and the virtual machines wait for it, too.

## The disks on a SAS card are not found

**Tools › Hardware › SAS Cards** shows the card and its disks. It should have *IT* firmware: with
*IR* (RAID) firmware the disks can be hidden behind the card. The same page updates its
firmware, with Broadcom's program that you download. Changing IR to IT has to be done
from a UEFI shell, with Broadcom's UEFI program.

## A disk does not mount

Its page (**Storage › Array**, then the disk's name) says why, under *Filesystem*. This can follow a
power cut. **Check** looks without changing anything; **Repair…** puts right what is damaged. If the
disk's files can still be read, copy what matters first. Parity does not help here: it protects
against a disk that fails, and has the damage too.

## It says "Data that is not known"

The disk is not empty, but Paritas does not recognise a filesystem on it. On a disk that you just
added, it can be what was there before. On one that had your files, its first blocks may be damaged:
**do not format it**. Try **Check** on its page, and ask for help before anything else.

## The array does not stop

Something uses it: a console in a folder there, a file open on a computer. The message
names it. Containers and virtual machines are stopped by themselves.

The message names the files in the way. *Tools › Open Files* lists every file in use, on which disk it is, and who uses it: a user and their
computer, a container, a virtual machine or a program. It also shows what keeps a disk from spinning down.

## A disk drops out again and again

The cable, the port or the power, more often than the disk. USB hubs and enclosures with
several disks are frequent causes: all their disks go at once.

Some USB enclosures do not work well with the fast way Linux talks to them (*UAS*). To use the older
way for one: find its ID on **Tools › Hardware › USB Devices**, such as `152d:0578`, and put
`usb-storage.quirks=152d:0578:u` under **Settings › System › Kernel options**. Restart. If the server
does not come up with it, restart once more: it is left out then.

## Copying is slow

- Every write to the array also writes parity: a third to a half of a single disk's speed is
  normal. A [cache](Cache.md) helps.
- Is a check or rebuild running?
- **Tools › Hardware › USB Devices**: a disk at 480 Mbit/s is on a USB 2 port.
- Test the network alone with iPerf3 from [Packages](Packages.md).

## I forgot the web page's password

On the server's own screen, or over SSH, run `paritas web-password`.

With two-step login, and without your phone, use one of the recovery codes. Without those either, run
`paritas web-password --two-step-off` in the same place.

## My browser warns about the certificate

Paritas made it itself, so no browser knows it. Choosing to go on is fine in your own
network. To be rid of the warning, [use a certificate of your
own](First-Setup.md#a-certificate-of-your-own).

## A file is gone

Deleted in the **File Explorer** less than 10 minutes ago: **Undo**, under *Transfers*. Deleted over
the network: if the share has a recycle bin, open it from the **Shares** page, choose the file and
**Put Back**. If the share has [snapshots](Snapshots.md), one from before has the file, also an older
version of one that was overwritten. Otherwise, from a backup.

**There is none?** A deleted file stays on its disk until something else is written there. Stop writing to the share at once:

1. Open **Tools › Deleted Files**, choose the disk the file was on, and **Look for Deleted Files**. It works for data disks with XFS, the
   usual filesystem. For a folder that was deleted whole, tick *Look through all free room, too*.
2. Choose the files, and a share whose files go to another disk. **Bring Back** puts them into its folder `Recovered Files`.
3. Open what you got back. A file that looks whole can have been written over all the same.

For a disk with another filesystem, read about PhotoRec in [Packages](Packages.md).

## Ask for help

**Settings › Diagnostics** makes a report. It leaves out passwords, keys and the names of your folders,
and says what it holds. Give your own name, and others that should not be in it, under **Hide these
words too**, and read it before you share it. Open an issue at
[ParitasOS](https://github.com/ParitasStorage/ParitasOS/issues) with the report, what you did,
and what happened. For a security problem, follow `SECURITY.md` there instead of an open
issue.
