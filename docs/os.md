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
| `paritas/filesystem.squashfs` | The whole system, compressed and read-only (about 400 MB). |
| `paritas/version` | The release. |
| `paritas/packages/` | The optional packages (see [Packages](#packages)). |
| `paritas/SHA256SUMS`, `SHA256SUMS.minisig` | Every system file's SHA-256, and the release key's signature over that list (see [Updates](#updates)). |
| `paritas.previous/` | The version that ran before the last update, kept to start instead. |
| `EFI/paritas/grubenv` | GRUB's environment block: counts a new version's first start, and has the machine's ID and the kernel options chosen. |
| `config/` | Everything set on this system (see below). |

An update replaces `paritas/` and, where they changed, the files in
`EFI/`; `config/` is never touched by updates.

## Booting

The boot menu's first entry (chosen after 3 seconds) copies the system
image into RAM, so the stick is not read again, and stacks a RAM overlay
on it. When an update kept the previous version, the next entry starts
that one. The last entry reads the system from the stick instead and
shows the boot messages, for when something goes wrong. A system that
panics restarts after 30 seconds (`panic=30`). The console is on the
screen and the first serial port (115200 baud).

**Kernel options** for hardware that needs them (*Settings › System*, `paritas
system set --kernel-options`) are kept in `config/kernel-options`, and put in
`EFI/paritas/grubenv` for the boot menu, which adds them to its first two
entries. They have one try, as a new version does: `paritas_options_try=1` is
set with new ones, the boot menu makes it 2 as it uses them, and the system
clears it once it is up. Finding 2, the menu leaves them out, and the system says
so. The last entry never has them. A board with a hardware watchdog is restarted
by it if it hangs during that try.

The boot menu gives the system its **machine ID** in the same way
(`systemd.machine_id=`), made at the first start and kept in
`config/state/machine-id`: the address the server gives itself on a cable
without a router (169.254.x.x) is made from it, and so stays the same.

The boot menu says which stick it came from (`paritas.stick=` on the kernel's
command line, its volume ID), so another drive with Paritas on it, such as an
older boot drive, may stay plugged in: the system and its settings come from
the stick the board started from.

At boot, `paritas-flash.service` finds the stick by that, mounts it
at `/boot` (root only), and maps `config/` into the system:

| On the stick | In the system | How |
| --- | --- | --- |
| `config/paritas/` | `/etc/paritas` (shares, arrays, pools, remote shares, web password, the logins of others to the web page, notification settings; `encryption/`, see [Encrypted disks](#encrypted-disks)) | bind mount |
| `config/state/` | `/var/lib/paritas` (web certificate and key, notifications kept, disks' health history) | bind mount |
| `config/samba/` | `/var/lib/samba/private` (SMB passwords) | bind mount |
| `config/users/passwd`, `shadow` | Paritas users' lines in `/etc/passwd`, `/etc/shadow` | added at boot; `paritas user` saves them back |
| `config/users/root` | root's password hash, in `/etc/shadow` | set at boot (`chpasswd -e`) |
| `config/ssh/ssh_host_*` | `/etc/ssh/` | copied in; made and saved at first boot |
| `config/ssh/authorized_keys` | `/root/.ssh/authorized_keys` | copied in |
| `config/network/*.network`, `*.netdev` | `/etc/systemd/network/` | copied in, over the default; the web page writes `10-paritas.network`, and for VLANs `11-paritas-…` and `12-paritas-…` |
| `config/hostname` | the host name | read at boot (default `paritas`) |
| `config/timezone` | `/etc/localtime`, `/etc/timezone` | read at boot (default `UTC`) |
| `config/timeservers` | `/etc/systemd/timesyncd.conf.d/paritas.conf` | one per line, read at boot (without it, Debian's) |
| `config/kernel-options` | the kernel's command line, through `EFI/paritas/grubenv` | read by the boot menu (see *Kernel options* below) |
| `config/state/machine-id` | `/etc/machine-id`, by the kernel's command line | made at the first start, and the same from the second on |
| `config/users/numbers` | the highest number (uid) given to a user | `paritas user add` never gives one twice, as files keep it |
| `config/logs/` | each boot's warnings and errors, and its whole log (see below) | written by `paritas-logs.service` |

Then the services start: the array (`paritas serve --wait 120
--if-disks-missing hold`, which gives up after 20 seconds if not a single
array disk appears, as on a new system, and keeps the array stopped if a
disk of it is still not found after two minutes, saying which, rather than
start without it and need a rebuild), the web interface on port 443, SSH,
Samba, NFS and Avahi.

Samba shares only what Paritas configures: the image removes Debian's
default `[homes]` and `[printers]` sections (which offered each user,
and a guest as `nobody`, a share of their home folder) and turns printing
off, and the build fails if a default section is left. A user's own SMB
share is off unless asked for (`paritas user shares --in <SHARE>`, or
**Users** on the web page).

A stick left unclean by a power cut or a crash is checked and repaired
(`fsck.fat -a`) at boot before it is mounted, as the kernel would
otherwise make it read-only at the first error it meets, and no setting
could be saved. The pieces of files the repair saves (`FSCK0000.REC` in
the stick's root) are removed after it. No setting there is ever renamed over:
each is written whole to a copy beside it (`NAME.tmp`) and flushed before the
file itself is rewritten, so a power cut spoils at most one of the two. The
server reads its own records from the copy if they are broken. For what other
programs read, `paritas-flash` puts the copy in the place of a file that the
repair cut, or that is empty after it, before any setting is mapped, and says
so in the journal. A file that is not there is not brought back: it was removed.

Up to 0.9.9 the list of the shares, the users, the web page's password and the system's
settings had no such copy, and a power cut within half a minute of a change could
leave them empty. The list of shares, the other `config/paritas/*.json` and the web
page's password are filled from the newest backup on the array that has them, once its
disks are mounted, with a notification.

The stick's settings are backed up to the array daily when they changed
(`.paritas/stick-backups/` on every data disk; the newest 10 are kept on
each), and the stick is watched for going away, turning read-only, I/O
errors and filling up (`paritas system stick`; Settings › Boot Disk on the
web page, which also downloads the settings as a file).

To move to a new stick (the old one died, or is failing): write the new
one without settings, and start from it with the array's disks attached.
The array is found on its disks as always; the web page (Dashboard, and
Settings › Boot Disk) then offers to restore the newest backup found on
them, as does `paritas system restore`. Restart to use the settings.

The host name, time zone, SSH keys and root's password are set from the
web page's Settings › System page, and the network on Settings › Network, or with `paritas system` (see the
[command-line reference](https://github.com/ParitasStorage/Paritas/blob/main/docs/cli.md)), which apply them at once and write
these files. They can also be edited by hand, in another computer.

The defaults:

- **Network:** DHCP on every wired interface, with the same address every
  boot (the client ID is the MAC address). An interface with a link but no
  DHCP server (cabled straight to a computer) also takes an IPv4
  link-local address (169.254.x.x), dropped once DHCP answers. Booting
  waits at most 20 seconds for one interface to be up. The console's login
  screen shows the addresses.
- **Web interface:** `https://<address>/` or `https://paritas.local/`;
  `http://` is sent to it. Paritas Installer sets the administrator password as
  it makes the stick. Without one, the page asks for the **setup code** to choose it: the
  console's login screen shows the code
  (`paritas-setup-code.service`, through `/etc/issue.d`), and it is on the
  stick, in `config/paritas/web-password.code`, for a server without a
  screen. It is gone once there is a password. `paritas web-password` on the
  console or over SSH sets one without it. The
  page shows nothing about the system until you log in. Your own certificate is used once it is
  given (*Settings › System*, `paritas certificate`) or gotten there from Let's Encrypt, kept in
`config/state/web-own.pem`. Browsers such as Edge and Chrome do not open
  a `.local` name that has only an IPv6 link-local address: cabled straight
  to a computer, use the IPv4 link-local address shown on the console.
- **Clock:** set by NTP (systemd-timesyncd) when there is internet. A
  board without a clock battery, and without internet, boots with the
  wrong time: at boot a clock that is behind is moved forward to the
  newest of the stick's settings files and the release's build time, and
  the web page offers to set it to the browser's time (Settings › System,
  and the Dashboard).
- **Console:** while root has no password, logging in on the console asks
  for one before giving a shell (three tries, then it logs out), and keeps
  it on the stick (not over SSH, which takes a key); or set it from the web page or with `paritas system
  root-password` (the page warns until then). `passwd` works too, but
  lasts only until reboot.
- **Shell:** zsh, for root (console, SSH and the web page's Console) and
  accounts made by hand, set up in `/etc/zsh/zshrc`: completion, history
  search with the arrows, and a prompt with the host, folder and a failed
  command's status. `/etc/profile.d` is read as by other login shells.
  Scripts stay in sh and bash, both there; a command sent over SSH
  (`ssh <server> '…'`) runs in zsh, which does not split
  unquoted variables into words: use `bash -c` for one written for bash.
  A `~/.zshrc` and the history are in memory, gone after a restart.
- **SSH:** keys only, for root, set from the web page or in
  `config/ssh/authorized_keys`.
- **Logs:** the journal is in RAM (64 MB). `paritas-logs.service` keeps
  them on the stick, in `config/logs/`: each boot's warnings and errors as
  they come (looked for every 30 seconds, written only when there are new
  ones, up to 1 MB), so that a power cut or a hang leaves them, and its
  whole log (up to 200,000 lines, compressed) when the system shuts down.
  The last 10 boots are kept. `paritas system logs` and the web page's
  Settings › Logs read them. Nothing else is written while the system is
  idle; the parity check's progress is saved every 5 minutes while one
  runs.
- **No package updates** run on the system: updates come as a new release.

## Wi-Fi

`config/paritas/wifi.json` has the network to join, with its password as it is, as WPA3 needs it. udev starts `paritas-wifi@.service` for an adapter as it appears:
it makes `/run/paritas/wifi.conf` from that (`paritas wifi write-config`) and runs `wpa_supplicant`, apart from `paritas serve`. The address comes from
systemd-networkd (`85-wifi.network`), with a metric above a cable's, so that a cable is used where there is one. Listening for networks is done with `iw`.

`paritas-hotspot.service` (`paritas wifi hotspot`) runs at the start while there is neither a web password nor a Wi-Fi network. If no wired port has a link for 25
seconds, it opens the network `PARITAS` with `wpa_supplicant`, gives addresses with systemd-networkd (`84-paritas-hotspot.network`), answers every name with
10.42.0.1, and leads port 80 there to its page; `iptables` drops the rest. To try the network that was chosen it goes off, and comes back with the result. The
reasons are in the runtime's `hotspot.rs`.

## Encrypted disks

The image has Debian's `cryptsetup-bin`. Data disks, the cache and pools can be encrypted with LUKS2 (*Storage › Encryption*, `paritas
encryption`; why and how is in the runtime's [ADR 0010](https://github.com/ParitasStorage/Paritas/blob/main/docs/adr/0010-encryption.md)). Once
there is an encrypted disk, a start is in two steps: the web interface, SSH, disk health, checks and rebuilds run at once. Shares, Docker and virtual
machines wait until the passphrase, or the recovery key, is given on the web page or with `paritas unlock`. What is opened is
`/dev/mapper/paritas-…`. Stopping the array closes it.

On the stick, `config/paritas/encryption/` has a copy of each disk's header (`disk1.luks`, …), and `recovery.luks`, which holds the recovery key,
encrypted. The passphrase itself is not there, so the server cannot open the disks by itself. The stick is not encrypted.

The backups of the settings on encrypted disks are encrypted with them. So a recovery drive without a backup file finds none of them before the disks are
unlocked: see [the wiki](wiki/Encryption.md#if-the-usb-drive-fails).

## Docker

The image has Debian's Docker (`docker.io`, `docker-cli`) and Compose v2
(`docker-compose`, the `docker compose` plugin). Their units are not
enabled: Docker keeps its data on a data disk (chosen, or the one with the
most free space), so `paritas serve` starts it once the array is started
(writing `/etc/docker/daemon.json` with the disk's `.paritas/docker` as its
data root) and stops it, with its containers, before stopping the array.
The cache or a pool can have its data, too. It can also be on the boot stick, in `docker.img` at the
stick's top: an ext4 image (the stick's FAT cannot hold Docker's data),
mounted on `/run/paritas/docker` while Docker runs, outside the array and
the settings' backups. It is turned on, and its projects
kept, from the web page or `paritas docker` and `paritas compose` (see
[the CLI guide](https://github.com/ParitasStorage/Paritas/blob/main/docs/cli.md));
the Compose files are with the settings on the stick, in
`config/paritas/compose/`. The wired network's DHCP leaves Docker's
interfaces (`docker*`, `br-*`, `veth*`) alone.

## Virtual machines

The image has Debian's QEMU (`qemu-system-x86`, `qemu-utils`), with UEFI
(`ovmf`, also with Secure Boot) and BIOS (`seabios`) firmware for the machines, and `swtpm`, the
TPM of those that have one. As with Docker,
`paritas serve` starts those set to once the array is started, and shuts
them down before stopping it; they are made and run from the web page or
`paritas vm` (see [the CLI guide](https://github.com/ParitasStorage/Paritas/blob/main/docs/cli.md)).
Their settings are with the others on the stick, in `config/paritas/vms/`,
and their disks on a data disk or in a pool, in the `vms` folder there.

Each runs in a transient unit, `paritas-vm-<name>.service`
(`journalctl -u` has what QEMU said), with a read-only system, only its own
folder to write to, and one capability, to read disc images whoever owns
them. A machine's TPM is a program in the same unit, its memory in the machine's folder
(`tpm/`). The links made for them have names starting with `pvm`, which the
wired network's DHCP leaves alone: `pvm0` is the private network's bridge,
made with the first machine on it by files in `/run/systemd/network`
(systemd-networkd gives out its addresses); `pvmt…` a machine's link on it, `pvml…` one on the local network
(macvtap), over a VLAN's interface (`enp2s0.20`) for one on a VLAN.
PCI devices given to a machine are bound to `vfio-pci` while it runs, and to their
own driver again within seconds of its end; Debian's kernel has the IOMMU on where
the BIOS does. `iptables` rules share the server's address with the bridge, and let its
traffic through, which Docker drops while it runs.

## Who may reach the server

`paritas serve` keeps the allowlists (`paritas allowlist`, *Settings › Remote Access*) in the kernel, with `iptables` and
`ip6tables`. For those with rules of their own:

- There are two chains, both in the `mangle` table, for IPv4 and IPv6 each: **`PARITAS-HERE`**, called from `INPUT`, for what
  comes to the server itself, and **`PARITAS-APPS`**, called from `FORWARD`, for what Docker passes on to a container from
  outside. The second is empty while containers are open to everyone, as at first.
- Who is on the list goes on by `RETURN`, to all rules that come after, yours too. All else ends with `DROP`. Loopback,
  `tailscale0`, answers to what the server asked for, ICMP, DHCP's answers and Tailscale's own port (UDP 41641) are let
  through before that.
- `mangle` comes before `filter`. A rule of yours there, or Docker's or Tailscale's, sees only what these let
  through, and cannot let anything in that they drop. The order in which the services start does not matter.
- What is in the two chains is written anew whenever the settings or the server's networks change, which is looked at every 10
  seconds. Put your own rules elsewhere. Someone who empties a chain by hand is not noticed until then, or until
  `paritas serve` starts again.
- They stay while `paritas serve` is started again. The system runs from memory, so rules that you make by hand are gone
  after a restart of the server.

`iptables -t mangle -vnL PARITAS-HERE` shows them, with how much each let through. The settings are in
`config/paritas/allowlists.json`.

## Packages

Optional tools the web page's **Packages** page (or `paritas package`)
installs. Each is described by a file in `os/packages/` naming the Debian
packages it takes. `os/build-packages.sh`, run by the image's build, puts
those the image lacks in a small squashfs, `paritas/packages/<name>.raw`
beside the system on the stick, and lists every package with its SHA-256
in the image (`/usr/share/paritas/packages.json`). So the release's
signature covers them, and nothing is downloaded to install one.

Installed ones are named in `config/paritas/packages.json`. When it
starts, `paritas serve` copies their images to `/var/lib/extensions`, in
memory, if they match the running system's list, and `systemd-sysext`
lays them over `/usr`. An update brings the images built for it, and the
older system keeps its own, so packages follow updates and rollbacks.

Tailscale (`os/packages/tailscale.conf`) is one of them, but Debian does not
have it: the build fetches Tailscale's own `.deb`, at a fixed version and
SHA-256. It is set up on *Settings › Remote Access* (or `paritas tailscale`):
`paritas serve` starts `paritas-tailscale.service` if it is on, before the
array. The daemon keeps its identity in memory, in `/var/lib/tailscale`, and
`paritas serve` a copy in `config/paritas/tailscale-state.json`, written so
that a power cut does not spoil it, and put back at boot: whoever has the
stick, or a backup of its settings, can be this server in your Tailscale
network. It sends no logs to Tailscale, and does not lock its key to the
board's TPM, so the stick works in another board. systemd-networkd leaves the
routes and rules of others alone (`networkd.conf.d/paritas.conf`).

NUT (`os/packages/nut.conf`) reads a UPS, set up on *Settings › UPS* (or
`paritas ups`). For one on USB, `paritas serve` starts its driver and NUT's
server in two units it makes (`paritas-ups-driver`, `paritas-ups`), which
listen on this server only; NUT's own units and its `upsmon` are not used, as
`paritas serve` decides when to shut down.

rclone (`os/packages/rclone.conf`) does the copying for *File Transfer*, and
is installed the first time that is used. So is lego (`os/packages/lego.conf`), which
gets the web page's certificate from Let's Encrypt, in a unit that sees neither the array
nor the settings.

To add one: a file such as `os/packages/iperf3.conf` with `title`,
`category`, `summary`, `usage`, `homepage` and `debs`; the build refuses
one that would change the image's own packages or cover its files. Units
are left out for now, so tools that are services do not run by themselves.
Try it in the boot test.

## Building

On Debian 13 (trixie), as root, from the repository:

```sh
apt install mmdebstrap squashfs-tools dosfstools mtools fdisk zip kmod minisign
git submodule update --init      # the runtime, in runtime/
(cd runtime && cargo build --release)
cargo build --release            # paritas-usb
sudo os/build.sh            # or: sudo os/build.sh 0.2.0
sudo PARITAS_SIGNING_KEY=/path/to/paritas.key os/build.sh 0.2.0   # signed
PARITAS_SIGNING_KEY=/path/to/paritas.key os/pack.sh 0.2.0   # sign a build afterwards (no root)
```

A release must be signed for the updater to take it: with
`PARITAS_SIGNING_KEY` (a minisign secret key without a password), the
build lists every file of `EFI/` and `paritas/` with its SHA-256 in
`paritas/SHA256SUMS` and signs it (`paritas/SHA256SUMS.minisig`, legacy
Ed25519 signatures, `minisign -l`). The updater checks it with the public
keys in `runtime/crates/paritasd/release-key.pub`, built into `paritas`; to
change them, see [The release keys](#the-release-keys).

It downloads the packages listed in `os/packages.txt` from Debian
(`MIRROR=` picks another mirror), adds the files in `os/overlay/` and the
`paritas` binary with its systemd units, runs
`os/overlay/usr/local/lib/paritas/configure-image` inside the new system,
checks the hardware support (below), and writes to `out/`:

| File | For |
| --- | --- |
| `out/paritas-<version>/` | the stick's files |
| `out/paritas-<version>.zip` | the same, zipped: what `paritas-usb` takes |
| `out/paritas-<version>.img` | a raw image of a stick, for `dd`, Rufus or balenaEtcher; its partition holds three systems (the one running, the previous, and an update), and grows to fill the stick at the first start |
| `out/hardware-<version>.txt` | each listed device with its driver and firmware |

A build takes about 8 minutes and needs about 3 GB free.

### What the image leaves out

The system runs from memory, so what it does not use is left out, of the
stick and of memory alike:

- Documentation, manual pages and translations (only the packages'
  copyright files are kept).
- In the system image (`build.sh`): GRUB's modules and tools and the
  shim's files (the signed boot loaders are copied to the stick's `EFI/`
  first); containerd's debugging client `ctr` and its old shims (Docker
  uses `containerd-shim-runc-v2`); QEMU's 32-bit and other emulators,
  helpers and firmware for other processors; the package lists and caches. Python
  stays (about 10 MB): `xfsprogs` depends on it, and the stress tests run
  on test hardware (`runtime/tools/hw-tests/workload.py`) use it. The build
  fails if one of these is no longer there to leave out, so the list
  follows Debian's packages.
- Wi-Fi firmware that nothing can load (`os/firmware-unused.sh`, 97 MB of
  files): of Intel's, the versions newer than the kernel's driver knows and
  those older than the best it can load, worked out from the driver in the
  image; of Qualcomm's and MediaTek's, those of phone and router processors.
  The build's hardware check runs after that.
- In the initrd (initramfs-tools' `kms` hook is left out, in `build.sh`):
  the graphics drivers and their firmware, about half of it: the initrd
  only finds the stick and mounts the system image, with the firmware's
  text console, and the drivers load from the image once it runs.
- Services that do nothing useful here are masked (`configure-image`):
  package updates and the package database's backup (nothing is
  installed on a running system, and the backup would go to memory), the
  weekly online checks of every XFS and ext4 filesystem (they would wake
  the array's disks and read them while it serves; Paritas checks the
  array with its parity check), GRUB's boot record, and smartd (Paritas
  reads the disks' health itself).

With these, the system image went from 414 to 399 MB (921 MB of files)
and the initrd from 103 to 58 MB. The firmware of the graphics cards
stays in the system image (166 MB of the 921): Intel, AMD and NVIDIA GPUs
need it for power saving and video encoding, and some to start at all.
Docker, containerd and Compose are the other large part (about 260 MB of
files).

## Writing a stick

[Paritas Installer](https://github.com/ParitasStorage/Paritas-Installer)
writes a stick on Windows, macOS and Linux, with a window. It lays out what
`paritas-usb write` does: a GPT disk with one FAT32 partition over all of
it, labelled `PARITAS`, holding the release's `EFI/`, `paritas/` and
`config/`, the server's password as its hashes (`config/paritas/web-password`, others' in `web-users.json`,
for the web page, `config/users/root` for root on the console), and a few
settings if they were given (`config/hostname`, `config/timezone`,
`config/ssh/authorized_keys`).

A **recovery drive** has the settings of a server whose stick was lost.
Made with a backup file, it holds them already. Otherwise it has only a file
`config/recover`: at the first start, before it starts the array,
`paritas serve` mounts the array's data disks for reading only (nothing on
them is written or replayed), restores the newest backup it finds
(`.paritas/stick-backups/`; an older one if the newest is damaged) and
restarts the system. So it works with an array disk missing too, when the
array is held back until someone starts it. If that finds nothing, it looks
once more when the array has started, and says so in a notification if
there is no backup. On [encrypted disks](#encrypted-disks) it cannot look. If any
setting was made meanwhile, such as the web password, it does nothing.

### `paritas-usb`

`paritas-usb` (in `target/release/` after `cargo build --release`) writes
a release to a USB stick. Linux only for now, as root; on other systems,
write `paritas-<version>.img` with Rufus, balenaEtcher or `dd` (which makes
a new stick only).

A stick written from the image has the image's partition, about 1 GiB,
whatever the stick. At its first start (before SSH host keys are made on
it) the system grows the partition to fill the stick: the stick's files are
copied to memory, the partition is grown in place (same start and GUID),
the filesystem is made again with the same label and volume ID, and the
files are copied back and compared. The image's volume ID, `5041-5249`, which
every stick written from it has, is changed for one of its own then, as the
system tells its stick from others by it. It is done before the stick is
mounted, while the system runs from memory; the start's log says so
(`journalctl -u paritas-flash`). A power cut during those seconds leaves a
stick to write again, with no settings yet to lose. To grow a stick
already in use (written from the image before this), create an empty file
`config/grow-stick` on it and restart: its settings are copied and kept
the same way.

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
  an old stick's `config` folder (such as one unpacked from a backup made
  by `paritas system backup`, or downloaded from the web page). This is
  how a system moves to a new stick.
- Checks that the programs it runs are there (`wipefs`, `sfdisk`,
  `mkfs.vfat`, …) before erasing anything.
- Refuses a disk that is mounted, smaller than an 8 GB stick (7 GiB), not on USB, or
  larger than 256 GiB (more likely a data disk than a stick).
  `--any-disk` allows the last two (and loop devices, for image files).

### `paritas-usb update <RELEASE> <DEVICE>`

Replaces the system (`EFI/` and `paritas/`) on a Paritas stick, keeping
`config/`. The stick must not be mounted: shut the server down, and update
the stick in another computer. A running system updates itself instead
(below).

## Updates

`paritas system update` and the web page's **Settings › Update** install
a release on the running system (see [the CLI guide](https://github.com/ParitasStorage/Paritas/blob/main/docs/cli.md)): one from
the project's releases on GitHub, or a zip downloaded by hand and
uploaded, for a server without internet access. Step by step:

1. The release is unpacked to `paritas.new/` on the stick (the previous
   version is removed first if there is no room for three systems), each
   file flushed, and every file read back from the stick and checked
   against `paritas/SHA256SUMS`, whose signature is checked with the keys
   built in. A release that fails is removed, and nothing else changed.
2. The release's boot loader files are copied over those in `EFI/` that
   differ (rarely: the boot menu is the same for every release, and it
   finds the system by itself), and the update says so when it does. This
   is the one step where a power cut at the wrong moment can leave the
   stick unable to start: write it again with `paritas-usb`, keeping
   `config/`.
3. `paritas/` is renamed `paritas.previous/` (replacing the older one),
   and `paritas.new/` renamed `paritas/`. The boot menu starts whichever
   of `paritas/`, `paritas.new/` and `paritas.previous/` is complete, in
   that order, so a power cut between the renames still starts.
4. `paritas_trial=1` is set in `EFI/paritas/grubenv`.

At the next start the boot menu moves the mark to 2 and starts the new
version, which clears it once it is up (when `paritas serve` starts) and
notifies that the update is done. If it never gets that far (the kernel
panics and restarts, or the system hangs and is restarted by hand), the
boot menu finds 2, starts `paritas.previous/` instead and sets 3; that
version puts itself back in `paritas/`, removes the failed one, and sends
an alert. A system that hangs rather than panicking is restarted by the
hardware watchdog: on a trial boot, `paritas-trial-watchdog.service`
opens `/dev/watchdog` (the driver for the board's, such as `iTCO_wdt`
or `sp5100_tco`, loads by itself) and feeds it every 5 seconds until the
mark is cleared, then stops it; if that has not happened after 10
minutes, it stops feeding and the board restarts. Outside a trial the
watchdog is left alone.

The settings folder says which format its files are in (`config/format.json`,
written by the server): a version going back to an earlier one keeps
using newer settings but refuses to change them. `paritas system update rollback` makes the previous version the
one that starts, by hand.

## Releases

Releases are published on the project's GitHub page by
`tools/release/publish.sh`, after a signed build: the zip, the stick image
compressed (`paritas-<version>.img.xz`), the source code of the Debian packages
in it (`paritas-<version>-sources-1.tar` and on), and `SHA256SUMS` over all of these with
its signature, to check a download by hand, with the public key in
[SECURITY.md](../SECURITY.md#checking-a-release):

```sh
minisign -Vm SHA256SUMS -P PUBLIC-KEY && sha256sum -c SHA256SUMS
```

The sources are there because the GPL and other licenses ask for them.
`os/build.sh` lists the source packages (`out/sources-<version>.tsv`), with those that
programs have parts of (*Built-Using*), and

```sh
python3 tools/release/sources.py out/sources-<version>.tsv out/sources-<version>
```

downloads and checks them (about 2 GB). Nothing is published if one is missing.
Paritas's own source is the repository at the tag, and its submodule.

A version with a `-` (`0.2.0-rc.1`) is a test release: listed, but not
installed by `paritas system update install` without its version.

### Releasing from GitHub Actions

`.github/workflows/release.yml` builds, signs and publishes a release when
a version tag is pushed (`git tag v0.2.0 && git push origin v0.2.0`), or
by hand (Actions › Release › Run workflow, with the tag chosen under "Use
workflow from"):

1. **build**, without the release key: `tools/release/ci-build.sh` builds
   the runtime and the image, unsigned, in a `debian:trixie` container
   (about 20 minutes), and keeps the stick's files as the run's artifact
   for 7 days.
2. **release**, in the `release` environment, after a maintainer
   approves it: `os/pack.sh` signs the stick's files with the key and
   makes the zip and the image, then `tools/release/publish.sh` publishes
   them. This job runs only the repository's scripts and minisign, so the
   code built in the first job (and its crates' build scripts) never runs
   where the key is.

Setting it up, once, in the repository's settings on GitHub:

- **Deploy key for the runtime**, only for a copy of the runtime that is
  private. ParitasStorage/Paritas is public since 2026-12-24 and needs none: with
  `RUNTIME_DEPLOY_KEY` unset, the checkout reads it with the workflow's own
  token. For a private one, make a key pair
  (`ssh-keygen -t ed25519 -N "" -f runtime-deploy`), add
  `runtime-deploy.pub` to the runtime's repository as a deploy key,
  *read-only*, and `runtime-deploy` as the secret `RUNTIME_DEPLOY_KEY` of
  this repository; delete both files. The organisation must allow deploy
  keys first (Settings › Repository › Deploy keys).
- **The `release` environment** (Settings › Environments): required
  reviewers (the maintainers who may release), "Prevent self-review" if
  there are two, and deployment branches and tags limited to the tag
  pattern `v*`. Its secret `RELEASE_SIGNING_KEY` is the whole minisign
  secret key file (both lines).
- **Tag protection** (Settings › Rules › Rulesets, a tag ruleset for
  `v*`): only maintainers create, update or delete version tags.

Anyone who can change the workflow could change it to read the key, but
a changed workflow still waits for a reviewer's approval before the key is
given to it: approve only runs from a tag whose workflow you know. Keep an
offline copy of the key as well: GitHub never shows a secret again, and
servers take a new key only from an update signed with one they know
([The release keys](#the-release-keys)).

All of this is set up for ParitasStorage/ParitasOS. In a copy of your own that is
private, mind that on GitHub's Free plan environment secrets, required reviewers and
rulesets work in public repositories only: the
`release` job would run without its approval, and without the key. A run from a
test tag (`v0.1.0-rc.1`) then tries the build only: its `release` job stops at "no
RELEASE_SIGNING_KEY", and the build's artifact can be signed by hand
(`PARITAS_SIGNING_KEY=KEY os/pack.sh VERSION`, after unpacking it into
`out/`) and tried on a board.

### The release keys

A server takes a release signed with any of the keys built into it, and new keys
reach it only in a release that it takes. So a second key has to be with the
servers **before** the first one is lost or leaks. It is made once, kept
offline, and signs nothing until then.

The public keys are in three places, which change together:

| File | For |
| --- | --- |
| `crates/paritasd/release-key.pub` in [Paritas](https://github.com/ParitasStorage/Paritas) | the updater |
| `src/release-key.pub` in [Paritas-Installer](https://github.com/ParitasStorage/Paritas-Installer) | the installer: the same file (`tools/check-keys.sh` there compares the two, every week and before a release) |
| `SECURITY.md`, here and in Paritas | people who check a download by hand |

In the first two, each key is the two lines of its `.pub` file, one key after the other, in
any order. `minisign -p` reads only the first key of such a file; by hand, use `-P` and one key.

#### Adding the second key

1. The maintainer makes it, in a terminal of their own, on a USB drive:
   `tools/release/second-key.sh FOLDER`. It needs minisign, which asks for the passphrase, and it
   says how to keep the key. Only the public file is ever given to anyone.
2. Add its two lines to the files above. Push Paritas first, then move the submodule here.
3. Publish a release of Paritas OS **signed with the first key**, as always. Say in its notes that
   it brings the second key, and note its version in `SECURITY.md`: every server has to pass through this
   release or a later one that is signed with the first key.
4. Publish a release of the installer.
5. Keep that release of Paritas OS on GitHub, or a later one that is signed with the first key and brings the second one too. At
   present that is 0.9.13, in the place of 0.9.12.

#### Taking a key into use

The workflow signs with a key without a passphrase. Take it off a copy, in memory, on a
Linux computer that you trust (minisign 0.11 or newer):

```sh
umask 077
cp /media/usb/paritas-second.key /dev/shm/release.key
minisign -C -W -s /dev/shm/release.key       # asks for the passphrase
gh secret set RELEASE_SIGNING_KEY --repo ParitasStorage/ParitasOS --env release < /dev/shm/release.key
rm /dev/shm/release.key
```

It replaces the secret in the `release` environment. Without `gh`, paste both lines of the file there.
To sign without GitHub's secret, use the copy as `PARITAS_SIGNING_KEY` for `os/pack.sh` and
`tools/release/publish.sh`, and then delete it.

#### If the first key is lost

If only the offline copy is lost and GitHub still has the secret, nothing is urgent: the workflow can still
sign. Make a new key, and add it with a release signed with the first one, as above.

If nobody can sign with the first key any more:

1. Make a third key, on a new USB drive: `tools/release/second-key.sh FOLDER third`. From now on the second one
   signs, and the third is the one kept for the next time.
2. In the files above, remove the first key and add the third.
3. Take the second key into use, and publish a release signed with it.
4. Publish a release of the installer. It then refuses the releases signed with the first key, and the one
   from before still takes both.
5. Say in the notes and in `SECURITY.md` what older servers have to do (below).

#### If the first key leaks

Whoever has the key can sign a system that servers and the installer take for the project's. The key alone
does not put it on a server: the updater downloads from the project's releases on GitHub, and
anything else has to be installed from a file by the server's administrator, or written to a drive.

1. Find out how it leaked. If it was through GitHub (an account, the workflow), secure that first, and do
   not give it the second key: sign on a computer of your own.
2. Look at the releases on GitHub: only yours, with the files and checksums they had. Delete the leaked key from the `release`
   environment.
3. Do what is above for a lost key, the same day, with no other changes in the release.
4. **Tell everyone at once**: a security advisory on GitHub, the README, the release's notes, and wherever
   Paritas is talked about. Give the ID of the leaked key, the version to update to, and say: until then, install nothing
   from a file, and nothing that is not from the project's page on GitHub.

What this cannot do: **a server that is not updated goes on trusting the leaked key**, and so do a copy of the
installer downloaded before, and the previous version that is kept on the boot drive until the next update.
Nothing can be taken back from afar.
There is no way to reach the servers but the release itself: they look for a new version once a day and tell of it, but install
nothing by themselves.

#### Servers from before the second key

A server older than the release that brought the second key knows only the first. It refuses the newest
one: *signed with a key Paritas does not know*. Its files and settings are not touched, and there are three ways on,
the best one first:

- **In two steps.** Install a release that brings the second key and is signed with the first (0.9.13), by its version: **Install…** beside it in
  **Settings › Update**, or `paritas system update install VERSION`. Restart, then install the newest. The list
  shows the 30 newest releases; from an older one, download the zip and use **Install from a file**. After a leak, first
  compare the zip with the SHA-256 in the advisory, as this step relies on the leaked key.
- **As unsigned.** Download the newest zip on another computer, check it by hand with the second key from
  `SECURITY.md`, and install it with **Allow unsigned update files** (`--allow-unsigned`). The server says that it is
  unsigned until the next update.
- **With a new boot drive** from the newest installer. Restore the settings from a backup, which the
  installer's *Recovery Drive* does by itself.

`paritas-usb` checks no signature: check the zip by hand before using it.

### Test builds

The updater takes releases signed with the release key only, so a test
image (the boot test's) is signed with the key too, unless the runtime is
built to trust a test key as well: make one without a password
(`minisign -G -W -p test.pub -s test.key`), build the runtime with its
public key in the environment, and sign with it:

```sh
export PARITAS_TEST_RELEASE_KEY=$(tail -n 1 test.pub)
(cd runtime && cargo build --release)
sudo PARITAS_SIGNING_KEY=$PWD/test.key os/build.sh 0.1.0
```

`paritas --version` then says it is a test build. Releases are built by
`tools/release/ci-build.sh`, which refuses to run with
`PARITAS_TEST_RELEASE_KEY` set, so a released system trusts the release
key alone. Do not install a test build on a server that is meant to take
releases: it would also take anything signed with the test key.

## Hardware support

The image has Debian's kernel with all its drivers, and the firmware
packages in `os/packages.txt`: free firmware, Realtek (network, Wi-Fi),
Intel, AMD and NVIDIA graphics, the Wi-Fi regulatory database, and for
server cards Intel's (E810's DDP package), Broadcom NetXtreme II
(`bnx2x`) and QLogic's (Fibre Channel HBAs, FastLinQ NICs).

`os/hardware.txt` lists the devices that must work out of the box, by PCI
ID (and USB ID for USB disks, below): storage (NVMe, LSI/Broadcom SAS HBAs, QLogic Fibre Channel HBAs, AHCI
SATA), network (Mellanox ConnectX-3, Intel X540 and E810, Broadcom
NetXtreme II, QLogic FastLinQ, Realtek RTL8125, Realtek RTL8852BE Wi-Fi),
graphics (AMD Granite Ridge, NVIDIA TU116, ASPEED BMC), audio, USB, and
the AMD and Intel platform devices (sensors, SMBus, watchdog, PSP, MEI,
Xeon E5 uncore and DMA), and the UGREEN NASync DXP4800, DXP4800 Plus,
DXP6800 Pro and DXP8800 Plus (below). The build stops if one would not load its driver
through the kernel's own module aliases (as at boot), if its driver is
blacklisted, or if firmware the driver asks for is missing:

```sh
os/hardware-check.sh <root directory>   # the build runs it on every image
```

### External USB disks

USB hard disks and SSDs work in every role: array disks, parity, the
cache, or unassigned disks to copy from. The image has both USB storage
drivers: `uas` (USB Attached SCSI, which most USB 3 enclosures speak, and
the faster) and `usb-storage` (Bulk-Only Transport, for USB 2 and older
bridges, and for bridges the kernel knows to misbehave with `uas`, kept
on `usb-storage` by its quirk list). `os/hardware.txt` lists the common
enclosure and dock bridge chips (JMicron JMS567, JMS578 and JMS583,
ASMedia ASM1051E/1153E and ASM2362, Realtek RTL9210, VIA VL711 and
VL715/716) and some drives sold whole, by USB ID and interface, and the
build checks that each loads the driver it should; the boot test runs a
disk on `uas`. A Seagate Backup Plus portable drive has run on `uas` on a
ZimaBoard, as parity and as the cache.

Their health (SMART) is read through the bridge when it passes ATA
commands (most do; `smartctl -d sat`), and they spin down the same way.
Tools › Hardware › USB Devices on the web page shows each device's driver and
link speed: a disk on 480 Mbit/s is on a USB 2 port, cable or hub.

For an array, prefer USB 3 ports, short cables, and enclosures with their
own power for 3.5" disks; avoid hubs. An enclosure or dock with several
bays has one bridge for all of them: if it resets or loses power, every
disk in it drops at once, so do not keep more disks in one than parity
covers.

Known gaps, noted in the list: the USB-C controller of NVIDIA Turing
cards (Debian's kernel has no `ucsi_ccg`; the port still works as USB).
To add a device, add its line (`lspci -nn` shows the ID
and class) and rebuild.

### UGREEN NASync DXP4800, DXP4800 Plus, DXP6800 Pro, DXP8800 Plus

These are x86-64 PCs with UEFI, so Paritas boots on them from a USB stick
like any other: their drive bays (ASMedia ASM1164 and the Intel chipset's
SATA), M.2 NVMe slots, network (Aquantia AQC113 10GbE, Intel I226-V
2.5GbE), Intel graphics with its firmware, Thunderbolt 4, the SMBus that
drives the front-panel LEDs, and the ITE IT8613E fan and temperature chip
are in `os/hardware.txt`. The IDs come from community `lspci` reports, not
yet from a unit of each model.

Not yet done: the front-panel disk LEDs and fan control (UGOS drives
them; on Paritas the LEDs stay as the firmware leaves them and the fans
follow the BIOS), and mapping each bay number to its disk. Community
guides for other systems say to turn off the BIOS watchdog and UGOS's own
boot entry before booting another system, and to boot from the USB stick
from the BIOS boot menu; this is unconfirmed for Paritas until tested on
a unit.

### Not supported: ARM NAS boxes (Buffalo LinkStation and others)

Paritas runs on x86-64 PCs with UEFI. Older NAS boxes such as the Buffalo
LinkStation Pro Quad (LS-Q4.0TL/R5, LS-QVL) cannot run it, and no port is
planned:

- **CPU:** Marvell Kirkwood (88F6281/88F6282, ARMv5TE, about 1.2–1.6 GHz,
  one core). Debian 13 has no kernel for it any more (armel keeps only the
  Raspberry Pi 1 and Zero), and Debian 14 drops armel entirely; Paritas
  would need its own kernel and its own build of every package.
- **Memory:** 256 MB. The Paritas OS runs from RAM (its system alone is
  larger than that), and the web interface, Samba and parity rebuilds
  each need more.
- **Boot:** U-Boot from on-board flash, loading the kernel from the first
  disk; no UEFI, and no booting from a USB stick without replacing the
  boot loader (with a serial console, and the risk of an unbootable box).
- **Speed:** parity is computed by the CPU; with no SIMD at about 1.2 GHz,
  parity checks and rebuilds of large disks would take days, and file
  sharing would stay well below gigabit speed.

Such a box can still serve as a backup target, running its own firmware,
for a Paritas server; or its disks can be moved to a Paritas server.

## Testing

On the dev VM (Debian 13), as root:

- `os/test/boot-test.sh out/paritas-<version>.img` boots the image in QEMU
  with UEFI firmware (OVMF), the stick and the data disks all on USB, as
  on a small board with USB drives (one of them on USB Attached SCSI, the
  `uas` driver of most USB 3 enclosures). First boot: checks the
  services, that the USB disk on `uas` is found and offered, the Hardware
  pages and the diagnostics report (with no serial number, MAC or IP
  address left in it), creates an array, formats a disk, makes a share, a user and a
  web password, signs in over SMB, runs a Compose project (on an image
  made from the system's own programs: the test has no internet) through
  a stop and start of the array, and sets root's password (from the web
  page), the host name, time zone, a fixed address that waits to be
  confirmed (and one undone by itself) and another SSH key (from the
  shell). Second boot: checks that all of it was kept, that the array and
  the Compose project started by themselves, and that going back to DHCP
  works. A third start follows a crash. Then fifteen parts go on, each from a copy
  of the disks as they are by then: *missing* starts without a disk, and restores
  a new stick's settings; *updates* has a changed release refused, one uploaded
  on the web page installed and started, a rollback, a release whose system cannot
  start, so the previous version starts instead by itself, and one that
  hangs, restarted by the watchdog (QEMU's i6300esb); *disks* takes disks out,
  damages a file behind the array's back, changes disks for larger ones, and
  has a UPS run empty; *machines* runs virtual machines, and stops the server while one starts; *copies* has transfers on a schedule, Time
  Machine and a cache on two disks; *alone* has Mirror Backup's old copies removed, by the rule and by a thief, tries from a second network who may reach the
  server, and is an array that begins without parity; *crash* has the server die and
  the next one go on, and the machine turned off with none; *stops* has Docker give up on a
  container, a program in a disk and something mounted in one, each as the array or the machine is stopped; *newstick* makes another drive a copy of the stick, and starts from it; *remotes* mounts shares of another
  computer, which is this one's own Samba, and has it stop, or swallow every packet, answer on a port of its own, or refuse the password; *arrays* has a second array beside the
  first, each of them alone, and `paritas drives` with every disk once; it is made, renamed, stopped, forgotten and added again
  while the server runs, its parity is made anew after a power cut or a dead server, and shares are moved between the two, with the server killed, the power cut, and no room left in the middle of it; *pools* has pools beside the array, with disks that are pulled out, and a power cut; *locked* has an
  encrypted array and pool: nothing of their files can be read on the disks, all waits for the passphrase after a start, also after a power cut, and a server that is
  killed goes on without it; *cuts* cuts the power
  while settings are written, and while the mover runs; *torn* does so just after an update, a rollback and a new version's first start. They run side by side, as many as fit in the memory that is free,
  as most of the time is spent waiting, or one after another
  (`BOOT_TEST_TOGETHER=yes` or `no` says which). `BOOT_TEST_PARTS="copies disks"` runs some of them only. With
  `BOOT_TEST_FROM="paritas-0.2.0.img.xz paritas-0.3.0.img.xz"`, the images of earlier
  releases, a server is set up with each, updated to this image, and taken back, with its
  files, shares, users, settings and parity checked each time; 0.9.11 and 0.9.12, which know of one array, are also gone back to with
  two, and with a share moved half way from one to the other. Another part, *stacks*, runs
  every stack of *Docker › Templates* for real; it needs the internet and an hour, so it is run
  before each release only (the script's first lines say how). The image must
  be signed, with its zip beside it. Needs
  `qemu-system-x86 ovmf mtools curl smbclient openssl python3`.
- `os/test/usb-tool-test.sh out/paritas-<version>` tests `paritas-usb` on
  a loop device: its refusals, writing a stick from the zip with saved
  settings, updating it from the folder while keeping them, and then boots
  the stick it wrote with `boot-test.sh`.

The first hardware target is a ZimaBoard with USB drives standing in for
hard disks.
