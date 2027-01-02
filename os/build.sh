#!/bin/bash
# Builds the Paritas OS (see docs/adr/0005-os-image.md):
#
#   out/paritas-<version>/        the USB stick's files
#   out/paritas-<version>.zip     the same, zipped (for the media tool)
#   out/paritas-<version>.img     a raw disk image of a stick (for dd, Rufus, Etcher)
#   out/packages-<version>.tsv    the Debian packages in it (for DEPENDENCIES.md)
#   out/sources-<version>.tsv     the source packages of those (for tools/release/sources.py)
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
# signed with a key in runtime/crates/paritasd/release-key.pub (docs/os.md, "Updates"),
# or by a test build's key (docs/os.md, "Test builds").
# The last steps (signing, the zip, the image) are os/pack.sh.
#
# Needs: mmdebstrap squashfs-tools dosfstools mtools fdisk zip kmod, and
# minisign to sign (apt install mmdebstrap squashfs-tools dosfstools mtools kmod
# fdisk zip minisign).
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(dirname "$here")
runtime="$repo/runtime"
version=${1:-$(sed -n 's/^version = "\(.*\)"/\1/p' "$runtime/crates/paritas-cli/Cargo.toml" | head -1)}
suite=trixie
mirror=${MIRROR:-http://deb.debian.org/debian}
# Debian's fixes between its regular updates come from an archive of their own,
# and mmdebstrap asks the one that it is given, only.
security=${SECURITY_MIRROR:-http://security.debian.org/debian-security}
archives=(
  "deb $mirror $suite main non-free-firmware"
  "deb $mirror $suite-updates main non-free-firmware"
  "deb $security $suite-security main non-free-firmware"
)
out="$repo/out"
work="$out/work"
root="$work/root"
stick="$out/paritas-$version"

[ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 1; }
[ -f "$runtime/Cargo.toml" ] || { echo "no runtime: git submodule update --init" >&2; exit 1; }
binary="$runtime/target/release/paritas"
[ -x "$binary" ] || { echo "build it first: (cd runtime && cargo build --release)" >&2; exit 1; }
key=${PARITAS_SIGNING_KEY:-}
tools="mmdebstrap mksquashfs mkfs.vfat mcopy sfdisk zip modinfo"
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
# are kept. So is initramfs-tools' kms hook, which puts the i915, radeon
# and nouveau drivers in the initrd, with their firmware (about half of
# it): the initrd only finds the stick and mounts the system image, with
# the firmware's text console, and the drivers load from the image once
# it runs.
mmdebstrap --variant=minbase --components=main,non-free-firmware \
  --include="$packages" \
  --dpkgopt=path-exclude=/usr/share/man/* \
  --dpkgopt=path-exclude=/usr/share/info/* \
  --dpkgopt=path-exclude=/usr/share/doc/* \
  --dpkgopt=path-include=/usr/share/doc/*/copyright \
  --dpkgopt=path-exclude=/usr/share/locale/* \
  --dpkgopt=path-include=/usr/share/locale/locale.alias \
  --dpkgopt=path-exclude=/usr/share/lintian/* \
  --dpkgopt=path-exclude=/usr/share/initramfs-tools/hooks/kms \
  --customize-hook="copy-in '$here/overlay/.' /" \
  --customize-hook="upload '$binary' /usr/local/sbin/paritas" \
  --customize-hook="copy-in '$runtime/contrib/systemd/paritas.service' '$runtime/contrib/systemd/paritas-gone.service' '$runtime/contrib/systemd/paritas-web.service' /etc/systemd/system" \
  --customize-hook="copy-in '$runtime/contrib/udev/61-paritas.rules' /etc/udev/rules.d" \
  --customize-hook="chroot \"\$1\" /usr/local/lib/paritas/configure-image '$version'" \
  --customize-hook="bash '$here/build-packages.sh' \"\$1\" '$stick/paritas/packages' '$work/packages.tsv' '$work/built-using.txt'" \
  "$suite" "$root" "${archives[@]}"

# A build that missed one of them would look like any other.
for of in "$suite" "$suite-updates" "$suite-security"; do
  grep -q "^deb .* $of " "$root/etc/apt/sources.list" || { echo "the packages are not from $of" >&2; exit 1; }
done

echo "== package list"
# Every Debian package in the image, with its version and source package,
# for tracking vulnerabilities (tools/deps/update-deps.py puts it in
# DEPENDENCIES.md), and those of the optional packages (os/packages/).
{
  dpkg-query --admindir="$root/var/lib/dpkg" -W \
    -f '${Package}\t${Version}\t${source:Package}\t${source:Version}\n'
  cat "$work/packages.tsv"
} | sort -u > "$out/packages-$version.tsv"
echo "$(wc -l < "$out/packages-$version.tsv") packages: $out/packages-$version.tsv"
# Their source packages, and those that programs have parts of: a list such as
# "linux (= 6.12.117-1), golang-1.24 (= 1.24.4-1)". A release comes with them.
dpkg-query --admindir="$root/var/lib/dpkg" -W -f '${Built-Using}\n${Static-Built-Using}\n' >> "$work/built-using.txt"
{
  cut -f3,4 "$out/packages-$version.tsv"
  tr ',' '\n' < "$work/built-using.txt" | sed -n 's/^ *\([^ ]*\) (= \([^)]*\)).*/\1\t\2/p'
} | sort -u > "$out/sources-$version.tsv"
echo "$(wc -l < "$out/sources-$version.tsv") source packages: $out/sources-$version.tsv"

# Half of the Wi-Fi firmware is for nothing that this system can have. It goes
# before the check, which then tells if something needed went with it.
echo "== unused firmware"
unused=$(bash "$here/firmware-unused.sh" "$root")
(cd "$root" && xargs -d '\n' du -cm <<< "$unused" | tail -n 1 && xargs -d '\n' rm -r <<< "$unused")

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
# files (copied above), in the image. Nor does the running system need
# what is left out below (see docs/os.md, "What the image leaves out"):
# GRUB's modules and tools; and containerd's debugging client (ctr) and
# old shims (Docker 26 uses runc-v2's); and QEMU's other emulators and
# helpers, its firmware for other processors, and UEFI firmware variants
# that paritas serve does not use (it uses OVMF_CODE_4M and OVMF_VARS_4M, and for Secure Boot
# OVMF_CODE_4M.secboot and OVMF_VARS_4M.ms).
rm -f "$root"/boot/vmlinuz-* "$root"/boot/initrd.img-*
leave_out=(
  usr/lib/grub usr/share/grub usr/lib/shim
  usr/bin/ctr usr/bin/containerd-shim usr/bin/containerd-shim-runc-v1
  usr/bin/qemu-system-i386 usr/bin/qemu-system-x86_64-microvm
  usr/bin/qemu-storage-daemon usr/bin/qemu-nbd usr/bin/qemu-io
  usr/bin/qemu-pr-helper usr/bin/qemu-vmsr-helper usr/lib/qemu/qemu-bridge-helper
  usr/share/ovmf/OVMF.fd
  usr/share/OVMF/OVMF_CODE_4M.secboot.strictnx.fd
  usr/share/qemu/skiboot.lid usr/share/qemu/slof.bin usr/share/qemu/trace-events-all
)
for p in "${leave_out[@]}"; do
  test -e "$root/$p" || { echo "nothing to leave out at /$p: update build.sh" >&2; exit 1; }
done
for p in "$root"/usr/bin/grub-* "$root"/usr/sbin/grub-* \
  "$root"/usr/share/qemu/{openbios,u-boot,hppa-firmware,palcode}* \
  "$root"/usr/share/OVMF/OVMF_VARS_4M.snakeoil.fd; do
  leave_out+=("${p#"$root"/}")
done
leave_out+=(boot/grub var/cache/apt var/lib/apt/lists)
mksquashfs "$root" "$stick/paritas/filesystem.squashfs" \
  -comp zstd -Xcompression-level 19 -noappend -quiet \
  -e "${leave_out[@]}"

rm -rf "$work"
# Signs (with PARITAS_SIGNING_KEY), zips and makes the disk image.
"$here/pack.sh" "$version"
echo "== done"
