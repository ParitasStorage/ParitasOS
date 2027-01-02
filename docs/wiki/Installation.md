# Installation

## What you need

| | Minimum | Recommended |
| --- | --- | --- |
| **Processor** | 64-bit Intel or AMD, 2 cores | 4 cores, from 2016 or later. For virtual machines: with *Intel VT-x* or *AMD-V* |
| **Firmware** | UEFI | UEFI |
| **Memory** | 4 GB | 8 GB with Docker; 16 GB or more with virtual machines. ECC, if the board takes it |
| **Boot drive** | USB, 8 GB | USB, 16 to 32 GB, from a known maker |
| **Disks** | 2: one for parity, one for files. (1 is enough to begin, without protection) | 3 or more on SATA, SAS or NVMe. From about 5 disks with files on, 2 for parity |
| **Cache** | None | An SSD, or two that mirror each other |
| **Network** | A cable, and a wired connection of any speed | 1 Gbit/s or faster |
| **Power** | | A UPS that tells the server when the power fails |

- *Processor:* nearly every PC made in the last ten years will do. ARM boards and old BIOS-only
  machines will not.
- *Memory:* the whole system runs from it. Give virtual machines and large apps theirs on top.
- *Boot drive:* everything on it is erased, and it stays plugged in for years. The system takes
  about 0.6 GB for each version, and keeps up to three during an update. Take 16 GB or more if
  Docker's data is to be on it.
- *Disks:* a parity disk and at least one data disk, of any size. You can begin with data disks alone, even just
  one, but until you add a parity disk, a disk that fails takes its files with it. They must be empty, or hold nothing you need. Disks on USB work, but their
  cables and enclosures fail more often than disks do.
- *Network:* a cable. The released versions cannot use Wi-Fi. The next one can: without a cable, it opens a [network of its
  own](Network.md#a-new-server-without-a-cable) to be set up in.
- You also need another computer, to make the USB drive and open the web page.
- Take a PC that is free for this: it can do nothing else while it is your server. It needs a screen and a
  keyboard until it starts from the USB drive, and not after that.

### With many or large disks

| Grows with | What | How much |
| --- | --- | --- |
| Number of data disks | Memory | About 55 MB for each when all are busy: 1.6 GB in all with 24 |
| Number of disks | The connection they share | A parity check or a rebuild reads all disks at once, each at about 200 MB/s. Behind one USB port or a small card they slow each other down |
| Number of disks | Power | A hard disk takes 20 to 30 W as it starts, and all start together |
| The largest disk | The size of parity | Each parity disk has to be at least as large |
| The largest disk | Time for a check or a rebuild | Roughly a day and a half for 20 TB, however many disks there are |

The *total* capacity needs nothing more: not more memory, as with ZFS, nor a larger boot drive. The
one exception is checking the filesystem of a disk with many millions of files, which goes faster
with more memory. An array has at most 251 data disks and 6 parity disks.

<details><summary>Where these numbers come from</summary>

The released system was started in a virtual machine with 2 processor cores, three data disks and
Docker running. It was then updated during a parity check, while files were written:

| Memory | Least that was free |
| --- | --- |
| 1.5 GB | 14 MB |
| 2 GB | 0.4 GB |
| 3 GB | 1.2 GB |
| 4 GB | 2.2 GB |

So less than 4 GB can work, but leaves little for more disks and later versions. Every version is
also tested with 3 GB of memory and a boot drive of 4 GB. With 8, 16 and 24 data disks, all
written to and read from at once, the server took 0.75, 1.1 and 1.6 GB. The recommendations are our judgement, not
measurements. The slowest computer it is used on is a board with an Intel Celeron N3450 (4 cores,
2016) and 8 GB.

</details>

**Which disk for parity?** The largest. A parity disk must be at least as large
as the largest data disk. You can change it for a larger one later
([Move to Larger Disks](Move-to-Larger-Disks.md)).

## Make the USB drive

1. Download **Paritas Installer** for your computer from its
   [releases page](https://github.com/ParitasStorage/Paritas-Installer/releases).
   There is nothing to install: it is one file.

   | Your computer | File |
   | --- | --- |
   | Windows 10 or 11 | `Paritas-Installer-<version>-windows-x64.exe` |
   | macOS 11 or later | `Paritas-Installer-<version>-macos.zip` |
   | Linux (x86-64) | `Paritas-Installer-<version>-linux-x64.tar.gz` |

2. Start it. Your computer may warn that it does not know the maker:
   - *Windows* says "Windows protected your PC": choose **More info**, then
     **Run anyway**.
   - *macOS* refuses: open **System Settings › Privacy & Security** and choose
     **Open Anyway**.
3. Choose **Fresh Install**, the version, and your USB drive. Look
   twice at its name and size: everything on it is erased.
   **Until 1.0.0, tick *Show development versions*** where you choose the version:
   every release before it is a test version, and is not listed otherwise.
4. Choose a password. It is for the web page, and for `root` on the server's
   own screen. You can also give the server a name, a time zone and an SSH
   key.

The installer checks that the version was signed by the Paritas project, and
reads the drive back after writing it.

## Start the server from it

1. Plug the drive into the server, and connect the network cable.
2. Turn it on, and open its boot menu (often F8, F11 or F12) or its BIOS
   settings (often Del or F2). Choose the USB drive, and make it the first to
   start from. Secure Boot can stay on.
3. After a minute, open **`https://paritas.local`** on another computer in the
   same network, or `https://<name>.local` if you gave it a name.

**Your browser warns about the certificate.** That is expected: the server made
it itself, as your router's page would. Choose to go on: often **Advanced**, then *Proceed* or *Accept the
Risk*; in Safari **Show Details**, then *visit this website*. To compare its
fingerprint first, log in as `root` on the server's own screen and run
`paritas certificate show`. You can also [use a certificate of your
own](First-Setup.md#a-certificate-of-your-own) later.

**The page asks for a setup code?** Then the drive was made without a password:
from the image file, or with another program. The code is on the server's own
screen, and in `config/paritas/web-password.code` on the drive.

**The page does not open?** The server's screen shows its addresses: try
`https://` and one of those. More in [Troubleshooting](Troubleshooting.md).

Next: [First Setup](First-Setup.md).
