# Snapshots

A snapshot is a share as it was at one moment. With it you get back what was deleted, overwritten,
or encrypted by ransomware since.

## Turn Them On

On **Shares**, open **Edit…** and choose under *Snapshots* how many are kept. They are taken by
themselves from then on:

| Choice | Good for |
| --- | --- |
| Every day, for a week | films, music, and whatever seldom changes |
| Every hour for a day, every day for a week, every week for a month | documents and photos |
| The same, and every month for a year | what you may miss only much later |

None is taken while nothing in the share changed, so disks that sleep go on sleeping.

Before you sort or move a lot, take one by hand: **Shares › Snapshots…**, give it a name, **Take One
Now**. One made by hand stays until you remove it.

## Get Something Back

- **On the web page:** **Shares › Snapshots…**, then **Open** one. Choose files or folders, and
  **Put Back** copies them to where they were. Nothing is overwritten: if there is a file of the same
  name, you keep both, or leave it out.
- **In Windows:** right-click a file or folder in the share, then **Properties › Previous Versions**.
- **On the server:** they are in `/mnt/snapshots/<share>`, a folder for each, named by its time in UTC.

![Opening a snapshot of a share, ticking a photo that was deleted since, and Put Back](images/snapshots.webp)

Over the network everyone finds in a snapshot what they may open in the share, and nobody can change
it.

## Good to Know

- **They are no backup.** They are on the same disks, and go when the disks go. Keep a copy elsewhere
  too: by a [scheduled file transfer](Files-and-File-Transfer.md#a-second-copy-by-itself), or with
  [Mirror Backup](Mirror-Backup.md).
- **They take the room of what changed since.** What you delete frees no room until the last snapshot
  that has it is gone. If a disk fills up, remove the oldest: Paritas does not do that by itself, as
  ransomware fills disks too.
- **An app's database can be in the middle of something** when the snapshot is taken, as after a
  power cut. Stop the app first, or keep the exports that it makes itself.
- **Leave them off for the disks of virtual machines and for unfinished downloads.** Every version
  of them takes room.
- **They are lost when an array that has files is [encrypted](Encryption.md#an-array-that-has-files).**
- **The disks need XFS or Btrfs.** Paritas formats disks with XFS, unless you choose otherwise. A
  disk with ext4 cannot have snapshots.
- They stay when a disk is replaced. When one is [emptied and taken out](Remove-a-Disk.md), they
  keep the files as they are now, and lose earlier versions of files that were on it.
