# Add a Disk

More room for files, without moving anything.

**Before you start**

- The new disk is no larger than the parity disk. Otherwise
  [change parity for a larger disk](Move-to-Larger-Disks.md) first, or accept that
  the rest is not used.
- No rebuild or parity check is running, and no disk is missing.
- Nothing you need is on it: it is erased.

Consider letting a new disk test itself first. It takes hours, and finds many a
disk that would fail in its first weeks. In **Tools › Console**:

```sh
smartctl -t long /dev/sdX     # starts it, and says how long it takes
smartctl -l selftest /dev/sdX # the result, afterwards
```

**The easiest way: Storage › Actions › Add a Disk.** It leads you through all of it, and stops and
starts the array for you. What it does is this:

## Steps by hand

1. Put the disk in. With hot-swap bays the server can stay on: on **Storage ›
   Unassigned Disks**, choose **Look for new disks**. Otherwise shut down, connect
   it, and start again.
2. Open **Storage › Array › Assignment** and choose **Stop the array**. The shares are
   away for a minute.
3. In the empty slot at the end (*Disk 4 (empty)*, say), choose the new disk.
   Check its model and serial number.
4. Tick the box to erase it, if it is not blank, and choose **Add as disk 4**.
5. The array starts by itself. On **Storage › Array**, choose **Format…** for the
   new disk.

![Assignment: the array is stopped, the new disk chosen in the empty slot and added; the array starts, and the disk is folded in](images/add-disk.webp)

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
survives as many failures as before, not more.

## On the command line

```sh
paritas stop
paritas add /dev/sdX --erase        # with --parity: as a parity disk
paritas status
paritas format disk4
```
