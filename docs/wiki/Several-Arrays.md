# Several Arrays

One array is enough for most servers. A second one is for disks that are to be kept apart: SSDs beside hard disks, or important
files with two parity disks and films with one. Each array has its own parity disks, and is stopped and started by itself.

> **This is new, and in no released version yet.** Version 0.9.13 and older know of one array only: with two connected, they start none.

Is it speed or a copy of everything that you want? Then look at a [pool](Pools.md) first.

## Make One

The first array has to be started.

1. Open **Storage › Actions** and choose **Create a New Array**. Or choose **New Array…** on **Storage › Array**, under *Arrays*.
2. Give the disks their roles, as for [the first one](First-Setup.md#1-create-the-array). They are erased.
3. **Format…** its data disks on **Storage › Array**. Above the disks you choose which array is shown.

The disks are numbered on: with disks 1 to 5 in the first array, the second one begins with disk 6.

## Put a Share in It

A share is in one array. Choose it under *Where it is*, in **New share…** or **Edit…** on **Shares**. New files go there from then on.
Files that the share has already stay where they are until you choose **Move Them Here…** in its row.

One [cache](Cache.md) serves all arrays. The mover takes each file to the array of its share.

## Stop, Start and Forget

**Storage › Array** lists them under *Arrays*:

| Button | What it does |
| --- | --- |
| **Stop**, **Start** | Stops one while the others go on. Its disks leave the shares, and can be taken out. |
| **Rename…** | Gives it another name. |
| **Forget…** | Stops it, and uses it no more. What is on its disks stays. |
| **Use It Here…** | Takes in an array that is on the disks but not known here, such as from another server. |

The first array stops only together with all others, as Docker, the virtual machines and the shares count on it.

Two arrays whose disks have the same numbers cannot be used together. That can happen with disks from another server.

[Parity checks](Parity-Checks-and-Disk-Health.md), replacing, adding and changing disks are the same as with one array. The page asks which
one is meant.
