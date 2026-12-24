# Installation

## What you need

- **A PC with a 64-bit Intel or AMD processor and UEFI.** Nearly every PC made
  in the last ten years will do. ARM boards and old BIOS-only machines will
  not.
- **Memory:** the system runs from memory. 4 GB is a sensible least, and more
  helps if you run containers or virtual machines.
- **A USB drive of 16 GB or more**, which the server starts from. Everything
  on it is erased. A small one from a known maker is best: it stays plugged
  in for years.
- **Two disks or more**, of any size: at least one for parity and one for
  files. They must be empty, or hold nothing you need.
- **A network cable** to your router. Wi-Fi cannot be used yet.
- Another computer, to make the USB drive and open the web page.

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
3. Choose **Fresh Install**, the version offered, and your USB drive. Look
   twice at its name and size: everything on it is erased.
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
it itself, as your router's page would. Choose to go on. To compare its
fingerprint first, log in as `root` on the server's own screen and run
`paritas certificate show`. You can also [use a certificate of your
own](First-Setup.md#a-certificate-of-your-own) later.

**The page asks for a setup code?** Then the drive was made without a password:
from the image file, or with another program. The code is on the server's own
screen, and in `config/paritas/web-password.code` on the drive.

**The page does not open?** The server's screen shows its addresses: try
`https://` and one of those. More in [Troubleshooting](Troubleshooting.md).

Next: [First Setup](First-Setup.md).
