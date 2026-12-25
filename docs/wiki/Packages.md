# Packages

The system comes fresh from the USB drive at each start, so a tool installed by hand is
gone afterwards. **Tools › Packages** has a choice of tools that stay, tried with each version:

| Package | What for |
| --- | --- |
| iPerf3 | How fast is the network? |
| ncdu | What takes up the space? |
| tmux | Keep a command running after you disconnect. |
| fio | How fast are the disks? |
| nvme-cli | An NVMe drive's health in full. |
| GNU ddrescue | Copy what can be read from a failing disk. |
| TestDisk and PhotoRec | Find lost partitions and deleted files. |
| Tailscale, rclone, NUT, lego | Installed by *Remote Access*, *File Transfer*, *UPS* and *Certificate* when needed. |
| restic | Installed by [Mirror Backup](Mirror-Backup.md) when needed. |

Use them in **Tools › Console**. Everything else runs best in [Docker](Docker.md).
