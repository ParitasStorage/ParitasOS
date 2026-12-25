# Move to Larger Disks

Any disk of the array can be changed for a larger one while the shares are in use, **and
everything stays protected meanwhile**. The old disk works until the new one has a full copy.

You need one more connector for as long as it takes. A USB 3 enclosure will do.

**Storage › Actions › Move to a Larger Disk** leads you through all of this page.

## Larger parity first

No data disk can use more than the smallest parity disk holds. So parity comes first:

1. Connect the new disk.
2. Open **Storage › Array › Assignment**. Beside **Parity P**, choose **Change…**.
3. Choose the new disk. Check its model and serial number: it is erased.
4. Choose **Change parity P**.

![Change beside Parity P: a larger disk is chosen, and the copy begins while the old disk stays in use](images/larger-disk.webp)

It takes a few hours for each 4 TB or so. The page shows how far it is, and a notification
says when it is done. Then the old disk is free: take it out, or use it as a data disk.

**With two parity disks**, change both, one after the other. Larger data disks can be used
after the second.

## Then larger data disks

Either add new ones ([Add a Disk](Add-a-Disk.md)), or change an old one the same way:
**Change…** beside *Disk 2*, for example. Its files come along, in the same place.

The new room is there once the array was **stopped and started** (*Storage › Array*).

The old data disk still has its files, as they were. Keep it on a shelf for a while: it is a
free backup.

## A disk you have already may have room left

A data disk that was larger than parity when it was put in is used only as far as parity went.
Once parity is on larger disks, the rest can be used too, without a new disk and without moving
a file:

1. Open the disk's page (**Storage › Array**, then the disk's name). Under **Use All of This
   Disk**, choose **Grow**. *Move to a Larger Disk* names such disks as well.
2. The rest of the disk is written full of zeros in the background. That takes about two hours for
   each TB; the shares can be used, and everything stays protected.
3. When a notification says that it can be larger, **stop and start the array** once
   (*Storage › Array*). The new room is there.

A restart or a power cut in between does no harm: it goes on where it was. **Stop** on the same
page ends it, and the disk stays as large as it is.

## Good to know

- **A restart or a power cut does no harm.** The old disk stays in use, and the copy goes on
  where it was once the server is back. Leave the new disk plugged in until it is done: if the
  array runs without it, the copy has to be started again.
- The new disk has to be at least as large as the old one. Two disks sold as the same size can
  differ a little.
- The same works for a disk of the same size that is **getting worse**:
  [Replace a Failing Disk](Replace-a-Failing-Disk.md).
