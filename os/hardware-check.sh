#!/bin/bash
# Checks that an image's root file system supports the hardware listed in
# hardware.txt: each PCI or USB ID loads its driver through the kernel's
# module aliases (as udev does at boot), no driver is blacklisted, and the firmware
# the drivers ask for is there.
#
#   os/hardware-check.sh <root directory> [hardware.txt]
#
# Exits 1 listing what is missing. os/build.sh runs it on every image.
set -u
export PATH=$PATH:/usr/sbin:/sbin

root=${1:?usage: $0 <root directory> [hardware.txt]}
list=${2:-$(dirname "$0")/hardware.txt}
kver=$(ls "$root/usr/lib/modules" | head -n 1)
[ -n "$kver" ] || { echo "no kernel modules in $root" >&2; exit 1; }

failed=0
problem() { echo "  MISSING: $*"; failed=1; }

# Settings in the image that stop a module from loading.
blocked() {
  cat "$root"/etc/modprobe.d/*.conf "$root"/usr/lib/modprobe.d/*.conf 2> /dev/null \
    | grep -qE "^[[:space:]]*(blacklist[[:space:]]+$1|install[[:space:]]+$1[[:space:]]+/bin/(false|true))[[:space:]]*$"
}

# A module (or built-in driver) in the image, by name; "-" and "_" are the
# same in module names.
present() {
  modinfo -b "$root" -k "$kver" -F name "$1" > /dev/null 2>&1
}

# A firmware file, plain or compressed as the kernel can load it.
firmware_present() {
  local f
  for f in "$root/usr/lib/firmware/$1" "$root/usr/lib/firmware/$1.zst" "$root/usr/lib/firmware/$1.xz"; do
    [ -e "$f" ] && return 0
  done
  return 1
}

echo "kernel $kver"
while IFS= read -r line; do
  case $line in ''|'#'*) continue ;; esac
  name=${line#*|}; name=${name# }
  read -r id class drivers firmware <<< "${line%%|*}"
  class=${class^^}
  if [ "${id#usb:}" != "$id" ]; then
    # A USB device's interface (class, subclass, protocol), as udev
    # matches it: bcdDevice 1.00, interface 0.
    usb=${id#usb:}
    vendor=${usb%:*} device=${usb#*:}
    alias=$(printf 'usb:v%sp%sd0100dc00dsc00dp00ic%sisc%sip%sin00' \
      "${vendor^^}" "${device^^}" "${class:0:2}" "${class:2:2}" "${class:4:2}")
  else
    vendor=${id%:*} device=${id#*:}
    alias=$(printf 'pci:v0000%sd0000%ssv00000000sd00000000bc%ssc%si%s' \
      "${vendor^^}" "${device^^}" "${class:0:2}" "${class:2:2}" "${class:4:2}")
  fi
  echo "$id  $name"
  loads=$(modprobe -d "$root" -S "$kver" -R "$alias" 2> /dev/null | tr - _ | tr '\n' ' ')

  first=1
  IFS=, read -ra mods <<< "$drivers"
  for mod in "${mods[@]}"; do
    [ "$mod" = - ] && continue
    by_id=$first
    first=0
    if [ "${mod:0:1}" = "~" ]; then
      mod=${mod:1}
      by_id=0
    fi
    mod=${mod//-/_}
    if ! present "$mod"; then
      problem "driver $mod is not in the image"
    elif blocked "$mod"; then
      problem "driver $mod is blacklisted"
    elif [ $by_id = 1 ] && [[ " $loads " != *" $mod "* ]]; then
      problem "the device does not load $mod (it loads: ${loads:-nothing})"
    else
      echo "  driver $mod"
    fi
  done

  for spec in $firmware; do
    mod=${spec%%:*} pattern=${spec#*:}
    wanted=0 missing=0
    while IFS= read -r file; do
      # shellcheck disable=SC2053 # the pattern is a glob on purpose
      [[ $file == $pattern ]] || continue
      wanted=$((wanted + 1))
      firmware_present "$file" || { problem "firmware $file (for $mod)"; missing=$((missing + 1)); }
    done < <(modinfo -b "$root" -k "$kver" -F firmware "$mod" 2> /dev/null | sort -u)
    if [ $wanted = 0 ]; then
      problem "$mod asks for no firmware matching $pattern"
    elif [ $missing = 0 ]; then
      echo "  firmware $pattern: $wanted files"
    fi
  done
done < "$list"

if [ $failed = 0 ]; then
  echo "all listed hardware is supported"
else
  echo "some listed hardware is not supported" >&2
fi
exit $failed
