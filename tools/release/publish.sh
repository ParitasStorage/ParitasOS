#!/bin/bash
# Publishes a Paritas OS release on GitHub (see docs/os.md, "Releases"),
# after a signed build:
#
#   sudo PARITAS_SIGNING_KEY=KEY os/build.sh VERSION
#   PARITAS_SIGNING_KEY=KEY tools/release/publish.sh VERSION [NOTES.md]
#
# The release gets the zip (what the updater and paritas-usb install), the
# raw stick image compressed (for Rufus, Etcher or dd), and SHA256SUMS over
# both with its minisign signature, for checking a download by hand:
#
#   minisign -Vm SHA256SUMS -p release-key.pub && sha256sum -c SHA256SUMS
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
# runtime/crates/paritasd/release-key.pub.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unzip -q "$zip" "paritas-$version/paritas/SHA256SUMS" "paritas-$version/paritas/SHA256SUMS.minisig" -d "$tmp" \
  || { echo "$zip is not signed: build it with PARITAS_SIGNING_KEY" >&2; exit 1; }
minisign -V -q -p "$repo/runtime/crates/paritasd/release-key.pub" \
  -m "$tmp/paritas-$version/paritas/SHA256SUMS" -x "$tmp/paritas-$version/paritas/SHA256SUMS.minisig" \
  || { echo "$zip is not signed with the key in runtime/crates/paritasd/release-key.pub" >&2; exit 1; }

echo "== compressing the image"
xz -T0 -k -f "$img"

echo "== checksums"
(cd "$out" && sha256sum "paritas-$version.zip" "paritas-$version.img.xz" > SHA256SUMS)
minisign -S -l -s "$key" -m "$out/SHA256SUMS" -x "$out/SHA256SUMS.minisig" \
  -t "paritas $version release files" > /dev/null
cat "$out/SHA256SUMS"

echo "== publishing v$version"
args=(--repo ParitasStorage/ParitasOS --title "Paritas $version")
case $version in *-*) args+=(--prerelease) ;; esac
if [ -n "$notes" ]; then args+=(--notes-file "$notes"); else args+=(--generate-notes); fi
gh release create "v$version" "${args[@]}" \
  "$zip" "$img.xz" "$out/SHA256SUMS" "$out/SHA256SUMS.minisig"
echo "== done"
