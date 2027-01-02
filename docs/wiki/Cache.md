# Cache

A cache is a fast disk, an SSD, that takes new files first. Later the *mover*
moves them to the array. Writing is then as fast as the SSD, and the hard disks
can sleep during the day.

> **Files on the cache are not protected by parity** until they are moved. On one disk,
> do not use it for what you cannot afford to lose on its first day. On two disks that
> mirror each other, either may fail.

## Make one

**Storage › Actions › Add a Cache** leads you through it. By hand:

1. Open **Storage › Array › Cache** and choose **Make a cache…**. The disk is erased. With a second
   disk under **Mirror it on**, everything on the cache is on both. **Encrypt it** is for a server with
   [encrypted disks](Encryption.md). It cannot be done later.
2. In a share's settings (**Shares**, **Edit…**), choose how it uses the cache:

| Choice | Good for |
| --- | --- |
| Not used | What matters most: straight to the array. |
| New files to the cache first, moved by the mover | Most shares. |
| Kept on the cache only | Scratch files. Never protected by parity. |
| Kept on the cache, its files on the data disks brought over | App data that should be fast. |

A share in a [pool](Pools.md) does not use the cache.

The mover runs every day at the time you choose, or when you press **Move now**.

## Two disks

- **Mirror it…** adds a second disk to a cache that is on one, if its filesystem is Btrfs. Every
  cache with a mirror is.
- One of the two failed or is gone? The cache goes on, and you are told. Put it back, or choose
  **Mirror it…** with another disk of the same size or larger: it is filled from the other.
- **Replace a disk…** changes one that works, for example when it has errors.

Do not start the server with only the disk that was away: Paritas refuses it, as it has older files.

A cache with XFS or ext4 cannot be mirrored. Set the shares not to use it, run the mover, stop using
it, and make it anew on two disks.

## Stop using it

**Stop using it…** on the same page. Run the mover first, so that nothing is left
on it: files still there stay on the disk, and leave the shares.
