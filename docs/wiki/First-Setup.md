# First Setup

Log in with the password you chose. The **Dashboard** shows *Getting started*,
a list of the first steps. This page goes through them.

## 1. Create the array

**The disks are erased.** Files that are on them have to go somewhere else first. To bring files over from a disk
later, see [Move from an old NAS](Files-and-File-Transfer.md#move-from-an-old-nas).

Open **Storage › Array › Assignment**.

1. Give **Parity P** your largest disk. Add **Parity Q** if you want to survive
   two disks failing at once.
2. Give **Disk 1**, **Disk 2** and so on the others. Your files go on these. With two disks of 4 TB, one is
   parity, and you have room for 4 TB of files; with three, for 8 TB.
3. If a disk is not blank, tick the box that names what is erased. Compare the
   model and serial number with the label on the disk.
4. Choose **Create array**.

You have only one disk, or need all of them for now? Leave **Parity P** empty, and tick **Create it
without a parity disk**. A disk that fails takes its files with it then, until you [add a parity
disk](Add-a-Disk.md) later. The shares go on with the files on the other disks. If the disk comes back, as after a
loose cable, so do its files.

The array can be used at once. Parity is computed in the background, which
takes hours on large disks: until it is done, nothing is protected yet. The
page shows how far it is.

## 2. Format the data disks

On **Storage › Array**, each new data disk has a **Format…** button. Keep
**XFS** unless you have a reason not to.

Should nobody be able to read the disks without a passphrase? Decide that now, as it is easiest while they are empty: see
[Encryption](Encryption.md).

## 3. Make a share

A share is a folder that spans the disks and appears on your network.

1. **Add yourself on Users first**: a name in small letters, and a password. This is what your computer logs in
   with to open shares. It is not the password of the web page.
2. Open **Shares** and choose **New share…**. Give it a name, `photos` for example.
3. Under *Network*, choose who may use it. For a start, take **Private**, and give yourself *Read and write*.

| Choice | Who |
| --- | --- |
| Private | only the users you choose |
| Secure | anyone reads, and the users you choose write |
| Public | anyone in your network reads and writes. Windows 11 asks for a user all the same. |

More in [Shares and Users](Shares-and-Users.md).

![New share: a name, Private under Network, and a user who may read and write](images/new-share.webp)

## 4. Open it from your computer

For the share `photos`, and a server that is called `paritas`:

- *Windows*: type `\\paritas\photos` in the address bar of its File Explorer.
- *macOS*: in Finder, **Go › Connect to Server**, `smb://paritas.local/photos`.
- *Linux*: `smb://paritas.local/photos` in your file manager.

It asks for a name and password: those you gave on **Users**. Then use it as any folder.

## 5. Be told when something is wrong

This is the step people skip and regret. A disk that fails is no trouble if you
hear of it the same day. Open **Settings › Notification Delivery**, set up email
or a push service, and choose **Send a test**. See
[Notifications](Notifications.md).

## Then

- **With version 0.9.9:** tick *Show development versions* on **Settings › Update**, or you are not told of new
  versions. [Why](Updates.md).
- Install apps: [Docker](Docker.md), or Home Assistant in a [virtual machine](Virtual-Machines.md).
- Later on, **Storage › Actions** leads you through adding, replacing and enlarging disks.
- Set the time zone and temperatures in °C or °F: **Settings › System**.
- Give the server a fixed address, if your router does not:
  [Network](Network.md).
- Have a [cache](Cache.md), if you have an SSD, or a [pool](Pools.md) of two or more for apps and virtual machines.
- Connect a [UPS](UPS-and-Power.md).
- Download the settings once: **Settings › Boot Disk**.
- Know how to [turn the server off](UPS-and-Power.md#turn-the-server-off), before you need it.
- Turn on [two-step login](#two-step-login).
- Have your files [copied to another computer](Files-and-File-Transfer.md#a-second-copy-by-itself).

The Dashboard's **Activity** shows how busy the server is: its processor, memory, network and disks, over
the last hour or 24 hours. It begins anew when the server restarts.

## Two-step login

Logging in to the web page then takes your password and a code from an app on your phone. Someone
who learns your password cannot get in with it alone.

1. Install an authenticator app, such as Aegis, 2FAS or Google Authenticator. Many password
   managers have one built in.
2. **Settings › System › Turn two-step login on…**: scan the picture with the app, and type the code
   it shows, and your password.
3. **Keep the recovery codes** that follow. Each logs you in once without the phone.

Lost the phone and the codes? See [Troubleshooting](Troubleshooting.md#i-forgot-the-web-pages-password).

## A certificate of your own

Your browser warns about the page because the server made its certificate itself. If you own a
domain, you can end that. The server need not be reachable from the internet.

1. Have a name such as `nas.example.com` lead to the server's address in your network, at your DNS
   provider or in your router.
2. At your DNS provider, make an *API token* that may change this domain, and no more if it offers
   that.
3. **Settings › System › Certificate › Get One from Let's Encrypt…**: give the name, the provider and
   the token.
4. After some minutes, open the page by that name.

Paritas renews it in time, and tells you if that fails. The name is then in public lists of
certificates, as every such name is.

You have a certificate already? **Use Your Own…** takes it (`fullchain.pem`) and its key
(`privkey.pem`). Paritas tells you three weeks before it ends. A script can put a new one in over
SSH with `paritas certificate set`.
