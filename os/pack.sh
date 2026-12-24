#!/bin/bash
# Makes the release files from a built system's stick files
# (out/paritas-<version>/, from os/build.sh, which runs this last):
#
#   out/paritas-<version>.zip     the stick's files, zipped (for the media tool)
#   out/paritas-<version>.img     a raw disk image of a stick (for dd, Rufus, Etcher)
#
#   [PARITAS_SIGNING_KEY=KEY] os/pack.sh VERSION
#
# With PARITAS_SIGNING_KEY, a minisign secret key without a password, the
# release is signed first: paritas/SHA256SUMS lists every file's SHA-256
# and paritas/SHA256SUMS.minisig signs it; without it, a signature already
# there is removed. The release workflow (.github/workflows/release.yml)
# builds without the key and signs with this, so the key is never on the
# machine that runs the build.
#
# Needs no root. Needs: dosfstools mtools fdisk zip, and minisign to sign.
set -euo pipefail
# mkfs.vfat and sfdisk are in sbin, off a normal user's PATH.
PATH=$PATH:/usr/sbin:/sbin

version=${1:?usage: $0 VERSION}
repo=$(cd "$(dirname "$0")/.." && pwd)
out="$repo/out"
stick="$out/paritas-$version"
key=${PARITAS_SIGNING_KEY:-}
tools="mkfs.vfat mcopy sfdisk zip"
[ -z "$key" ] || tools="$tools minisign"
for tool in $tools; do
  command -v $tool > /dev/null || { echo "missing $tool (see the header of $0)" >&2; exit 1; }
done
[ -f "$stick/paritas/version" ] || { echo "build it first: os/build.sh $version" >&2; exit 1; }
[ "$(cat "$stick/paritas/version")" = "$version" ] \
  || { echo "$stick is version $(cat "$stick/paritas/version"), not $version" >&2; exit 1; }
[ -z "$key" ] || [ -r "$key" ] || { echo "cannot read the signing key $key" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
rm -f "$stick.zip" "$stick.img" "$stick/paritas/SHA256SUMS" "$stick/paritas/SHA256SUMS.minisig"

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
# The volume ID ("PARI") says it was written from an image: the system gives
# the stick one of its own at its first start (see paritas/flash).
mkfs.vfat -F 32 -n PARITAS -i 50415249 -C "$fat" $(( part_mib * 1024 )) > /dev/null
MTOOLS_SKIP_CHECK=1 mcopy -s -i "$fat" "$stick"/* ::/
truncate -s $(( (part_mib + 2) * 1024 * 1024 )) "$stick.img"
printf 'label: gpt\nstart=2048, size=%d, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="PARITAS"\n' \
  $(( part_mib * 2048 )) | sfdisk -q "$stick.img"
dd if="$fat" of="$stick.img" bs=1M seek=1 conv=notrunc status=none
ls -l "$stick/paritas" "$stick.zip" "$stick.img"
