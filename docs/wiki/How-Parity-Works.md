# How Parity Works

## Data disks hold your files

Each data disk has a filesystem of its own with whole files on it. A share shows
the disks' folders as one, but any single file lies on one disk. So:

- Reading or writing a file needs that disk only (and parity, for writing). The
  others can be spun down.
- If more disks fail than parity covers, you lose the files on those disks and
  *not* on the others.
- A data disk taken out can be read on any Linux computer.

## Parity disks hold the sum

A parity disk holds no files. At each place it keeps a kind of sum over that
place on every data disk. When one disk is missing, what was on it follows from
the sum and the other disks, so its files stay available: slower, and without
protection until the disk is replaced.

| Parity disks | Disks that may fail at once |
| --- | --- |
| P | 1 |
| P and Q | 2 |
| up to six | as many as there are |

With more than about six data disks, or very large ones, two parity disks are
worth it: a rebuild reads every other disk from end to end, and that is when a
second weak one shows. A third is for arrays of twenty disks and more.

## Sizes

- A parity disk must be at least as large as the largest data disk.
- Data disks can have any size up to that. A larger one is used only as far as
  the parity disk reaches.
- The room for files is the sum of the data disks. Parity adds none.

*Example:* one 12 TB parity disk with data disks of 12, 8 and 4 TB gives 24 TB
for files, and any one of the four may fail.

## What parity does not do

**Parity is not a backup.** Delete a file, and parity is updated with it: the
file is gone. The same goes for ransomware, a mistake, theft, fire and a power
surge. Keep another copy of what you cannot replace, best in another place: by a
[scheduled file transfer](Files-and-File-Transfer.md#a-second-copy-by-itself), or encrypted on another
Paritas server with [Mirror Backup](Mirror-Backup.md). [Snapshots](Snapshots.md) undo a mistake, and are no backup either.

## The words on the page

| The page says | It means |
| --- | --- |
| Protected | Every disk is there, and parity covers all of them. |
| Degraded | A disk is missing or being rebuilt; one more may still fail. |
| Unprotected | The next disk to fail loses its files. Act now. |
| Folding in | A new disk is being added to parity, piece by piece. |
| Missing | A disk is not used by the array. Its files are made from the others. |
