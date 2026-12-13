# The Paritas OS and its USB stick

Paritas runs as an appliance: the server boots from a USB stick, runs
entirely from RAM, and keeps its settings on the stick. The data disks all
go to the array. See [ADR 0005](adr/0005-os-image.md) for the reasons.

## What is on the stick

One FAT32 partition labelled `PARITAS` (an EFI system partition on a GPT
disk), readable from any computer:

| Path | What |
| --- | --- |
| `EFI/BOOT/BOOTX64.EFI`, `grubx64.efi`, `mmx64.efi` | Debian's signed shim and GRUB: boots with UEFI Secure Boot on or off. |
| `EFI/debian/grub.cfg` | The boot menu (a copy is in `EFI/BOOT/`). |
| `paritas/vmlinuz`, `initrd.img` | Debian's kernel, and an initramfs with `live-boot`. |
| `paritas/filesystem.squashfs` | The whole system, compressed and read-only (about 230 MB). |
| `paritas/version` | The release. |
| `config/` | Everything set on this system (see below). |

An update replaces `EFI/` and `paritas/`; `config/` is never touched by
updates.

## Booting

The boot menu's first entry (chosen after 3 seconds) copies the system
image into RAM, so the stick is not read again, and stacks a RAM overlay
on it. The second entry reads the system from the stick instead and shows
the boot messages, for when something goes wrong. The console is on the
screen and the first serial port (115200 baud).

At boot, `paritas-flash.service` finds the stick by its label, mounts it
at `/boot` (root only), and maps `config/` into the system:

| On the stick | In the system | How |
| --- | --- | --- |
| `config/paritas/` | `/etc/paritas` (shares, web password, notification settings) | bind mount |
| `config/state/` | `/var/lib/paritas` (web certificate and key, notifications kept, disks' health history) | bind mount |
| `config/samba/` | `/var/lib/samba/private` (SMB passwords) | bind mount |
| `config/users/passwd`, `shadow` | Paritas users' lines in `/etc/passwd`, `/etc/shadow` | added at boot; `paritas user` saves them back |
| `config/users/root` | root's password hash, in `/etc/shadow` | set at boot (`chpasswd -e`) |
| `config/ssh/ssh_host_*` | `/etc/ssh/` | copied in; made and saved at first boot |
| `config/ssh/authorized_keys` | `/root/.ssh/authorized_keys` | copied in |
| `config/network/*.network` | `/etc/systemd/network/` | copied in, over the default; the web page writes `10-paritas.network` |
| `config/hostname` | the host name | read at boot (default `paritas`) |
| `config/timezone` | `/etc/localtime`, `/etc/timezone` | read at boot (default `UTC`) |

Then the services start: the array (`paritas serve --wait 120`, which
gives up after 20 seconds if not a single array disk appears, as on a new
system), the web interface on port 443, SSH, Samba, NFS and Avahi.

The host name, time zone, network, SSH keys and root's password are set
from the web page's Settings › System page, or with `paritas system` (see the
[command-line reference](cli.md)), which apply them at once and write
these files. They can also be edited by hand, in another computer.

The defaults:

- **Network:** DHCP on every wired interface, with the same address every
  boot (the client ID is the MAC address). An interface with a link but no
  DHCP server (cabled straight to a computer) also takes an IPv4
  link-local address (169.254.x.x), dropped once DHCP answers. Booting
  waits at most 20 seconds for one interface to be up. The console's login
  screen shows the addresses.
- **Web interface:** `https://<address>/` or `https://paritas.local/`;
  `http://` is sent to it. The first visit chooses the administrator
  password (or `paritas web-password` on the console or over SSH); until
  then the page is read-only. Browsers such as Edge and Chrome do not open
  a `.local` name that has only an IPv6 link-local address: cabled straight
  to a computer, use the IPv4 link-local address shown on the console.
- **Clock:** set by NTP (systemd-timesyncd) when there is internet. A
  board without a clock battery, and without internet, boots with the
  wrong time: at boot a clock that is behind is moved forward to the
  newest of the stick's settings files and the release's build time, and
  the web page offers to set it to the browser's time (Settings › System,
  and the Dashboard).
- **Console:** logs in as root without a password until one is set from
  the web page or with `paritas system root-password` (the page warns
  until then). `passwd` works too, but lasts only until reboot.
- **SSH:** keys only, for root, set from the web page or in
  `config/ssh/authorized_keys`.
- **Logs:** in RAM (64 MB), lost at reboot.
- **No package updates** run on the system: updates come as a new release.

## Building

On Debian 13 (trixie), as root, from the repository:

```sh
apt install mmdebstrap squashfs-tools dosfstools mtools fdisk zip
cargo build --release
sudo os/build.sh            # or: sudo os/build.sh 0.2.0
```

It downloads the packages listed in `os/packages.txt` from Debian
(`MIRROR=` picks another mirror), adds the files in `os/overlay/` and the
`paritas` binary with its systemd units, runs
`os/overlay/usr/local/lib/paritas/configure-image` inside the new system,
and writes to `out/`:

| File | For |
| --- | --- |
| `out/paritas-<version>/` | the stick's files |
| `out/paritas-<version>.zip` | the same, zipped: what `paritas-usb` takes |
| `out/paritas-<version>.img` | a raw image of a stick, for `dd`, Rufus or balenaEtcher |

A build takes about 8 minutes and needs about 3 GB free.

## Writing a stick: `paritas-usb`

`paritas-usb` (in `target/release/` after `cargo build --release`) writes
a release to a USB stick. Linux only for now, as root; on other systems,
write `paritas-<version>.img` with Rufus, balenaEtcher or `dd` (which makes
a new stick only).

### `paritas-usb list`

Shows the USB disks, their size and model, and which are Paritas sticks or
cannot be used (and why).

### `paritas-usb write <RELEASE> <DEVICE> [--config <DIR>] [--yes] [--any-disk]`

Makes a new stick on `DEVICE` (a whole disk, such as `/dev/sdb`) from
`RELEASE` (`paritas-<version>.zip`, or its unzipped folder). Erases the
disk, after asking (type `yes`; `--yes` skips this), partitions it (GPT,
one EFI system partition), formats it FAT32 labelled `PARITAS` and copies
the files.

- `--config <DIR>`: puts saved settings on the stick: a backed-up copy of
  an old stick's `config` folder. This is how a system moves to a new
  stick.
- Refuses a disk that is mounted, smaller than 2 GiB, not on USB, or
  larger than 256 GiB (more likely a data disk than a stick).
  `--any-disk` allows the last two (and loop devices, for image files).

### `paritas-usb update <RELEASE> <DEVICE>`

Replaces the system (`EFI/` and `paritas/`) on a Paritas stick, keeping
`config/`. The stick must not be mounted: shut the server down, and update
the stick in another computer.

## Testing

On the dev VM (Debian 13), as root:

- `os/test/boot-test.sh out/paritas-<version>.img` boots the image in QEMU
  with UEFI firmware (OVMF), the stick and three 1 GiB data disks all on
  USB, as on a small board with USB drives. First boot: checks the
  services, creates an array, formats a disk, makes a share, a user and a
  web password, signs in over SMB, and sets root's password (from the web
  page), the host name, time zone, a fixed address and another SSH key
  (from the shell). Second boot: checks that all of it was kept, that the
  array started by itself, and that going back to DHCP works. About 4 minutes without
  KVM. Needs `qemu-system-x86 ovmf mtools curl smbclient`.
- `os/test/usb-tool-test.sh out/paritas-<version>` tests `paritas-usb` on
  a loop device: its refusals, writing a stick from the zip with saved
  settings, updating it from the folder while keeping them, and then boots
  the stick it wrote with `boot-test.sh`.

The first hardware target is a ZimaBoard with USB drives standing in for
hard disks.
