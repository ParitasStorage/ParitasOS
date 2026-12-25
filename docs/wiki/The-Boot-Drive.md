# The Boot Drive

The server starts from the USB drive, then runs from memory. The drive holds the system
and your **settings**: shares, users, the network, passwords. Your **files are not on
it**.

## Backups of the settings

Each day that something changed, the settings are copied to every data disk. **Settings ›
Boot Disk** shows the backups, and downloads one as a file, which **Restore from a File…**
takes back. A restore can be of everything, or only of the shares, the users or another part.
It holds passwords in a protected form, and keys: keep it private.

Those backups are in the same case as the drive. Have the settings sent to another computer too:
[a second copy, by itself](Files-and-File-Transfer.md#a-second-copy-by-itself).

Write down which disk is in which slot, too: the serial numbers on **Storage › Array ›
Assignment**.

## The drive failed, or is about to

The array is not affected: the disks know that they belong together.

1. Run [Paritas Installer](https://github.com/ParitasStorage/Paritas-Installer/releases)
   and choose **Recovery Drive** with a new USB drive.
2. Put it into the server and start from it, with the array's disks connected.
3. Wait a few minutes. It finds the newest backup on the disks, restores it, and
   restarts by itself. **Do not choose a password on the web page before that**: that
   tells it that you start afresh.

If you have a backup file, the installer can put it on the new drive instead.

## Things to know

- Do not take the drive out while the server runs.
- Leave no older Paritas drive plugged in. Newer versions start from the right one, but
  it saves confusion.
- A new server with your old disks works: move the disks and the USB drive over, and
  start.
