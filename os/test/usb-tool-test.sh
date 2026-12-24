#!/bin/bash
# Tests paritas-usb on a loop device (an 8 GB file, the smallest stick): writes a stick from the
# build's zip, with saved settings; updates it from the build's folder,
# keeping the settings; then boots it (os/test/boot-test.sh).
#
#   os/test/usb-tool-test.sh out/paritas-<version>
#
# Run as root, after `cargo build --release` (here, for paritas-usb) and
# os/build.sh.
set -euo pipefail
release=$(realpath "$1")
here=$(cd "$(dirname "$0")" && pwd)
tool=$(dirname "$(dirname "$here")")/target/release/paritas-usb
work=$(mktemp -d /var/tmp/paritas-usb-test.XXXXXX)
loop=
cleanup() {
  mountpoint -q $work/mnt 2> /dev/null && umount $work/mnt
  [ -n "$loop" ] && losetup -d $loop
  rm -rf "$work"
}
trap cleanup EXIT
pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1"; exit 1; }

truncate -s 8000000000 $work/stick.img
loop=$(losetup -P -f --show $work/stick.img)
mkdir -p $work/saved/paritas $work/mnt
echo saved-host > $work/saved/hostname
echo '{"shares":[]}' > $work/saved/paritas/shares.json

$tool write "$release" $loop --yes > /dev/null 2> $work/err && fail "a loop device without --any-disk"
grep -q "not a USB disk" $work/err && pass "refuses a disk not on USB" || { cat $work/err; fail "refusal message"; }
$tool write $work $loop --yes --any-disk > /dev/null 2> $work/err && fail "not a release"
pass "refuses what is not a release"
$tool write "$release.zip" $loop --yes --any-disk --config $work/saved || fail "write a stick"
pass "writes a stick from the zip"

check_stick() {
  mount -o ro ${loop}p1 $work/mnt
  test "$(blkid -s LABEL -o value ${loop}p1)" = PARITAS || fail "label"
  cmp -s $work/mnt/paritas/filesystem.squashfs "$release/paritas/filesystem.squashfs" || fail "system image"
  test -f $work/mnt/EFI/BOOT/BOOTX64.EFI || fail "boot loader"
  test "$(cat $work/mnt/config/hostname)" = saved-host || fail "saved settings"
  test -f $work/mnt/config/README.txt || fail "the release's config files"
  umount $work/mnt
}
check_stick
pass "the stick has the system, the boot loader and the saved settings"
test "$(sfdisk --part-type $loop 1)" = C12A7328-F81F-11D2-BA4B-00A0C93EC93B && pass "as an EFI system partition"

mount ${loop}p1 $work/mnt
echo changed > $work/mnt/paritas/version
echo kept > $work/mnt/config/hostname
umount $work/mnt
$tool update "$release" $loop || fail "update"
mount -o ro ${loop}p1 $work/mnt
test "$(cat $work/mnt/paritas/version)" = "$(cat "$release/paritas/version")" || fail "update replaced the system"
test "$(cat $work/mnt/config/hostname)" = kept || fail "update kept the settings"
umount $work/mnt
pass "update replaces the system and keeps the settings"

mount ${loop}p1 $work/mnt
echo -n > $work/mnt/config/hostname   # the boot test expects the default name
umount $work/mnt
losetup -d $loop
loop=
ln -s "$release.zip" $work/stick.zip   # the boot test installs it as an update
"$here/boot-test.sh" $work/stick.img
