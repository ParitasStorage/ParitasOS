# Shares and Users

## Shares

A share is a folder of the same name on every data disk, shown as one. Windows,
macOS and Linux computers open it over the network. On the server it is at
`/mnt/user/<share>`.

**New share…** on the **Shares** page asks for:

- **New files go to:** the disk with the most free space is a good choice.
  *Fill up one disk at a time* keeps more disks asleep.
- **Keep folders together:** a film and its subtitles, or an album, stay on one
  disk.
- **Leave free on each disk:** set it a little above your largest file.
- **May use:** all disks, or only some.
- **Where it is:** an array or a [pool](Pools.md). It is asked only if there is [more than one place](Several-Arrays.md).
- **Network:** SMB for Windows, macOS and Linux; NFS mostly for other Linux
  servers.

A **recycle bin** (**Edit…**, under *Network*) keeps what is deleted over the network for the days you
choose. It is worth turning on for every share that people work in. It does not keep what is
overwritten: [snapshots](Snapshots.md) do, and what is deleted too.

![Opening a share's recycle bin from the Shares page, ticking what is in it, and Put Back](images/recycle-bin.webp)

A share is renamed in **Edit…** too. Whoever uses it opens it by its new name.

**Count sizes** tells how much each share holds, and on which disks. It looks at every folder, so it
can take minutes, and it wakes disks that sleep.

Deleting a share can keep its files or delete them too. Its recycle bin goes with it,
and parity does not bring them back.

## Who may use it

| Choice | Reads | Writes |
| --- | --- | --- |
| Public | anyone | anyone |
| Secure | anyone | chosen users |
| Private | chosen users | those you allow |

Add people on **Users**. They sign in to the shares with their name and password,
and to nothing else, unless you give them a login to the web page too (see below). Nobody signs in to the
server itself.

**A share for each user** gives everyone a private folder under their own name.

## Letting others use the web page

**Web Login…**, beside a user's name on **Users**, lets them log in to this page with their name:

| They are | What they can do |
| --- | --- |
| User | Use the File Explorer, with the shares they may use over SMB and the same rights there, and their own folder if users have one. Nothing else. |
| Viewer | See how the server, its disks, containers and VMs are. They change nothing, and get no Console, logs or files, and nothing with passwords or keys in it. |
| Administrator | Everything, as you do. Only for people you trust with every file. |

They get a password for the page, which is not the one for the shares. They can change it under **My Login**
(their name, at the top right) and turn on two-step login there. If someone forgets theirs or loses their phone, give them a
new password in **Web Login…**: that ends their two-step login too.

You keep logging in with the web password: leave the name empty. *Not let in*, or removing the user, ends their
login at once.

## Shares of Other Computers

The server can use a share of another NAS, a Windows PC or a Mac as a folder: in the File Explorer, in containers and in virtual machines.

1. Open **Shares › Remote Shares** and choose **New Remote Share…**.
2. Give a name for it here, the computer, its share, and your user and password there.
3. Choose whether it is read only. Leave *Connect whenever the server runs* ticked, and it comes back by itself after the other computer was
   away.

- **Parity does not protect these files**, as they are on the other computer.
- It is at `/mnt/remotes/<name>`. Give it to a container with `:rslave` at the end, as `/mnt/remotes/films:/films:rslave`. Otherwise the container sees
  an empty folder if the share is connected later than it starts.
- Only SMB is spoken, not NFS.

This is new, and has not been tried with a real NAS, Windows or a Mac yet.

## Time Machine

A Mac can keep its backups here. Make a **private** share for it, choose who may write, and tick
**Time Machine**. Give it a size: Time Machine fills whatever it gets, and then deletes its oldest
backups. On the Mac, open **System Settings › General › Time Machine**, choose the share, and sign in
as that user.

This has not been tried with a real Mac yet. After the first backup, open it on the
Mac and restore a file, to be sure that it works for you.

## Tips

- *Windows says that access is denied, though the password is right:* Windows
  keeps one login for each server. Sign out of Windows and in again, or run
  `net use * /delete` in a terminal.
- *A public share asks Windows for a name and password:* Windows 11 does not open shares
  without a login by default, on any server. Add a user on **Users**, and sign in as them:
  once, with *Remember my credentials*. Phones, TVs, macOS and Linux open public shares as
  guests.
- Give everyone their own user rather than one for all: you can then take one
  away.
