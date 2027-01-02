# Paritas

Paritas is a free, open source operating system for a home or small office
server that keeps files safe: a NAS. You start an ordinary PC from a USB
drive, give it disks of any size, and manage everything from a web page.

- **Disks of different sizes** work together, protected by one or more parity
  disks. When a disk fails, its files stay available, and are rebuilt onto a
  new one.
- **Every disk keeps its own filesystem**, so its files can be read on any
  Linux computer, one disk at a time.
- **Shares** for Windows, macOS and Linux, a **cache**, **Docker** and
  **virtual machines**.

> **This is a beta.** Until version 1.0.0, versions are for testing: do not keep
> anything on Paritas that you have no other copy of. After that, still keep
> a backup of what you cannot replace. Parity is not a backup.

**The words you will meet everywhere:**

| Word | What it is |
| --- | --- |
| Server | The PC that runs Paritas. It does nothing else, and stays on. |
| Web page | Where you manage it, from the browser of any other computer in your home. |
| Array | Disks of the server, working together. Most servers have one. |
| Data disk | A disk of the array that your files are on. |
| Parity disk | A disk of the array that makes up for one that fails. You see no files on it. |
| Share | A folder on the server that your other computers open over the network. |
| Pool | Disks beside the array, with everything on two or three of them. You do not need one. |

## Start here

1. [Installation](Installation.md): what you need, and making the USB drive.
2. [First Setup](First-Setup.md): from the first start to a shared folder.
3. [How Parity Works](How-Parity-Works.md): five minutes that make everything
   else clear.

## Everyday tasks

| I want to… | Page |
| --- | --- |
| make the array larger | [Add a Disk](Add-a-Disk.md) |
| deal with a disk that failed, or is about to | [Replace a Failing Disk](Replace-a-Failing-Disk.md) |
| swap a small disk for a larger one | [Move to Larger Disks](Move-to-Larger-Disks.md) |
| take a disk out for good | [Remove a Disk](Remove-a-Disk.md) |
| check that all is well | [Parity Checks and Disk Health](Parity-Checks-and-Disk-Health.md) |
| make virtual machines and apps faster | [Pools](Pools.md), [Cache](Cache.md) |
| keep some disks apart, with parity of their own | [Several Arrays](Several-Arrays.md) |
| keep a lost or stolen disk from being read | [Encryption](Encryption.md) |
| share a folder with my family | [Shares and Users](Shares-and-Users.md) |
| get back what was deleted or overwritten | [Snapshots](Snapshots.md), [A File Is Gone](Troubleshooting.md#a-file-is-gone) |
| use the shares of another computer here | [Shares of Other Computers](Shares-and-Users.md#shares-of-other-computers) |
| keep a copy at a friend's, or in another place | [Mirror Backup](Mirror-Backup.md) |
| copy files from my old NAS | [Files and File Transfer](Files-and-File-Transfer.md) |
| reach my files from away | [Remote Access](Remote-Access.md) |
| install an app, such as Jellyfin or Immich | [Docker](Docker.md) |
| run Home Assistant | [Virtual Machines](Virtual-Machines.md) |
| survive a power cut | [UPS and Power](UPS-and-Power.md) |
| replace the USB drive | [The Boot Drive](The-Boot-Drive.md) |
| find out what is wrong | [Troubleshooting](Troubleshooting.md) |

## The three projects

| Repository | What it is |
| --- | --- |
| [ParitasOS](https://github.com/ParitasStorage/ParitasOS) | The operating system, its releases, and this wiki. **Start here.** |
| [Paritas-Installer](https://github.com/ParitasStorage/Paritas-Installer) | The program for Windows, macOS and Linux that makes the USB drive. |
| [Paritas](https://github.com/ParitasStorage/Paritas) | What runs inside: the array, the web page and the `paritas` command. |

More on how they fit together: [For Developers](For-Developers.md).
