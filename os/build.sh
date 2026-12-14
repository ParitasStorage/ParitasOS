#!/bin/bash
# Builds the Paritas OS (see docs/adr/0005-os-image.md):
#
#   out/paritas-<version>/        the USB stick's files
#   out/paritas-<version>.zip     the same, zipped (for the media tool)
#   out/paritas-<version>.img     a raw disk image of a stick (for dd, Rufus, Etcher)
#
# Run as root on Debian 13 (trixie), from the repository, after
# `cargo build --release`:
#
#   sudo os/build.sh [VERSION]
#
# Needs: mmdebstrap squashfs-tools dosfstools mtools fdisk zip
# (apt install mmdebstrap squashfs-tools dosfstools mtools fdisk zip).
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(dirname "$here")
version=${1:-$(sed -n 's/^version = "\(.*\)"/\1/p' "$repo/crates/paritas-cli/Cargo.toml" | head -1)}
suite=trixie
mirror=${MIRROR:-http://deb.debian.org/debian}
out="$repo/out"
work="$out/work"
root="$work/root"
stick="$out/paritas-$version"

[ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 1; }
binary="$repo/target/release/paritas"
[ -x "$binary" ] || { echo "build it first: cargo build --release" >&2; exit 1; }
for tool in mmdebstrap mksquashfs mkfs.vfat mcopy sfdisk zip; do
  command -v $tool > /dev/null || { echo "missing $tool (see the header of $0)" >&2; exit 1; }
done

echo "== building Paritas $version"
rm -rf "$work" "$stick" "$stick.zip" "$stick.img"
mkdir -p "$work" "$stick"

# The packages, one per line in packages.txt (comments with #).
packages=$(sed -e 's/#.*//' "$here/packages.txt" | tr -s ' \n' ',' | sed 's/^,//; s/,$//')

echo "== root file system"
# Documentation, manuals and translations are left out; copyright files
# are kept.
mmdebstrap --variant=minbase --components=main,non-free-firmware \
  --include="$packages" \
  --dpkgopt=path-exclude=/usr/share/man/* \
  --dpkgopt=path-exclude=/usr/share/info/* \
  --dpkgopt=path-exclude=/usr/share/doc/* \
  --dpkgopt=path-include=/usr/share/doc/*/copyright \
  --dpkgopt=path-exclude=/usr/share/locale/* \
  --dpkgopt=path-include=/usr/share/locale/locale.alias \
  --dpkgopt=path-exclude=/usr/share/lintian/* \
  --customize-hook="copy-in '$here/overlay/.' /" \
  --customize-hook="upload '$binary' /usr/local/sbin/paritas" \
  --customize-hook="copy-in '$repo/contrib/systemd/paritas.service' '$repo/contrib/systemd/paritas-web.service' /etc/systemd/system" \
  --customize-hook="copy-in '$repo/contrib/udev/61-paritas.rules' /etc/udev/rules.d" \
  --customize-hook="chroot \"\$1\" /usr/local/lib/paritas/configure-image '$version'" \
  "$suite" "$root" "$mirror"

echo "== hardware support"
# Every device listed in hardware.txt finds its driver and firmware.
bash "$here/hardware-check.sh" "$root" > "$out/hardware-$version.txt" \
  || { grep -B1 MISSING "$out/hardware-$version.txt" >&2; exit 1; }
tail -n 1 "$out/hardware-$version.txt"

echo "== stick files"
mkdir -p "$stick/EFI/BOOT" "$stick/EFI/debian" "$stick/paritas" "$stick/config"
cp "$root/usr/lib/shim/shimx64.efi.signed" "$stick/EFI/BOOT/BOOTX64.EFI"
cp "$root/usr/lib/shim/mmx64.efi.signed" "$stick/EFI/BOOT/mmx64.efi"
cp "$root/usr/lib/grub/x86_64-efi-signed/grubx64.efi.signed" "$stick/EFI/BOOT/grubx64.efi"
# Debian's signed GRUB reads /EFI/debian/grub.cfg; the copy in EFI/BOOT is
# for other GRUBs.
cp "$here/grub.cfg" "$stick/EFI/debian/grub.cfg"
cp "$here/grub.cfg" "$stick/EFI/BOOT/grub.cfg"
cp "$root"/boot/vmlinuz-* "$stick/paritas/vmlinuz"
cp "$root"/boot/initrd.img-* "$stick/paritas/initrd.img"
cp -r "$here/stick-config/." "$stick/config/"
echo "$version" > "$stick/paritas/version"

# The stick does not need the kernel twice, nor the boot loader packages'
# files, in the image.
rm -f "$root"/boot/vmlinuz-* "$root"/boot/initrd.img-*
mksquashfs "$root" "$stick/paritas/filesystem.squashfs" \
  -comp zstd -Xcompression-level 19 -noappend -quiet \
  -e boot/grub -e var/cache/apt -e var/lib/apt/lists

echo "== zip"
(cd "$out" && zip -qr "paritas-$version.zip" "paritas-$version")

echo "== disk image"
# GPT with one EFI system partition, FAT32, labelled PARITAS, starting at
# 1 MiB; sized to the files plus room for settings and an update.
files_mib=$(du -sm "$stick" | cut -f1)
part_mib=$(( (files_mib * 2 + 256 + 63) / 64 * 64 ))
fat="$work/fat.img"
rm -f "$fat"
mkfs.vfat -F 32 -n PARITAS -C "$fat" $(( part_mib * 1024 )) > /dev/null
MTOOLS_SKIP_CHECK=1 mcopy -s -i "$fat" "$stick"/* ::/
truncate -s $(( (part_mib + 2) * 1024 * 1024 )) "$stick.img"
printf 'label: gpt\nstart=2048, size=%d, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="PARITAS"\n' \
  $(( part_mib * 2048 )) | sfdisk -q "$stick.img"
dd if="$fat" of="$stick.img" bs=1M seek=1 conv=notrunc status=none

rm -rf "$work"
echo "== done"
ls -l "$stick/paritas" "$stick.zip" "$stick.img"
