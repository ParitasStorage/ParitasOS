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
[a second copy, by itself](Files-and-File-Transfer.md#a-second-copy-by-itself). The key of
[Mirror Backup](Mirror-Backup.md#the-key) is left out there. It is in the backups on the disks and in one that you
download: do not give that to the friend who keeps your copies.

Write down which disk is in which slot, too: the serial numbers on **Storage › Array ›
Assignment**.

## A new drive while the old one works

USB drives wear out. Make a new one while the old one is fine, or have a second one in a drawer:

1. Put another USB drive in, of 8 GB or more. What is on it will be lost.
2. Open **Settings › Boot Disk**, and under *A New Boot Drive* choose it and **Make a Copy…**.
   The server goes on meanwhile.
3. When it is ready, [turn the server off](UPS-and-Power.md#turn-the-server-off), take the old drive out, and start.

It has the system and every setting. What you change later is only on the drive in use, so make a
copy again now and then if you keep one in a drawer.

## The drive failed

The array is not affected: the disks know that they belong together.

1. Run [Paritas Installer](https://github.com/ParitasStorage/Paritas-Installer/releases)
   and choose **Recovery Drive** with a new USB drive.
2. Put it into the server and start from it, with the array's disks connected.
3. Wait a few minutes. It finds the newest backup on the disks, restores it, and
   restarts by itself. **Do not choose a password on the web page before that**: that
   tells it that you start afresh.

If you have a backup file, the installer can put it on the new drive instead.

**Are your disks [encrypted](Encryption.md)?** Then the backups on them are, too, and the new drive cannot find them by itself: you
need the backup file. [Without one](Encryption.md#if-the-usb-drive-fails) it takes a few steps more.

## Things to know

- Do not take the drive out while the server runs.
- Leave no second Paritas drive plugged in when the server starts.
- A new server with your old disks works: move the disks and the USB drive over, and
  start.
