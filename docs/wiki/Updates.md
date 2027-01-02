# Updates

> **You have 0.9.9? Turn this on now.** Until version 1.0.0, every version is a *development version*, and 0.9.9
> tells you of those only if you ask for it. It is off at first:
>
> 1. Open **Settings › Update**.
> 2. Below the list, tick **Show development versions**.
> 3. Leave **Look for a new version every day, and tell me** ticked, too.
>
> Otherwise the page says *No finished release is published yet, only development versions*, and you never hear
> of the next beta, nor of what it puts right. From 0.9.10 on, a server that runs a beta is told of the next one by
> itself.

A new version is told of like everything else: at the bell, and by email or push if you set up
[notifications](Notifications.md). It is an *Info*, so a destination that gets only warnings does not get it: look at the page
now and then, or choose *Everything (info and up)* for one of them.

## Install One

**Settings › Update** lists the versions, and what is new in each under **Release Notes**. **Install…** downloads one,
checks that the Paritas project signed it, puts it on the USB drive, and asks for a restart.

- Your files, shares and settings stay.
- **If the new version does not start, the server goes back** to the one before by
  itself, and tells you. You can also go back by hand: **Start the previous version
  instead**.
- Containers and virtual machines are stopped for the restart. A server with [encrypted disks](Encryption.md) waits for its passphrase after it.
- The download is held in memory until it is on the drive, more than half a gigabyte. If the server has little memory, stop
  large apps and virtual machines first.

Update when the array is well: every disk there, no rebuild, no check. Read the notes of
the version first.

**No internet on the server?** Download the release's `.zip` on another computer, and use
**Install from a file**.

## After 1.0.0

Development versions are test releases then. Leave them off on a server you rely on: you are told of finished versions
without them.
