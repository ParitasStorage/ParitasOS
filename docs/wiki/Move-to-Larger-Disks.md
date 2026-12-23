# Move to Larger Disks

## A larger data disk

Replacing a disk by a larger one works, but **the extra room stays unused**: the
new disk takes the old one's place and size. To use all of it, add it as a new
disk and take the old one out:

1. [Add the larger disk](Add-a-Disk.md), and wait until it is folded in.
2. [Remove the small one](Remove-a-Disk.md): its files are moved to the others,
   each checked, and the disk is taken out.

The array stays protected the whole time. You need one more connector for as long
as it takes; a USB 3 enclosure will do.

A data disk larger than the parity disk is used only as far as parity reaches.

## A larger parity disk

**Not possible yet.** A parity disk can be replaced by a larger one, but it keeps
the size of the old one, and so does the limit for data disks. It is on the
[roadmap](https://github.com/ParitasStorage/Paritas/blob/main/docs/improvements.md).

What you can do today:

- **Plan ahead.** Before you create the array, take a parity disk as large as the
  largest disk you expect to buy in the next years.
- **Start over with a new array**, if you have a second copy of everything:
  copy the files elsewhere, create the array anew with the larger parity disk,
  and copy them back. **Creating an array erases its disks.**
- **Use larger data disks anyway**: they work, up to the parity disk's size.

When it is possible, this page will say how.
