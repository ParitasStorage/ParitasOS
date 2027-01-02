# Command Line

Nearly all that the web page does, the `paritas` command does too. Open **Tools › Console** on the web
page, or log in over SSH as `root` with a key from **Settings › System** (passwords are not
accepted there).

| Command | What it does |
| --- | --- |
| `paritas status` | The array, its disks and what is going on. |
| `paritas health` | Each disk's health. |
| `paritas check` | Start a parity check. |
| `paritas share list` | The shares. |
| `paritas stop`, `paritas start` | Stop and start the array. |
| `paritas unlock` | Open [encrypted disks](Encryption.md) after a start. |
| `paritas array`, `paritas pool` | The arrays, if there are several, and the pools. |
| `paritas lost` | Files that a rebuild could not give back, if any. |
| `paritas system diagnostics` | A report for asking for help. |
| `paritas --help` | All the others. |

The whole reference:
[docs/cli.md](https://github.com/ParitasStorage/Paritas/blob/main/docs/cli.md).

> Do not write to `/dev/sdX` or mount an array disk's partition yourself: parity would not
> know of it. Use `/mnt/user` and `/mnt/disk1`.
