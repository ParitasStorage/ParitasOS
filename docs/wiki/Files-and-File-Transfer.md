# Files and File Transfer

## File Explorer

**Tools › File Explorer** shows your shares and disks in the browser. You can upload (also by
dragging files into the page), download, make folders, rename, copy, move and
look at pictures, videos and text. Large copies go on in the background, also
when you close the page.

- **Nothing is overwritten**: when a name is taken, you choose to keep both or to
  skip.
- **Delete** can be undone for 10 minutes, under *Transfers*.
- **Upload ▾** also downloads a file from an address on the internet straight to
  the server.

Other people can use it too, each with their own rights: see
[Letting others use the web page](Shares-and-Users.md#letting-others-use-the-web-page).

## File Transfer

**Tools › File Transfer** copies between this server and another computer: an old NAS, a
Linux server, a Windows PC.

1. Choose how to talk to it:

| Protocol | When |
| --- | --- |
| SFTP | The best choice when the other has SSH: encrypted, and shows folders. |
| Samba / Windows share | Windows computers, and most NAS systems. |
| FTP | Old devices. Choose TLS if they offer it, as passwords are readable otherwise. |
| SCP | Only when nothing else works: it cannot show folders. |

2. Give its name or address, your user there and the password, and **Connect**. The
   first time, an SSH computer shows its *fingerprint*: compare it, and trust it.
3. Open the folders on both sides, tick what you want, and copy.

Files that are there already stay, unless you choose otherwise. Nothing is ever
deleted on either side. A saved connection does not keep the password. For
copying often, a key does without: choose **Make a Key**, then **Copy**, and add that line on the other computer, to the file
`.ssh/authorized_keys` in the home folder of the user you log in as. Many NAS systems have a field for it, called *SSH
key* or *public key*, in the settings of that user.

## A second copy, by itself

Parity helps when a disk fails. It does not help against theft, a fire, or a file deleted for good:
for that, your files have to be somewhere else too.

1. Connect to the other computer as above, and open the two folders to copy between.
2. Choose **Schedule…**, then what is copied, the days and the time.

**Scheduled Transfers** shows how each went, and you are told when one fails. If the server was off
at that time, the copy is made once it is back. Only what is new or changed is copied.

- *Files are not deleted there* when you delete them here. That keeps you safe from mistakes, and
  takes room: tidy the copy up by hand now and then.
- *Everything in the folder* includes what you add later. *The chosen items* are only those.
- *This server's settings* can be sent the same way: one backup for each day of the week it is
  sent on. It holds password hashes and keys, so keep it where only you can read it. The key of
  [Mirror Backup](Mirror-Backup.md#the-key) is left out: have that on paper.
- The password for the other computer is kept on the boot drive for this, readable by root only.
  With **Make a Key**, none is needed.
- The copy there is *not encrypted*, and has one version of each file. For a friend's Paritas server,
  [Mirror Backup](Mirror-Backup.md) encrypts it and keeps versions.

## Move from an old NAS

1. Create the array and shares here. Leave the old NAS as it is.
2. Copy share by share with **File Transfer**. For many terabytes, connect both by
   cable to the same switch, and expect a day for each 8 TB or so on an ordinary
   network.
3. Run the same copy again: it copies only what is missing or changed.
4. Compare some folders, and open some files.
5. Run a [parity check](Parity-Checks-and-Disk-Health.md).
6. Keep the old NAS untouched for some weeks.

A single disk with files can also be read directly: connect it, and choose **Mount
to browse** on **Storage › Unassigned Disks** (XFS, ext4, Btrfs, NTFS, exFAT and
FAT).
