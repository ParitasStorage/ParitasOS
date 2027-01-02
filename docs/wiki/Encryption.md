# Encryption

Whoever gets hold of a disk can read it: one that is sent in under warranty, sold, or stolen. An encrypted disk is of no
use to anyone without your passphrase. It is on **Storage › Encryption**.

> **It is new, and in no released version yet.** It is on the development branch only. It has not been tried on
> real disks yet, so do not let it hold your only copy of anything.

| I want to… | |
| --- | --- |
| know whether I need it | [Go there](#what-it-protects-against) |
| encrypt my disks | [Go there](#set-it-up) |
| encrypt an array that has files already | [Go there](#an-array-that-has-files) |
| unlock the server after a start | [Go there](#unlock-the-server) |
| change the passphrase, as I forgot it or someone knows it | [Go there](#change-the-passphrase) |
| deal with a disk that does not open | [Go there](#a-disk-does-not-open) |
| read a disk in another computer | [Go there](#read-a-disk-without-paritas) |

## What It Protects Against

| | Protected? |
| --- | --- |
| A disk is sent in, sold, thrown away or stolen | **Yes** |
| The whole server is stolen, and was turned off on the way | **Yes** |
| Someone takes or uses the server while it runs and is unlocked | No |
| Someone logs in to the server, or opens a share with a password | No |
| An app in a container reads the files you gave it | No |
| Ransomware on your computer overwrites files in a share | No: see [Snapshots](Snapshots.md) |
| A disk fails, or files are deleted | No: encryption is no backup |

- Once the server is unlocked, all its encrypted disks are open until the array stops.
- **The USB drive is not encrypted.** It holds your settings, such as the names of shares and users. Its copies of the
  disks' keys are of no use without the passphrase or the recovery key.

**The cache and pools** can be encrypted as well, with the same passphrase. Beside an encrypted array, a new cache always is, as new files
wait there. For a pool you choose: one that is not encrypted can be read by whoever has its disks, and so can all that Docker and virtual machines
keep in it. From a stolen cache or pool disk it can still be seen how full it is, but not with what.

## What It Asks of You

**The passphrase has to be typed in after every start**, also after an update, and after a power cut at night.
Until then there are no shares, no containers and no virtual machines, wherever they are kept. If your home
depends on the server while you are away, think about that first. A [UPS](UPS-and-Power.md) helps with short power cuts.

**Without the passphrase and without the recovery key, the files are gone for good.** There is no other way in. Nobody can
bring them back, not even the Paritas project.

### A Good Passphrase

One passphrase opens all encrypted disks of the server. Whoever has a disk can try as many as they like, so it has to be long.

- Take **five words or more** that have nothing to do with each other, or with you. **Suggest Random Words** gives you six,
  which is the best you can do. `example lantern seven turnip gravel` shows what one looks like: do not use this one.
- No line from a song or a book, no names, no birthdays, and none that you use elsewhere.
- Plain letters are best. Others can be hard to find on the keyboard of another computer.

Paritas refuses one that has fewer than 12 characters, has digits only (if fewer than 24), repeats itself, is mostly characters in a
row such as `12345`, or begins or ends with a space. It cannot tell whether your words are easily guessed.

### The Recovery Key

Your server makes it when you choose the passphrase. It opens the disks as well, should you forget the passphrase. It looks like
this, with seven groups of four letters and digits:

```
0000-0000-0000-0000-0000-0000-00VM
```

- **It is shown once.** Write it down or print it, and keep it **away from the server**: with your papers in another place, or in a
  password manager that you can open without the server.
- You have to type it back before it is used. A letter copied wrong is found now, not on the day you need it.
- The letters I, L, O and U are never in it. Small letters, and spaces instead of the hyphens, are understood on the server.
- Whoever has it can open your disks. Keep it as safe as the passphrase.

It is not the key of [Mirror Backup](Mirror-Backup.md#the-key), though it looks the same. Write on the paper which is which.

## Set It Up

**All data disks of an array are encrypted, or none.** A disk is encrypted when it is formatted, and that is for empty disks: what
is on it is lost. So the best time is when the array is new. If yours has files, choose the passphrase as in step 1, and go on with
[An Array That Has Files](#an-array-that-has-files) instead of step 2.

**Had the disks files on them before?** Encrypting does not overwrite those: with the right tools, they could still be read. Before you
put such a disk into the array, data or parity, overwrite all of it in **Tools › Console**. Everything on it is lost, and it takes
hours. Instead of `/dev/sdX`, write the name that **Storage › Unassigned Disks** shows. Compare the serial number first:

```sh
shred -n 1 /dev/sdX
```

### 1. Choose the Passphrase

1. Open **Storage › Encryption**, and choose **Choose a Passphrase…**.
2. Type it twice, and choose **Next**.
3. The recovery key is shown. Write it down or **Print** it, then choose **I Have Written It Down**.
4. Type the key as you wrote it down, and choose **Use It**.

Nothing is encrypted yet. That is the next step.

### 2. Format the Disks

1. Make the array, if there is none yet: [First Setup](First-Setup.md).
2. On **Storage › Array**, choose **Format…** beside a data disk.
3. Tick **Encrypt it**. Type the disk's name to confirm, and choose **Format**.
4. Do the same for the other data disks. *Encrypt it* is ticked there by itself, and stays so.

If *Encrypt it* cannot be ticked, the text below it says why: the server needs the passphrase first, or another disk of the array is
not encrypted.

Parity disks are not formatted. They give nothing away: parity is made from what is encrypted already. A disk that you
[add](Add-a-Disk.md) later is encrypted like the others.

**Storage › Encryption** now lists the disks, each *Open* or *Locked*. Then try it once while the array is still empty: restart, and
unlock with what you wrote down.

### 3. The Cache and Pools

Both are encrypted when they are made, and not later: tick **Encrypt it** where you
[make the cache](Cache.md) or [a pool](Pools.md). Beside an encrypted array it is ticked already, and for a cache it stays so. Disks that you
put into them later are encrypted by themselves.

If there is a cache that is not encrypted, no data disk is encrypted: have the mover take its files to the array, [stop using
it](Cache.md#stop-using-it), and make it anew once the array is encrypted.

### An Array That Has Files

Your server can do it, one data disk after the other: it moves the files of a disk to the others, encrypts it, and uses it again. Then
comes the next one. The array can be used the whole time.

> **This is the newest part of all.** It moves every file you have. Have a copy of what matters elsewhere before you begin.

**Before you start:**

- There are at least two data disks, and the others have room for the files of the emptiest one. Otherwise [add a
  disk](Add-a-Disk.md) first.
- No disk is missing, and nothing is being rebuilt or emptied.
- A cache that is not encrypted is not used any more, as said above.
- **Earlier versions of files are lost**: the [snapshots](Snapshots.md) on these disks. So is what *Undo* in the File Explorer could
  still bring back.
- Docker and virtual machines keep their data on one disk, and that one cannot be emptied meanwhile. Choose another place for it
  (**Docker › Docker Settings**, **VMs › VM Settings**), such as a pool. Later, a data disk that is encrypted already will do, too.

Then:

1. [Choose the passphrase](#1-choose-the-passphrase), or unlock the server.
2. On **Storage › Encryption**, under *An Array That Has Files*, choose **Encrypt the Array…**.
3. Leave **Overwrite what was on each disk** ticked. Without it, it takes about half the time, but old files can still be found on a
   stolen disk until new ones take their place.
4. Choose **Encrypt the Array**.

It takes hours for each disk. The page shows which one it is at, what is done and what is still to come. You are told when all of it is encrypted.

- **A restart or a power cut** only makes it take longer. It goes on where it was, once the server has its passphrase again.
- **It waits** while a disk is missing, a rebuild runs, or the passphrase has to be given. The page says for what.
- **If it does not go on**, you are told, and the page says why: a file was in use the whole time, there is no room, or a disk has files that are in no share. See
  to that, and choose **Go On**. No disk is encrypted before its files are found to be gone from it.
- **End It** stops it while files are being moved. The disks that are encrypted stay so, and the others stay as they are. The array is then
  encrypted in part only: choose **Encrypt the Array…** again to finish it. While a disk is being encrypted, it cannot be ended.
- Meanwhile no disk can be emptied by hand, and no share moved to another array.

## Unlock the Server

After a start you are told that *The server waits for its passphrase*, by email or push as well if you set up
[notifications](Notifications.md).

1. Open the web page and log in. The password of the page is not the passphrase.
2. On **Storage › Encryption**, type the passphrase or the recovery key, and choose **Unlock**.

It takes a few seconds, then the shares come back, and Docker and the virtual machines start. Or in **Tools ›
Console**, or over SSH:

```sh
paritas unlock
```

- From away, you need a way to the web page that does not run on the server's own containers or machines, as these wait too: see
  [Remote Access](Remote-Access.md).
- While it is locked, the web page, disk health, parity checks and rebuilds work.
- The server keeps the passphrase in memory until the array stops. **Stop array** locks the disks, and the next start
  asks again.
- After a crash of the Paritas service alone, the disks can still be open. Everything goes on then, and the page shows **Give the
  Passphrase…**. It is only needed before another disk is encrypted.

### A Server That Starts by Itself

If nobody is there to type the passphrase after a power cut, the USB drive can keep a key: **Start by Itself…** on **Storage ›
Encryption**. Think about what you give up for it:

| Stolen, or given away | With the passphrase | With a key on the USB drive |
| --- | --- | --- |
| A disk alone | Safe | Safe |
| A disk and the USB drive, or a copy of it | Safe | **Can be read** |
| The whole server | Safe | **Can be read** |

**Ask for the Passphrase at Each Start…** takes the key away. An old [copy of the USB drive](The-Boot-Drive.md) still has one: erase it, and make [a new
recovery key](#a-new-recovery-key), which ends it for good. The key is not in the backups of the settings.

## Change the Passphrase

1. Unlock the server. If you forgot the passphrase, use the recovery key for that.
2. On **Storage › Encryption**, choose **Change the Passphrase…**.
3. Type the one you have, or the recovery key, and the new one twice. Then **Change**.

It takes a few seconds for each disk, as no file is written anew. The recovery key stays as it is. If the answer names a disk
that was left out, do it again. A disk that was away gets the new passphrase when it is opened next.

### A New Recovery Key

For when the old one was lost, or seen by someone: **New Recovery Key…** on the same page. It takes the passphrase, and
every encrypted disk has to be open. Write the new key down, and type it back. Until you have done that, the old one stays valid;
after that, it opens your disks no more.

### If Someone Knows the Old One

Change what they know: the passphrase, the recovery key, or both. But **old backups of the settings** still have the old copies of the disks'
keys. Someone with such a backup, the old passphrase or key that goes with it, *and* one of your disks can still read that disk. So
delete the backups that you downloaded, or had sent to another computer, and download a new one.

## When a Disk Fails

Do the same as without encryption: [Replace a Failing Disk](Replace-a-Failing-Disk.md). **A rebuild needs no passphrase**, and works while
the server is locked. The new disk is not formatted. It becomes what the old one was: encrypted, with the same passphrase and recovery key.

The old disk can be sent in as it is. Nobody can read what was written to it encrypted.

## A Disk Does Not Open

The first 3 MiB of an encrypted disk, its *header*, hold what the passphrase opens. If they are damaged, the whole disk cannot be read,
even with the right passphrase. Parity does not help if the damage was written through the array. So the USB drive has a copy of each
header, and the backups of the settings have them too.

> **Do not erase the disk.** Its files are lost by that, and the copy of the header with them.

1. Unlock the server. The other disks open.
2. On **Storage › Encryption**, choose **Restore Its Header…** beside the disk, type the passphrase or the recovery key, and
   **Restore**. The files behind the header are not touched.

Or with the command, where the disks of the cache and pools are called as **Storage › Encryption** lists them, such as `"Fast 2"`:

```sh
paritas encryption restore-header disk2
```

It refuses if the disk can be opened as it is, if there is a filesystem on it that is not encrypted, or if the USB drive has no copy. The
page says *The boot drive has no copy of its header* beside a disk that has none. A copy is made again when the disk is next
unlocked.

### If the USB Drive Fails

The passphrase and the recovery key open the disks without the old drive. But the backups of the settings on the disks are now encrypted
with them, so a [recovery drive](The-Boot-Drive.md#the-drive-failed) cannot find them by itself. **Download a backup** on **Settings › Boot
Disk** now, and after each change of the passphrase or the key. Keep it away from the server: the installer can put it on the new drive.

Without such a backup, choose a password on the new drive's web page, unlock the disks, and look for the backups on **Settings › Boot
Disk**. Until the settings are back, the new drive can open encrypted disks, but not format another one encrypted.

## Read a Disk Without Paritas

An encrypted data disk can be opened in another Linux computer, one disk at a time, with the program `cryptsetup`. The files are on
the disk's second partition. Instead of `sdX`, write the name the disk has there, as `lsblk` shows it:

```sh
cryptsetup open --readonly /dev/sdX2 mine
mkdir -p /mnt/mine
mount -o ro /dev/mapper/mine /mnt/mine
```

It asks for a passphrase. The recovery key works too, **exactly as it was shown, in capitals and with the hyphens**. When you are done:

```sh
umount /mnt/mine
cryptsetup close mine
```

Only read from it: parity does not know of what is written there. Do not do this on the Paritas server itself.

## On the Command Line

| Command | What it does |
| --- | --- |
| `paritas encryption` | Whether the server has a passphrase or waits for it, and each encrypted disk. |
| `paritas encryption setup` | Choose the passphrase, and get the recovery key. |
| `paritas format disk1 --encrypt` | Format a data disk encrypted. |
| `paritas encryption convert` | Encrypt an array that has files. `go-on` instead of `convert` goes on after a problem, `end-convert` ends it. |
| `paritas pool create Fast /dev/sdX /dev/sdY --encrypt` | Make an encrypted pool. `paritas cache set` takes `--encrypt` too. |
| `paritas unlock` | Open the disks. |
| `paritas encryption change-passphrase` | Take another passphrase. |
| `paritas encryption renew-key` | Make another recovery key. |
| `paritas encryption restore-header disk2` | Put the copy of a damaged header back. |

They ask for the passphrase. It is never part of the command, where other programs could read it. The whole reference:
[docs/cli.md](https://github.com/ParitasStorage/Paritas/blob/main/docs/cli.md).

## How It Is Encrypted

With what Linux itself has for it; nothing was invented for Paritas.

- **LUKS2**, the usual format for encrypted disks in Linux, under the filesystem of each data disk, and of each disk of the cache and of a pool.
- **AES-256 in XTS mode.** Programs often show it as `aes-xts-plain64` with a key of 512 bits, as XTS takes two keys of 256.
- **Argon2id** between your passphrase and the disk's key. It makes each guess slow.
- Each disk has a random key of its own. The passphrase and the recovery key only open that key, so both can be changed without writing
  the files anew.

It keeps files secret. It does not notice if someone changed the encrypted data on a disk.

A processor with AES built in (*AES-NI*) is much faster at it. How fast an encrypted array with parity is has not been measured yet.

## What Is Missing Today

- **A key in the board's TPM.** A server can start by itself only with a key on the USB drive.
- **Encrypting a cache or a pool that is there already.** It has to be made anew.
- **Single encrypted shares**, with a passphrase of their own.
