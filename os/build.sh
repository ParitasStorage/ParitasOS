#!/bin/bash
# Builds the Paritas OS (see docs/adr/0005-os-image.md):
#
#   out/paritas-<version>/        the USB stick's files
#   out/paritas-<version>.zip     the same, zipped (for the media tool)
#   out/paritas-<version>.img     a raw disk image of a stick (for dd, Rufus, Etcher)
#   out/packages-<version>.tsv    the Debian packages in it (for DEPENDENCIES.md)
#
# Run as root on Debian 13 (trixie), from the repository, after building
# the runtime (the submodule runtime/, github.com/ParitasStorage/Paritas):
#
#   git submodule update --init
#   (cd runtime && cargo build --release)
#
#   sudo [PARITAS_SIGNING_KEY=KEY] os/build.sh [VERSION]
#
# With PARITAS_SIGNING_KEY, a minisign secret key without a password, the
# release is signed: paritas/SHA256SUMS lists every file's SHA-256 and
# paritas/SHA256SUMS.minisig signs it. The updater takes only releases
# signed with a key in runtime/crates/paritasd/release-key.pub (docs/os.md, "Updates").
#
# Needs: mmdebstrap squashfs-tools dosfstools mtools fdisk zip, and
# minisign to sign (apt install mmdebstrap squashfs-tools dosfstools mtools
# fdisk zip minisign).
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(dirname "$here")
runtime="$repo/runtime"
version=${1:-$(sed -n 's/^version = "\(.*\)"/\1/p' "$runtime/crates/paritas-cli/Cargo.toml" | head -1)}
suite=trixie
mirror=${MIRROR:-http://deb.debian.org/debian}
out="$repo/out"
work="$out/work"
root="$work/root"
stick="$out/paritas-$version"

[ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 1; }
[ -f "$runtime/Cargo.toml" ] || { echo "no runtime: git submodule update --init" >&2; exit 1; }
binary="$runtime/target/release/paritas"
[ -x "$binary" ] || { echo "build it first: (cd runtime && cargo build --release)" >&2; exit 1; }
key=${PARITAS_SIGNING_KEY:-}
tools="mmdebstrap mksquashfs mkfs.vfat mcopy sfdisk zip"
[ -z "$key" ] || tools="$tools minisign"
for tool in $tools; do
  command -v $tool > /dev/null || { echo "missing $tool (see the header of $0)" >&2; exit 1; }
done
[ -z "$key" ] || [ -r "$key" ] || { echo "cannot read the signing key $key" >&2; exit 1; }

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
  --customize-hook="copy-in '$runtime/contrib/systemd/paritas.service' '$runtime/contrib/systemd/paritas-web.service' /etc/systemd/system" \
  --customize-hook="copy-in '$runtime/contrib/udev/61-paritas.rules' /etc/udev/rules.d" \
  --customize-hook="chroot \"\$1\" /usr/local/lib/paritas/configure-image '$version'" \
  "$suite" "$root" "$mirror"

echo "== package list"
# Every Debian package in the image, with its version and source package,
# for tracking vulnerabilities (tools/deps/update-deps.py puts it in
# DEPENDENCIES.md).
dpkg-query --admindir="$root/var/lib/dpkg" -W \
  -f '${Package}\t${Version}\t${source:Package}\t${source:Version}\n' \
  | sort > "$out/packages-$version.tsv"
echo "$(wc -l < "$out/packages-$version.tsv") packages: $out/packages-$version.tsv"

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

echo "== signature"
if [ -n "$key" ]; then
  # Paths as on the stick, in a stable order.
  (cd "$stick" && find EFI paritas -type f | LC_ALL=C sort | xargs sha256sum) \
    > "$work/SHA256SUMS"
  mv "$work/SHA256SUMS" "$stick/paritas/SHA256SUMS"
  minisign -S -l -s "$key" -m "$stick/paritas/SHA256SUMS" \
    -x "$stick/paritas/SHA256SUMS.minisig" -t "paritas $version" > /dev/null
  echo "signed: $(sed -n 1p "$stick/paritas/SHA256SUMS.minisig")"
else
  echo "not signed (no PARITAS_SIGNING_KEY): the updater will not take this release"
fi

echo "== zip"
(cd "$out" && zip -qr "paritas-$version.zip" "paritas-$version")

echo "== disk image"
# GPT with one EFI system partition, FAT32, labelled PARITAS, starting at
# 1 MiB; sized for three systems (the one running, the previous one kept
# to start instead, and an update) plus room for settings. paritas-usb
# makes the partition fill the stick instead.
files_mib=$(du -sm "$stick" | cut -f1)
part_mib=$(( (files_mib * 3 + 256 + 63) / 64 * 64 ))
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
