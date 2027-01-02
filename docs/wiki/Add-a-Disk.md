# Add a Disk

More room for files, without moving anything.

**Before you start**

- The new disk is no larger than the parity disk. Otherwise
  [change parity for a larger disk](Move-to-Larger-Disks.md) first, or accept that
  the rest is not used.
- No disk is missing, being rebuilt, or being changed for another.
- Nothing you need is on it: it is erased. (To only erase a disk, choose **Erase…** beside it on
  **Storage › Unassigned Disks**.)

Consider letting a new disk test itself first. It takes hours, and finds many a
disk that would fail in its first weeks. In **Tools › Console**:

```sh
smartctl -t long /dev/sdb     # starts it, and says how long it takes
smartctl -l selftest /dev/sdb # the result, afterwards
```

Instead of `/dev/sdb`, write the name that **Storage › Unassigned Disks** shows for the new disk under *Device*.
What follows a `#` is only a remark. The test changes nothing on the disk.

The shares stay in use the whole time.

**The easiest way: Storage › Actions › Add a Disk.** It leads you through all of it. What it does is
this:

## Steps by hand

1. Put the disk in. With hot-swap bays the server can stay on: on **Storage ›
   Unassigned Disks**, choose **Look for new disks**. Otherwise [turn the server
   off](UPS-and-Power.md#turn-the-server-off), connect it, and start again.
2. Open **Storage › Array › Assignment**. In the empty slot at the end (*Disk 4 (empty)*,
   say), choose the new disk. Check its model and serial number.
3. Tick the box to erase it, if it is not blank, and choose **Add as disk 4**.
4. On **Storage › Array**, choose **Format…** for the new disk. In an [encrypted](Encryption.md) array it is encrypted like the others.

![Assignment: the new disk is chosen in the empty slot and added, and is folded in](images/add-disk.webp)

It can be used right away. In the background it is *folded in*: added to
parity, piece by piece. **The files on the new disk are protected once that is
done**; those on the others are protected the whole time.

## Will shares use it?

A share set to *All disks, including ones added later* does. One with chosen disks
has to be told: **Shares**, the share's **Edit…**, *May use*. Files already there
stay where they are.

## A second parity disk

**Storage › Actions › Add a Second Parity Disk**, or by hand the same way, in the slot *Parity Q (empty)*. It must be at least as large as the
largest data disk. It is computed in the background; until then, the array
survives as many failures as before, not more. Up to six are possible, by hand.

## On the command line

The disk's name is the one under *Device*, as above. Be sure of it: it is erased.

```sh
paritas add /dev/sdb --erase        # with --parity: as a parity disk
paritas status
paritas format disk4
```
