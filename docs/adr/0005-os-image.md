# ADR 0005: The OS runs from RAM, booted from a USB stick that holds its settings

- **Status:** Accepted
- **Date:** 2026-12-12

## Context

Paritas is an appliance OS (README: a minimal Debian base, a read-only
system image, configuration kept separately on the USB stick, and a tool
that writes the stick). Data disks must all go to the array, so the system
cannot live on them. USB sticks are cheap but wear out under writes, and
users expect to recover by writing a new stick and copying their settings
over, as on Unraid. The first hardware target is an x86-64 board (a
ZimaBoard) booting from USB with UEFI.

## Decision

1. **The stick is one FAT32 partition labelled `PARITAS`** on a GPT disk
   (as an EFI system partition), readable and writable from Windows, macOS
   and Linux, so users can back it up, edit settings or replace files by
   hand. It holds:
   - `EFI/BOOT/BOOTX64.EFI` and `grubx64.efi`: Debian's signed shim and
     GRUB, so the stick boots with UEFI Secure Boot on as well as off.
   - `paritas/vmlinuz`, `paritas/initrd.img`, `paritas/filesystem.squashfs`:
     Debian's signed kernel, an initramfs with `live-boot`, and the whole
     system as one compressed, read-only image.
   - `config/`: everything the user sets. Nothing else on the stick
     changes while the system runs.
2. **The system runs from RAM.** `live-boot` copies the squashfs image to
   RAM (`toram=filesystem.squashfs`: that file only; a bare `toram`
   copies everything on the stick, both systems and Docker's image
   included, and when that does not fit in RAM it boots from the stick
   with the stick mounted read-only, so no setting can be saved) and
   stacks a RAM overlay on it, so the stick is not read
   after boot and is written only when settings change. Updating means
   replacing the files under `paritas/`; settings carry over.
3. **Settings are mapped in at boot.** An early service mounts the stick at
   `/boot` (vfat, files mode 0600, root only) and maps `config/` into the
   system: directories that services rewrite in place are bind-mounted
   (`/etc/paritas`, `/var/lib/paritas`, Samba's password database); files
   that tools replace whole are restored from the stick at boot and saved
   back when changed (Paritas users in `/etc/passwd` and `/etc/shadow`,
   SSH host keys); others are copied in when present (network settings,
   host name, SSH authorized keys).
4. **The image is built by a script, `os/build.sh`,** with `mmdebstrap`
   from Debian packages (stable, `main` and `non-free-firmware`), stripped
   of documentation, manuals and locales (keeping copyright files), plus
   the Paritas binary and its units and settings. It produces the stick's
   file tree (zipped, for the media tool) and a raw disk image of it (for
   `dd`, Rufus or Etcher).
5. **The media tool** writes a stick from that tree: it partitions and
   formats it as above and copies the files, keeping an existing stick's
   `config/` when updating.

## Consequences

- Hardware: UEFI on x86-64 first. Legacy BIOS boot and other
  architectures (arm64) are not covered yet.
- RAM: the system image (a few hundred MB) lives in RAM, as on Unraid.
- Logs live in RAM and are lost at reboot unless sent elsewhere.
- Secrets in `config/` (the web password hash, the TLS key, Samba's
  password database, SSH host keys) are as safe as the stick: anyone
  holding it can read them, as on Unraid.
- Debian's `live-boot` does the RAM overlay; Paritas only adds the mapping
  of settings, which keeps the image close to a stock Debian system and
  its security updates.
