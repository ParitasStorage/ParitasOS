#!/bin/bash
# Builds the optional packages (os/packages/*.conf) that the Packages page
# installs: run by os/build.sh inside the image's build, as
#
#   os/build-packages.sh ROOT OUT LIST SOURCES
#
# with ROOT the image's file system, complete but not yet packed. For each
# package, the Debian packages it needs that the image does not have are
# unpacked together into OUT/<name>.raw, a squashfs of files under /usr that
# systemd-sysext lays over the running system. What there is to install,
# with each file's SHA-256, goes in ROOT/usr/share/paritas/packages.json,
# which the release's signature covers as part of the image, and in
# OUT/packages.json, for the updater. LIST gets the Debian packages used,
# for DEPENDENCIES.md, and SOURCES the source packages they have parts of.
#
# A package Debian does not have (os/packages/tailscale.conf) names its .deb
# by `url`, fixed by its `version` and `sha256`; its license is beside it in
# <name>.copyright, and `advisories` says where its vulnerabilities are
# published. DEPENDENCIES.md lists those by the .conf.
set -euo pipefail
root=${1:?usage: $0 ROOT OUT LIST SOURCES}
out=${2:?usage: $0 ROOT OUT LIST SOURCES}
list=${3:?usage: $0 ROOT OUT LIST SOURCES}
sources=${4:?usage: $0 ROOT OUT LIST SOURCES}
here=$(cd "$(dirname "$0")" && pwd)
# mmdebstrap's settings for its apt: the image's packages and sources.
export APT_CONFIG=${MMDEBSTRAP_APT_CONFIG:?run by mmdebstrap (see os/build.sh)}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$out" "$root/usr/share/paritas"
: > "$list"
: > "$sources"

entries=
for conf in "$here"/packages/*.conf; do
  name=$(basename "$conf" .conf)
  [[ $name =~ ^[a-z0-9][a-z0-9-]*$ ]] || { echo "$conf: not a package name" >&2; exit 1; }
  # Settings only, one per line: key=words. No quotes or backslashes, as
  # they go into JSON as they are.
  title= category= summary= usage= homepage= page= debs= version= url= sha256= advisories=
  while IFS='=' read -r key value; do
    case $key in
      '' | '#'*) continue ;;
      title | category | summary | usage | homepage | page | debs | version | url | sha256 | advisories) printf -v "$key" %s "$value" ;;
      *) echo "$conf: $key is not a setting" >&2; exit 1 ;;
    esac
    case $value in *[\"\\]*) echo "$conf: $key has a quote or backslash" >&2; exit 1 ;; esac
  done < "$conf"
  [ -n "$title" ] && [ -n "$category" ] && [ -n "$summary" ] && [ -n "$debs" ] \
    || { echo "$conf: give title, category, summary and debs" >&2; exit 1; }

  dir=$work/$name
  mkdir -p "$dir/debs" "$dir/tree"
  need=()
  if [ -n "$url" ]; then
    [[ $sha256 =~ ^[0-9a-f]{64}$ ]] && [ -n "$version" ] && [ -f "$here/packages/$name.copyright" ] \
      || { echo "$conf: url needs version, sha256 and $name.copyright" >&2; exit 1; }
    deb=$dir/debs/$name.deb
    curl -fsSL --retry 3 --proto '=https' -o "$deb" "$url"
    echo "$sha256  $deb" | sha256sum -c --quiet - || { echo "$name: $url is not the file expected" >&2; exit 1; }
    [ "$(dpkg-deb -f "$deb" Version)" = "$version" ] || { echo "$name: $url is not version $version" >&2; exit 1; }
    # The image has what it depends on.
    for p in $(dpkg-deb -f "$deb" Depends | tr ',' '\n' | sed 's/[(|].*//'); do
      dpkg-query --admindir="$root/var/lib/dpkg" -W -f '${db:Status-Status}\n' "$p" 2> /dev/null | grep -qx installed \
        || { echo "$name needs $p, which the image does not have" >&2; exit 1; }
    done
    need=("$debs")
  else
    # What apt would install for it, on top of the image.
    # shellcheck disable=SC2086
    plan=$(apt-get -s --no-install-recommends install $debs)
    if grep -qE '^(Remv|Inst [^ ]+ \[)' <<< "$plan"; then
      echo "$name would change packages of the image:" >&2
      grep -E '^(Remv|Inst [^ ]+ \[)' <<< "$plan" >&2
      exit 1
    fi
    mapfile -t need < <(awk '/^Inst / { print $2 }' <<< "$plan")
    [ ${#need[@]} -gt 0 ] || { echo "$name: the image already has $debs" >&2; exit 1; }
    # As root, so that apt's sandbox user need not reach the folder.
    (cd "$dir/debs" && apt-get -o APT::Sandbox::User=root -q download "${need[@]}" > /dev/null)
    version=
  fi
  for deb in "$dir"/debs/*.deb; do
    dpkg-deb -x "$deb" "$dir/tree"
    [ -z "$url" ] || continue
    p=$(dpkg-deb -f "$deb" Package)
    v=$(dpkg-deb -f "$deb" Version)
    source=$(dpkg-deb -f "$deb" Source)
    sv=$(sed -n 's/.*(\(.*\)).*/\1/p' <<< "$source")
    source=${source%% *}
    printf '%s\t%s\t%s\t%s\n' "$p" "$v" "${source:-$p}" "${sv:-$v}" >> "$list"
    { dpkg-deb -f "$deb" Built-Using; dpkg-deb -f "$deb" Static-Built-Using; } >> "$sources"
    [ "$p" != "${debs%% *}" ] || version=$v
  done
  [ -n "$version" ] || { echo "$name: no version of ${debs%% *}" >&2; exit 1; }

  # Only /usr is laid over the system. Documentation is left out as in the
  # image, and so are units: a package's service is not run by itself.
  tree=$dir/tree
  find "$tree" -mindepth 1 -maxdepth 1 ! -name usr -exec rm -rf {} +
  rm -rf "$tree"/usr/share/{man,info,locale,lintian,bash-completion} "$tree/usr/lib/systemd"
  find "$tree/usr/share/doc" -type f ! -name copyright -delete 2> /dev/null || true
  if [ -n "$url" ]; then
    install -Dm 644 "$here/packages/$name.copyright" "$tree/usr/share/doc/$name/copyright"
  fi
  # Nothing of the image's may be covered.
  covered=$(cd "$tree" && find usr ! -type d | while read -r f; do
    if [ -e "$root/$f" ] || [ -L "$root/$f" ]; then echo "$f"; fi; done)
  [ -z "$covered" ] || { echo "$name covers files of the image: $covered" >&2; exit 1; }
  # Which systems it is for: the file must be the one the running image
  # lists, by its SHA-256, so systemd's own check is not needed.
  mkdir -p "$tree/usr/lib/extension-release.d"
  echo 'ID=_any' > "$tree/usr/lib/extension-release.d/extension-release.paritas-$name"
  find "$tree" -type d -empty -delete
  mksquashfs "$tree" "$out/$name.raw" -comp zstd -Xcompression-level 19 -noappend -quiet -all-root > /dev/null
  bytes=$(stat -c %s "$out/$name.raw")
  sha=$(sha256sum "$out/$name.raw" | cut -d' ' -f1)
  entries+="${entries:+,}
  {\"name\":\"$name\",\"title\":\"$title\",\"category\":\"$category\",\"summary\":\"$summary\",\"usage\":\"$usage\",\"homepage\":\"$homepage\",\"page\":\"$page\",\"version\":\"$version\",\"bytes\":$bytes,\"sha256\":\"$sha\"}"
  echo "$name $version: ${need[*]} ($((bytes / 1024)) KiB)"
done
printf '[%s\n]\n' "$entries" > "$out/packages.json"
cp "$out/packages.json" "$root/usr/share/paritas/packages.json"
