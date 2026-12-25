# Mirror Backup

Copies of your shares on another Paritas server: a friend's, or one of your own in another place.
They are encrypted before they leave your server, sent by themselves at night, and kept in versions.

> **Not all of it is there yet.** Servers can send copies and take them in, both set up on the command
> line. It has not been tried between two real servers yet, so do not rely on it alone. Getting files back
> with Paritas itself, removing old versions, and the web page are being built. Until then, make a
> [scheduled file transfer](Files-and-File-Transfer.md#a-second-copy-by-itself) too.

## What It Is For

| | Parity | [Snapshots](Snapshots.md) | Mirror Backup |
| --- | --- | --- | --- |
| A disk fails | **yes** | no | yes, but slowly |
| A file is deleted, overwritten, or encrypted by ransomware | no | **yes** | yes |
| Fire, theft, a power surge: the whole server is gone | no | no | **yes** |

- **It is for what you cannot replace:** photos, documents. A home's connection sends slowly, so the
  first copy of a large share takes days or weeks. The runs after it send only what is new.
- **It is not a way to work on the same files in two places.** The other server keeps the
  copies closed: nobody opens or changes a file there.
- **It is not a second server that takes over** when yours fails. You get your files back from it.

## Before You Begin

- Both servers need Paritas OS, with a version that has Mirror Backup.
- They have to reach each other: in the same home network, or over
  [Tailscale](Remote-Access.md) between two homes. **Do not open a port on the router for it**
  (it uses 8480).
- Agree on how much room your friend gives. Count your shares, and add some for the versions.

You trust your friend to *keep* the copies, not to keep them secret.

All commands on this page are for **Tools › Console**, or for SSH.

## On the Server That Keeps the Copies

**1. Make a share for the copies alone.** On **Shares**, choose **New share…**, call it `backups`, say, and
under *Network* leave SMB at *Not shared*. The copies lie in a folder *Mirror Backups*, which only
`root` can open. But whoever may write to the share could rename that folder, so let nobody.

**2. Take copies in**, here with 2000 GiB for all of them together:

```sh
paritas mirror receive on --share backups --room 2000
```

This installs the [package](Packages.md) that does the work, if it is not there.

Choose the share with care: once there are copies in it, they stay there.

**3. Invite the other server**, by any name that tells you whose it is:

```sh
paritas mirror receive invite "Ann's"
```

This prints a long text that begins with `paritas-mirror-1.`: the *invitation*. It has the addresses of
your server, its certificate, and a login made for that one server. It is shown this once.

- **Send it in a way that nobody else reads.** Whoever has it can send copies to your server, though not
  read any, nor get into anything else.
- It is good for one day, if nobody uses it.

`paritas mirror receive show` lists who was invited and who sends. `paritas mirror receive off` takes no more
copies in, and keeps those that are there. `paritas mirror receive end "Ann's"` ends it for one server. Its
copies stay, unless you add `--delete --yes`.

> Think before you delete. After a fire at your friend's, yours may be the last copy there is.

## On the Server That Sends

**1. Accept the invitation.** Paste the whole text when it asks for it, as one line, and press Enter:

```sh
paritas mirror accept
```

Your server looks for the other one, checks that it is the one of the invitation, and makes it ready.

**2. Write down the key**, and type it back. [Why](#the-key) is told below. Nothing is sent before that.

```sh
paritas mirror key
paritas mirror key --enter
```

**3. Choose the shares.** This one is sent every night at two, and now for the first time:

```sh
paritas mirror send photos --at 02:00 --now
```

`--days sat,sun` chooses the days. `--limit 1000` sends at most 1000 KiB a second, so that the rest of the
home can go on using the connection. If you send to more than one server, `--to` says which.

**4. Look how it went:** `paritas mirror show`, and `paritas mirror versions photos` for the versions that are
there. You are told when a run fails.

Each run copies the share as it was at one moment, from a snapshot that is removed afterwards. Disks with
ext4 have none: there, files that change during the run may be caught half-way. A run that is cut short goes
on from there the next time.

## The Key

Your server makes one key, and encrypts every copy with it. It looks like this, with seven groups of
four letters and digits:

```
0000-0000-0000-0000-0000-0000-00VM
```

**Without the key, nobody can read the copies: you neither.** There is no other way in, and nobody who
could help, not your friend and not the Paritas project.

Your server keeps the key too, so that it can send by itself. But the copies are for the day on which that
server is gone, and the key on it with it. So write it down, and keep it **somewhere else than the
server**: on paper at another place, or in a password manager that you can open without your home.

**That is why you have to type it back** before the first copy is sent. A key that was only looked at is
soon forgotten, and one letter copied wrong is found now, not after the fire.

- The letters I, L, O and U are never in it, as they are easily read as others. A mistyped key is
  almost always noticed.
- While your server works, `paritas mirror key` shows the key again.
- **The key is in the [backups of the settings](The-Boot-Drive.md#backups-of-the-settings), too.** Do not keep
  such a backup with the friend who has your copies: they could read them then.

## What Your Friend Can See

| They see | They do not see |
| --- | --- |
| how much room the copies take | what is in the files |
| when something was sent, and how much | names of files and folders |
| the name they gave your server | the key |

Your server can only *add* copies there. It cannot change or remove what it sent before. So
ransomware or a burglar on your server cannot destroy the copies. Your friend can delete them, and
nobody else's server sees yours.

This also means that the copies only grow. How old versions will be removed is not decided yet.

## If a Server Is Lost

**Your friend's server is lost.** Your files are all still with you. Accept a new invitation, from the
server that comes in its place or from another one. The first copy is made anew.

**Only your USB drive is lost.** Make a [recovery drive](The-Boot-Drive.md#the-drive-failed). The settings
come back from the array's disks, with the key and the other server in them.

**Your server is lost, and you have a backup of its settings.** Put it on the new server with a
recovery drive. It knows the key and the other server again, and `paritas mirror versions` lists what is
there. *Getting the files back with Paritas is not there yet:* until then, do it as below.

**Your server is lost, and you have only the key.** That is enough. Your friend's server gives you the
folder with your copies, and restic opens it with the key, as below.

## Read the Copies Without Paritas

The copies are made with [restic](https://restic.net/), a free backup program for Linux, Windows and macOS,
in a format that is documented. So they do not depend on Paritas: with restic and the key, any computer can
read them.

**1. Get the folder.** The copies of each server are in a folder of their own, named as
`paritas mirror receive show` names it beside the server (`m` and 16 letters and digits). Your friend connects a
USB disk with exFAT, which every computer reads, chooses **Mount to browse** on **Storage › Unassigned
Disks**, and copies the folder in **Tools › Console**. Here the disk is called `USB`:

```sh
cp -r "/mnt/user/backups/Mirror Backups/m0123456789abcdef" /mnt/disks/USB/
```

Do the rest at a computer of your own, not at your friend's: a key typed there is no secret any more.

**2. See what there is.** Install restic, and open the folder on the disk. It asks for a
password: that is the key, **exactly as it was shown, in capitals and with the hyphens**. (On Windows, the
folder is `E:\m0123456789abcdef`, say.)

```sh
restic -r /media/USB/m0123456789abcdef snapshots
```

It lists the versions, each with its time and the tag `share=` with the name of the share.

**3. Get files back:** the newest version of the share `photos`, or any other by its ID in the list.

```sh
restic -r /media/USB/m0123456789abcdef restore latest --tag share=photos --target restored
restic -r /media/USB/m0123456789abcdef restore 68b14297 --target restored
```

The files are then in `restored/share`.

**Try it once** while all is well, with one small share. A backup that was never read back is a hope.
