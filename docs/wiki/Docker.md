# Docker

Docker runs apps such as Jellyfin, Home Assistant or Nextcloud in containers of
their own. Turn it on in **Docker › Settings**, and choose the disk its data lies
on. It runs while the array is started.

## Install an app

- **Docker › Templates**: choose one, fill in the few fields, and **Deploy the
  Stack**.
- **Docker › Stacks › Add Stack…**: paste a Docker Compose file, as most apps give
  one in their instructions.

A *stack* is all the containers of one app, with their settings in one Compose
file.

**Where to keep things**

- Your files: a share, such as `/mnt/user/media`.
- The app's own settings: a folder in a share of its own, such as
  `/mnt/user/appdata/<app>`.

Then reinstalling the app loses nothing.

## Keep it up to date

A stack's page updates it: the new image is downloaded, and the containers are
started again. Read the app's own notes before a large update. **Docker › Images ›
Clean Up…** removes what is left behind.

## When an app does not work

1. **Docker › Containers**, then the container: read its logs.
2. *Port is already allocated*: something else uses it. Choose another one on the
   left of the colon: `8081:80`.
3. *Permission denied* on a share: the app runs as a user who may not write there.
   Many images have settings named `PUID` and `PGID` for that.

Networks, also with addresses of their own on your local network or a VLAN, are on
**Docker › Networks**.
