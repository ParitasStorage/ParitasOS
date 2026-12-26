# Mirror Backup

Copies of your shares on another Paritas server: a friend's, or one of your own in another place.
They are encrypted before they leave your server, sent by themselves at night, and kept in versions.
It is on **Tools › Mirror Backup**.

> **It is new.** It has not been tried between two homes yet, so do not let it be your only copy of
> what you cannot replace.

| I want to… | |
| --- | --- |
| keep my copies at a friend's | [Go there](#keep-your-copies-at-a-friends) |
| keep a friend's copies here | [Go there](#keep-a-friends-copies-here) |
| get files back | [Go there](#get-files-back) |
| know what "Much of these copies was removed" means | [Go there](#much-of-these-copies-was-removed) |
| begin again: my server is lost | [Go there](#your-server-is-lost) |

## What It Is For

| | Parity | [Snapshots](Snapshots.md) | Mirror Backup |
| --- | --- | --- | --- |
| A disk fails | **yes** | no | yes, but slowly |
| A file is deleted, overwritten, or encrypted by ransomware | no | **yes** | yes |
| Fire, theft, a power surge: the whole server is gone | no | no | **yes** |

- **It is for what you cannot replace:** photos, documents. A home's connection sends slowly, so the
  first copy of a large share takes days or weeks. The runs after it send only what is new or changed.
- **It is not a way to work on the same files in two places.** The other server keeps the
  copies closed: nobody opens or changes a file there.
- **It is not a second server that takes over** when yours fails. You get your files back from it.

You trust your friend to *keep* the copies, not to keep them secret.

## Before You Begin

- Both servers need Paritas OS, with a version that has *Mirror Backup* under **Tools**.
- They have to [reach each other](#how-two-homes-reach-each-other).
- Agree on how much room your friend gives. **Shares › Count sizes** tells how large yours are; add
  some for the versions.

## Keep Your Copies at a Friend's

Your friend begins, with [the next part](#keep-a-friends-copies-here), and sends you an *invitation*: a
long text that begins with `paritas-mirror-1.`

On your server, on **Tools › Mirror Backup**, under *Copies of This Server*:

1. Choose **Enter an Invitation…**, paste the whole text, and **Connect**. Your server looks for the
   other one, checks that it is the one of the invitation, and makes it ready.
2. The page shows [**the key**](#the-key). Write it down or **Print** it, choose **I Have Written It
   Down**, and type it back. Nothing is sent before that.
3. Choose **Send a Share…**: the share, the days and the time, how fast it may send at most, and which
   [old versions](#old-versions) are kept. 1000 KiB a second, for example, leaves the rest of the home
   something of the connection.
4. **Send Now** begins at once, instead of at the next time.

The page shows for each share when it is sent next, and how it went last. You are told when a run fails. If the
server was off at that time, the share is sent once it is back.

- Each run sends the share as it was at one moment, from a snapshot that is removed afterwards. Disks with
  ext4 have none: there, files that change during the run may be caught half-way.
- A long first copy may be interrupted, by a restart or a bad line. It goes on from there. The first copy of a
  large share is sent in parts. In the list of versions these are marked *a part*, and only have some of
  the share.
- A share that holds the copies of others is not sent on. Keep the two apart.
- While the files of a disk are away from the shares, as when it does not mount or is being checked, nothing is
  sent: they would seem to be deleted.

## Keep a Friend's Copies Here

On **Tools › Mirror Backup**, under *Copies of Other Servers*:

1. First make a share for the copies alone: **Shares › New share…**, call it `backups`, say, and leave SMB at
   *Not shared*. The copies lie in a folder in it that only the system can open. But whoever may write to the
   share could rename that folder, so let nobody.
2. Choose that share, and the room that all copies together may take. Choose the share with care: once there
   are copies in it, they stay there. Then **Take Copies In**.
3. Choose **Invite a Server…**, and give a name that tells you whose it is. *It may remove its old copies once
   a month* is ticked: leave it so, or the copies only grow. [More about that](#old-versions). **Make the
   Invitation** shows a long text. It is shown this once.
4. Send that text to your friend, **in a way that nobody else reads**. Whoever has it can send copies to your
   server, though not read any, nor get into anything else. It is good for a day.

The list shows who was only invited, who sends, and when the last copy came. **End…** ends it for one server. Its copies stay, unless
you tick that they are deleted too.

> Think before you delete. After a fire at your friend's, yours may be the last copy there is.

**Shares › Count sizes** tells how much room the copies take. This is
all that can be seen of them, even by looking into their folder:

| You can see | You cannot see |
| --- | --- |
| how much room the copies take | what is in the files |
| when something was sent, and how much | names of files and folders |
| the name you gave the server | the key |

A server can only *add* copies. It cannot change or remove what it sent before, but for once a month if you allow
it, nor see those of another. So ransomware or a burglar on your friend's server cannot destroy the copies that are
with you.

## Old Versions

Each run makes a new version. Which of them stay is chosen where the share is sent
(**Send a Share…**, or **Change…** later), under *Old versions*:

| Choice | What stays |
| --- | --- |
| A month of days, 12 weeks, 2 years of months | One version for each of the last 30 days, each of the last 12 weeks, and each of the last 24 months |
| A week of days, 8 weeks, 6 months | The same, for less room |
| Keep all of them | Every version |

The newest version always stays, however old it is.

**Who keeps the copies decides whether any are removed.** It is asked when a server is invited, and can be changed
at each server in the list: **Let It Remove Old Copies**, or **Keep All Its Copies**. If it is allowed, the
server that sends removes its old versions by itself, once a month, right after a copy.

That is the one moment at which a burglar on that server could remove everything. So the server that keeps the
copies keeps the state before, too, until the next time. **What was removed therefore takes room for a month
more**: do not expect the disk to be emptier the next day.

### Much of These Copies Was Removed

You keep the copies of a friend, and are told that *much of these copies was removed*. This means that more than half
of them is gone, or all versions, or what they cannot be opened without. Your friend may have meant it, after deleting a
large share for example. Or someone broke in there, and wants the copies gone.

1. **Ring your friend.** Do not ask by mail or message: if someone broke in, the answer may come from them.
2. *Your friend did that:* choose **That Is Right**.
3. *Your friend did not, or cannot be reached:* choose **Bring Them Back**. All copies are there again as they
   were before, with what came since.

There is no hurry. Nothing more is removed until you choose. After **Bring Them Back**, that server removes nothing until
you allow it again. If there was a break-in, your friend has to clean the server first; then give it a **New
Invitation…**, which ends the old login.

## The Key

Your server makes one key, and encrypts every copy with it. It looks like this, with seven groups of
four letters and digits:

```
0000-0000-0000-0000-0000-0000-00VM
```

**Without the key, nobody can read the copies, not even you.** There is no other way in, and nobody who
could help, not your friend and not the Paritas project.

Your server keeps the key too, so that it can send by itself. But the copies are for the day on which that
server is gone, and the key on it with it. So write it down, and keep it **somewhere else than the
server**: on paper at another place, or in a password manager that you can open without your home. Never
give it to the friend who keeps the copies.

**That is why you have to type it back** before the first copy is sent. A key that was only looked at is
soon forgotten, and one letter copied wrong is found now, not after the fire.

- The letters I, L, O and U are never in it, as they are easily read as others. A mistyped key is
  almost always noticed.
- While your server works, **Show the Key…** shows it again.
- The key is in the [backups of the settings](The-Boot-Drive.md#backups-of-the-settings) on your disks, and in
  one that you download. Do not give such a backup to the friend who has your copies. It is left out of
  settings that a [scheduled transfer](Files-and-File-Transfer.md#a-second-copy-by-itself) sends to another
  computer.

## Get Files Back

1. On **Tools › Mirror Backup**, choose **Get Files Back…**
2. Choose the version, by its share and its time. One marked *a part* does not have all of the share. For one file or folder only, give its place in the
   share, such as `holiday/beach.jpg`.
3. Choose the share they go into, and **Get Them Back**.

They are put in a new folder there, called *Restored* and the version's name. **Nothing that is there is
overwritten.** Move them where they belong in the [File Explorer](Files-and-File-Transfer.md), which also shows
how far it is, under *Transfers*. That can take days, and you are told when it is done.

**Try it once** while all is well, with one file. A backup that was never read back is a hope.

## If a Server Is Lost

### Your Server Is Lost

You need the key from your paper, and your friend.

1. Set up the new server as [a new one](First-Setup.md): the array, and at least one share.
2. *Your friend*, on **Tools › Mirror Backup**, chooses **New Invitation…** beside the name of your old server.
   (Not **Invite a Server…**: that would make a new, empty place.) The old login ends with it. Your friend sends
   you the text.
3. *You*, on the new server's **Tools › Mirror Backup**, choose **I Have a Key Already…**, and type the key.
   **Do this before you enter the invitation.**
4. Then **Enter an Invitation…**, with the new text.
5. [Get your files back](#get-files-back), share by share.
6. Choose **Send a Share…** again for each, so that the copies go on.

**You have a backup of the old server's settings, too?** A [recovery drive](The-Boot-Drive.md#the-drive-failed)
made with it brings back the shares' settings, the users, the key and your friend's server. Make the array, and
get your files back: no new invitation is needed. If that backup is one that was *sent by a scheduled transfer*, the key is not in it:
the page says so, and **Enter the Key…** is all that is missing.

### Only Your USB Drive Is Lost

Make a [recovery drive](The-Boot-Drive.md#the-drive-failed). The settings come back from the array's disks, with
the key and your friend's server in them.

### Your Friend's Server Is Lost

Your files are all still with you. Choose **Forget…** beside that server, and enter an invitation from the one that
comes in its place, or from somebody else. The first copy is made anew, with the same key.

## How Two Homes Reach Each Other

In one home there is nothing to do. Between two homes, use [Tailscale](Remote-Access.md), a private network
that needs no change to the router. **Do not open a port on the router for Mirror Backup** (it uses 8480, and 8481 for removing old versions).

**Both servers are yours:** log both in to Tailscale with the same account. Then they are in one network.

**The other is a friend's**, with an account of their own: the server that *keeps* the copies is shared with the
person who *sends* them.

1. Your friend opens the [Machines](https://console.tailscale.com/admin/machines) page of Tailscale's
   administration, and in the menu of the server chooses **Share**.
2. Your friend sends you the link. Whoever has it gets in, so treat it like a password.
3. You open it, and accept with the account that *your server* is logged in with.

The server has to be logged in to Tailscale before the invitation is made in Mirror Backup, as that holds the
addresses the server has then. If it was not, make a new one.

- A machine that was shared can answer, and cannot begin a connection to yours. That is enough here: the
  server that sends begins. If you keep each other's copies, share both servers, one each way.
- Through it you can reach all that the server offers there, as far as the access rules in your friend's Tailscale
  allow it, each with its own password: the web page and the shares too.
- It does not matter if both homes use the same addresses, as many routers give out `192.168.1.x`: the right server is
  known by its certificate.
- The server usually keeps its Tailscale address when it is shared. If yours cannot find it, look at its address in *your*
  Tailscale: if that is another one than your friend sees, the invitation does not lead there.

**Without Tailscale**, the server that *keeps* the copies drops what comes from another home, until the address of the
server that *sends* is under *Also allowed*, on **Settings › Remote Access**: see [Who May Reach the
Server](Remote-Access.md#who-may-reach-the-server). It also takes a public address that can be reached, which most homes
do not have, or a port opened on the router, which we advise against. With Tailscale, nothing has to be allowed.

This is how [Tailscale describes it](https://tailscale.com/kb/1084/sharing). **It has not been tried with Mirror
Backup yet.** Tell us how it went.

## On the Command Line

All of it can be done in **Tools › Console**, or over SSH:

| On the server that keeps the copies | |
| --- | --- |
| `paritas mirror receive on --share backups --room 2000` | Take copies in, 2000 GiB at most. |
| `paritas mirror receive invite "Ann's"` | Invite a server. |
| `paritas mirror receive invite "Ann's" --instead-of "Ann's"` | A new invitation, for a new server in the place of the lost one. |
| `paritas mirror receive show` | Who was invited, and who sends. |
| `paritas mirror receive remove-old "Ann's" true` | It may remove its old copies once a month; `false` for not. |
| `paritas mirror receive bring-back "Ann's"` | Much was removed, and was not meant to go: bring it back. |
| `paritas mirror receive that-is-right "Ann's"` | Much was removed, and that was right. |
| `paritas mirror receive end "Ann's"` | End it for one server. Its copies stay, unless you add `--delete --yes`. |

| On the server that sends | |
| --- | --- |
| `paritas mirror accept` | Enter an invitation. |
| `paritas mirror key`, `paritas mirror key --enter` | Show the key; type it back, or that of an old server. |
| `paritas mirror send photos --at 02:00 --now` | Send a share every night at two, and now too. |
| `paritas mirror send photos --keep daily=30,weekly=12,monthly=24` | Which versions stay there; `all` for all. |
| `paritas mirror show` | How it goes. |
| `paritas mirror versions` | The versions that are there. |
| `paritas mirror restore 68b14297 --into photos --path holiday` | Get a folder of a version back. |

The whole reference: [docs/cli.md](https://github.com/ParitasStorage/Paritas/blob/main/docs/cli.md).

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
