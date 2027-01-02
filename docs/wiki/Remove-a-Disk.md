# Remove a Disk

Take a data disk out of the array, because it is old, small, or needed
elsewhere. Its files move to the other disks first. The array stays in use and
protected.

**Before you start:** the other disks have room for its files. All of them are in
use, and nothing is being rebuilt.

**Storage › Actions › Take a Disk Out** leads you through it. By hand:

## 1. Empty it

1. Open **Storage › Array**, then the disk, and go to *Empty This Disk*.
2. Choose which disks the files may go to, and **See the Plan**. It counts the
   files and says where they would go. Nothing is moved yet. If something is in
   the way, such as too little room, it says what.
3. Start it. Each file is copied, read back, compared, and only then removed from
   the old disk. The shares stay in use.

Files that are open are tried again later, and listed if they could not be moved.
Docker and virtual machines keep their data on one disk: if it is this one, move
that first (**Docker › Docker Settings** and **VMs › VM Settings**).

Earlier versions of files, the [snapshots](Snapshots.md), do not move with them. They are lost once the disk is taken out.

## 2. Take it out

1. On the same page, choose **Take It Out of the Array…**
2. **Leave it plugged in until a notification says that it was taken out.** Parity
   is changed to do without it, which takes about as long as a parity check.
3. Then remove it.

The last data disk cannot be taken out, and neither can parity disks yet.

## A disk that failed, and that you do not want to replace

The same steps work for a missing disk: its files are made from parity while they
are moved. Afterwards the array is whole again, with one disk fewer.
