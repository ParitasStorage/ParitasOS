# Pools

A pool is several disks as one, with everything on two of them, or three. It stands beside the array, and each share is in one or the other.

| | Array | Pool |
| --- | --- | --- |
| Good for | Films, photos, backups: what is kept | Virtual machines, containers, databases: what is worked on |
| Room | All disks but the parity disks | Half of the disks, or a third |
| Speed | That of one disk | Reads from several disks at once |
| Damaged files | Found with *File Checksums* | Found and put right by themselves |
| Disks | Sleep when they are not used | All run |
| Snapshots | Yes | Yes, at once |

## Make One

1. Open **Storage › Pools** and choose **New Pool…**.
2. Give it a name, and choose whether everything is on two disks (one may fail) or three (two may fail).
3. Tick the disks. They are erased. The page says how much fits on them.
4. Tick **Encrypt it** if nobody is to read the disks without your passphrase: see [Encryption](Encryption.md). It cannot be done later.

An array has to be there beside it, and started.

## Put a Share in It

Under **Shares**, choose **New share…** or **Edit…**, and the pool under *Where it is*. Files that a share has already stay where they are until
you choose **Move Them Here…** in its row.

## Docker and Virtual Machines in It

Choose the pool under **Docker › Docker Settings** or **VMs › VM Settings**. The share `appdata` belongs to the pool too then, and for
machines the share `vms`.

What is there already is not moved: Docker begins with no images and containers in the new place, and the old data stays where it was. For machines, the place
cannot be changed while there are some with disks on it. So choose the pool before you begin, if you can.

If the pool is not there when the array starts, Docker and the machines wait for it, and start by themselves once it is back.

## When a Disk Fails

You are told, and the pool goes on without it. Then, on its page:

- **The disk is back** (a loose cable): nothing to do. It is filled again by itself.
- **You have a new disk**, at least as large: **Put Another in Its Place…**.
- **You have none**, and the others have room: **Take Out…**. Everything is on two disks again when that is done.

A new disk does not have to wait for one to fail: **Replace…** changes a disk while it still works, and **Add a Disk…** makes the pool larger.

## Checks

Every 30 days everything is read and compared with its checksums, and what is wrong on one disk is put right from another. **Check Now** does it at once.

> A pool is no backup, as an array is none: what you delete is deleted on every disk. See [Mirror Backup](Mirror-Backup.md).
