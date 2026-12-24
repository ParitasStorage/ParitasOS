# First Setup

Log in with the password you chose. The **Dashboard** shows *Getting started*,
a list of the first steps. This page goes through them.

## 1. Create the array

Open **Storage › Assign Disks**.

1. Give **Parity P** your largest disk. Add **Parity Q** if you want to survive
   two disks failing at once.
2. Give **Disk 1**, **Disk 2** and so on the others.
3. If a disk is not blank, tick the box that names what is erased. Compare the
   model and serial number with the label on the disk.
4. Choose **Create array**.

The array can be used at once. Parity is computed in the background, which
takes hours on large disks: until it is done, nothing is protected yet. The
page shows how far it is.

## 2. Format the data disks

On **Storage › Array**, each new data disk has a **Format…** button. Keep
**XFS** unless you have a reason not to.

## 3. Make a share

Open **Shares** and choose **New share…**. A share is a folder that spans the
disks and appears on your network. For a start, give it a name and choose who
may use it:

- **Public**: anyone in your network reads and writes.
- **Secure**: anyone reads, and the users you choose write.
- **Private**: only the users you choose.

For the last two, add people on **Users** first. More in
[Shares and Users](Shares-and-Users.md).

![New share: a name, Private under Network, and a user who may read and write](images/new-share.webp)

## 4. Open it from your computer

- *Windows*: type `\\paritas\<share>` in File Explorer's address bar.
- *macOS*: in Finder, **Go › Connect to Server**, `smb://paritas.local/<share>`.
- *Linux*: `smb://paritas.local/<share>` in your file manager.

## 5. Be told when something is wrong

This is the step people skip and regret. A disk that fails is no trouble if you
hear of it the same day. Open **Settings › Notification Delivery**, set up email
or a push service, and choose **Send a test**. See
[Notifications](Notifications.md).

## Then

- Set the time zone and temperatures in °C or °F: **Settings › System**.
- Give the server a fixed address, if your router does not:
  [Network](Network.md).
- Have a [cache](Cache.md), if you have an SSD.
- Connect a [UPS](UPS-and-Power.md).
- Download the settings once: **Settings › Boot Disk**.

## A certificate of your own

Your browser warns about the page because the server made its certificate itself. If you own a
domain, you can end that:

1. Get a certificate for a name such as `nas.example.com`, for example from Let's Encrypt with a
   program that proves the name through DNS. The server need not be reachable from the internet.
2. Have that name lead to the server's address in your network, in your router or DNS.
3. **Settings › System › Certificate › Use Your Own…**: choose the certificate (`fullchain.pem`)
   and its key (`privkey.pem`).
4. Open the page by that name.

Paritas tells you three weeks before it ends. Put the new one in the same way, or have a script do
it over SSH with `paritas certificate set`.
