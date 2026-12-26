#!/bin/bash
# Publishes a Paritas OS release on GitHub (see docs/os.md, "Releases"),
# after a signed build:
#
#   sudo PARITAS_SIGNING_KEY=KEY os/build.sh VERSION
#   PARITAS_SIGNING_KEY=KEY tools/release/publish.sh VERSION [NOTES.md]
#
# The release gets the zip (what the updater and paritas-usb install), the
# raw stick image compressed (for Rufus, Etcher or dd), and SHA256SUMS over
# all with its minisign signature, for checking a download by hand:
#
#   minisign -Vm SHA256SUMS -P PUBLIC-KEY && sha256sum -c SHA256SUMS
#
# It also gets the source code of the Debian packages in the image, as their
# licenses ask (tools/release/sources.py, run first into out/sources-VERSION/),
# in files that stay below GitHub's 2 GiB, and it is not published without.
#
# A version with a '-' (0.2.0-rc.1) is published as a test release, which
# the updater does not offer by default. Without NOTES.md, GitHub writes
# the notes from the commits since the last release.
#
# Needs: gh (logged in, with rights on the repository), minisign, xz, unzip.
set -euo pipefail
version=${1:?usage: $0 VERSION [NOTES.md]}
notes=${2:-}
repo=$(cd "$(dirname "$0")/../.." && pwd)
out=$repo/out
key=${PARITAS_SIGNING_KEY:?set PARITAS_SIGNING_KEY to the release key (a minisign secret key)}
zip=$out/paritas-$version.zip
img=$out/paritas-$version.img
for tool in gh minisign xz unzip; do
  command -v $tool > /dev/null || { echo "missing $tool" >&2; exit 1; }
done
[ -f "$zip" ] && [ -f "$img" ] || { echo "build it first: os/build.sh $version" >&2; exit 1; }

# The updater takes only a system signed with a key in
# runtime/crates/paritasd/release-key.pub. Each is tried by itself: of a file
# with several keys, minisign -p reads the first alone.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unzip -q "$zip" "paritas-$version/paritas/SHA256SUMS" "paritas-$version/paritas/SHA256SUMS.minisig" -d "$tmp" \
  || { echo "$zip is not signed: build it with PARITAS_SIGNING_KEY" >&2; exit 1; }
public=
while read -r k; do
  if minisign -V -q -P "$k" -m "$tmp/paritas-$version/paritas/SHA256SUMS" \
    -x "$tmp/paritas-$version/paritas/SHA256SUMS.minisig" 2> /dev/null; then public=$k; fi
done < <(tr -d '\r' < "$repo/runtime/crates/paritasd/release-key.pub" | sed -e '/^untrusted comment:/d' -e '/^ *$/d')
[ -n "$public" ] \
  || { echo "$zip is not signed with a key in runtime/crates/paritasd/release-key.pub" >&2; exit 1; }
echo "== signed with $public"

echo "== compressing the image"
xz -T0 -k -f "$img"

echo "== sources"
src=$out/sources-$version
[ -d "$src" ] || { echo "no $src: tools/release/sources.py out/sources-$version.tsv $src" >&2; exit 1; }
rm -f "$out/paritas-$version-sources-"*.tar
cp "$out/sources-$version.tsv" "$src/SOURCES.tsv"
# Whole files in each part, so that each opens by itself.
part=1 bytes=0
: > "$tmp/part-1"
while IFS=$'\t' read -r size file; do
  if [ $((bytes + size)) -gt 1800000000 ] && [ "$bytes" -gt 0 ]; then
    part=$((part + 1)) bytes=0
    : > "$tmp/part-$part"
  fi
  printf '%s\n' "$file" >> "$tmp/part-$part"
  bytes=$((bytes + size + 1024))
done < <(find "$src" -maxdepth 1 -type f -printf '%s\t%f\n' | sort -t $'\t' -k2)
sources=()
for i in $(seq 1 $part); do
  file=paritas-$version-sources-$i.tar
  tar -C "$src" --owner=0 --group=0 --numeric-owner -cf "$out/$file" -T "$tmp/part-$i"
  sources+=("$file")
done

echo "== checksums"
(cd "$out" && sha256sum "paritas-$version.zip" "paritas-$version.img.xz" "${sources[@]}" > SHA256SUMS)
minisign -S -l -s "$key" -m "$out/SHA256SUMS" -x "$out/SHA256SUMS.minisig" \
  -t "paritas $version release files" > /dev/null
minisign -V -q -P "$public" -m "$out/SHA256SUMS" -x "$out/SHA256SUMS.minisig" \
  || { echo "the zip was signed with another key than this one" >&2; exit 1; }
cat "$out/SHA256SUMS"

echo "== publishing v$version"
args=(--repo ParitasStorage/ParitasOS --title "Paritas $version")
case $version in *-*) args+=(--prerelease) ;; esac
if [ -n "$notes" ]; then args+=(--notes-file "$notes"); else args+=(--generate-notes); fi
gh release create "v$version" "${args[@]}" \
  "$zip" "$img.xz" "$out/SHA256SUMS" "$out/SHA256SUMS.minisig" "${sources[@]/#/$out/}"
echo "== done"
