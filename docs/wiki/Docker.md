# Docker

Docker runs apps on the server, such as Jellyfin for your films or Nextcloud for your calendar. Each runs in a
*container* of its own, apart from the others. Turn it on in **Docker › Docker Settings**, and choose where its data
lies. It runs while the array is started.

**The cache is the fastest place**, if you have one: starting and updating apps writes a lot, and on an
array disk parity is written with it. But a cache on one disk protects nothing: make it of two
that mirror each other, or have the apps' folders copied elsewhere on a schedule ([Files and File
Transfer](Files-and-File-Transfer.md)). A [pool](Pools.md#docker-and-virtual-machines-in-it) is a good place as well: it is fast, and any one of its disks may fail.

## Install an app

- **Docker › Templates**: choose one, fill in the few fields, and **Deploy the
  Stack**.
- **Docker › Stacks › Add Stack…**: paste a Docker Compose file, as most apps give
  one in their instructions.

![A template is found by a word, named and deployed, and its stack runs](images/docker-app.webp)

**Open the app:** on **Docker › Stacks**, its line has a link under *Ports*. It opens in the browser, at the server's
address with that number behind it, such as `http://paritas.local:8096`. Most apps ask you to make a login of
their own the first time.

A *stack* is all the containers of one app, with their settings in one Compose
file.

**Where to keep things**

- Your files: a share. The share `media` is called `/mnt/user/media` for an app. The share has to be there: a stack that names one
  that is not is not started, and its page offers to make it.
- The app's own settings: a folder in a share for all apps, such as
  `/mnt/user/appdata/jellyfin`. Make the share `appdata` once, and leave it at *Not shared*.
- Passwords: under **Edit… › Variables and passwords**, as `DB_PASSWORD=…`. In the Compose
  file, write `${DB_PASSWORD}`. Then you can show that file to others. The templates do this by
  themselves.

Then reinstalling the app loses nothing.

## What an app takes

**Docker › Containers** shows how much of the server's processor and memory each container takes, while you
look. A container that is stopped shows a dash. For the whole server over the last hour or day, see
**Activity** on the Dashboard.

## Graphics

Jellyfin, Plex and Immich can use the server's Intel or AMD graphics to convert video, and Ollama to
answer faster: choose it in the template. In a Compose file of your own, that is

```yaml
    devices:
      - /dev/dri:/dev/dri
```

NVIDIA cards do not work in containers here, as Paritas does not have NVIDIA's own driver. Give such a card to
a [virtual machine](Virtual-Machines.md) instead.

## A registry of your own

Images usually come from Docker Hub. For a registry of your own, or private images that want a login,
open **Docker › Docker Settings › Registries**, choose **Add Registry…**, and give its address, a
user, and a password or an access token. A token that may only read is safest. While Docker runs, the login is
tried at once.

In a stack, name the image with the address: `registry.example.com/app:1`.

- *Its certificate is not signed by an authority this server knows*: paste the authority's certificate under
  **Certificate and Docker Hub**.
- *It does not speak HTTPS*: tick there that it is allowed without, in your own network only.
- `docker.io` as the address gives your Docker Hub login, for private images and more downloads.

The passwords are kept with the server's settings, also in their backups, and are not shown again.

## Keep it up to date

Paritas looks for newer images every day, tells you, and marks the stack **Update
available**. **Update** on the stack's page gets them: the new image is downloaded, and the
containers are started again. Nothing is updated by itself. Read the app's own notes before a large update. **Docker › Images ›
Clean Up…** removes what is left behind.

## When an app does not work

The first start takes minutes: the stack's page shows how far the download is. On a USB stick or a slow
disk it takes much longer.

1. **Docker › Containers**, then the container: read its logs.
2. *Port is already allocated*: something else uses it. Choose another one on the
   left of the colon: `8081:80`.
3. *Permission denied* on a share: the app runs as a user who may not write there.
   Many images have settings named `PUID` and `PGID` for that.

Networks, also with addresses of their own on your local network or a VLAN, are on
**Docker › Networks**.
