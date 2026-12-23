# Replace a Failing Disk

Stay calm, and do not hurry the first step: **with parity, a failed disk has
cost you nothing yet.** Its files are still there, made from the other disks.

## First, is it really the disk?

Open **Storage › Array** and the disk's own page. A loose cable looks much like a
failed disk:

- **Link errors** that grow, and nothing else: the cable, the connector or the
  port. Shut down, change the cable, start again.
- **Reallocated**, **Pending** or **Uncorrectable** sectors that grow: the disk.
- The disk is gone altogether: try another cable and port once. If it comes
  back, the server brings it up to date by itself, often within minutes.

Until it is settled, avoid heavy use: with one parity disk, nothing covers a
second failure.

## If the disk is already missing

You need a new disk **at least as large as the old one**, and no larger than
parity if you want all of it used.

1. On **Storage › Array**, choose **Replace…** beside the missing disk.
2. If you have hot-swap bays, tick *My server has hot-swap bays*, and choose
   **Spin down and detach** for the old one. Pull out the disk **whose serial
   number is shown**: pulling the wrong one is the classic mistake. Without
   hot-swap bays, shut down first, and change the disk while the server is off.
3. Put the new disk in, and choose **Look for new disks**.
4. Choose the new disk, and **Replace and rebuild**.

The shares stay available while it is rebuilt. It takes as long as reading the
whole disk: roughly two hours for each terabyte or less. A notification tells
you when it is done.

**Keep the old disk as it is** until the rebuild is finished and a parity check
has passed. Most of it can often still be read, should a second disk give up
meanwhile.

## If it still works, but is getting worse

This is the best time to act. Choose one:

**A. Rebuild it from parity** (when you have no free slot). Shut down, change the
disk, and start. The array waits, as a disk is not found: on **Storage › Array**
choose **Start array**, confirm that it starts without that disk, then
**Replace…** as above. While it is rebuilt, one failure less is
covered.

**B. Empty it first** (safer, when the other disks have room for its files or you
can connect one more). The files are moved while the disk still protects them:

1. If you need the room, [add the new disk](Add-a-Disk.md).
2. Then empty and take out the old one: [Remove a Disk](Remove-a-Disk.md).

## If the new disk is refused

- *Not blank*: only blank disks can be chosen, so that nothing is erased by
  mistake. Wipe it first, or use `paritas replace disk2 /dev/sdX --force`, which
  destroys what is on it.
- *Too small*: two disks sold as the same size can differ a little. It must be
  at least as large as the old one.

## More disks gone than parity covers

Do not replace anything yet. If several went at once, the cause is most likely
what they share: a cable, a hub, a controller or its power. Fix that, and start
again: they come back. If the array refuses to start as disks are out of date,
read the choices there slowly. **Start without them…** gives you the other disks'
files. **Accept as it is…** takes a disk with the files it had when it dropped
out. Ask for help before either, if the files matter:
[Troubleshooting](Troubleshooting.md).
