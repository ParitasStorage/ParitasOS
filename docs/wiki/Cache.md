# Cache

A cache is a fast disk, an SSD, that takes new files first. Later the *mover*
moves them to the array. Writing is then as fast as the SSD, and the hard disks
can sleep during the day.

> **Files on the cache are not protected** until they are moved: it is a single
> disk. Do not use it for what you cannot afford to lose on its first day.

## Make one

1. Open **Storage › Cache** and choose **Make a cache…**. The disk is erased.
2. In a share's settings (**Shares**, **Edit…**), choose how it uses the cache:

| Choice | Good for |
| --- | --- |
| Not used | What matters most: straight to the array. |
| New files to the cache first, moved by the mover | Most shares. |
| Kept on the cache only | Scratch files. Never protected by parity. |
| Kept on the cache, its files on the data disks brought over | App data that should be fast. |

The mover runs every day at the time you choose, or when you press **Move now**.

## Stop using it

**Stop using it…** on the same page. Run the mover first, so that nothing is left
on it: files still there stay on the disk, and leave the shares.
