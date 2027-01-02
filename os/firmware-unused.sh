#!/bin/bash
# Prints the Wi-Fi firmware in an image's tree that nothing in it can load, as
# paths from the tree's root. os/build.sh leaves it out of the system image.
#
#   os/firmware-unused.sh ROOT
#
# Two kinds: of Intel's, which come in several versions for each adapter, those
# newer than the driver knows and those older than the best it can load; and of
# Qualcomm's and MediaTek's, those of chips that are part of a phone's or a
# router's processor and are on no card.
set -euo pipefail
root=${1:?usage: firmware-unused.sh ROOT}
firmware=usr/lib/firmware
cd "$root"

kernels=(usr/lib/modules/*)
[ ${#kernels[@]} = 1 ] || { echo "not one kernel in $root: ${kernels[*]}" >&2; exit 1; }
driver=$(find "${kernels[0]}" -name 'iwlwifi.ko*')
[ -n "$driver" ] || { echo "no iwlwifi driver in $root" >&2; exit 1; }

# The driver names the newest version it knows for each adapter. An adapter's
# later stepping (bz-b0 where it names bz-a0) has the version of its family.
{
  /sbin/modinfo -F firmware "$driver" | sed 's/^/knows /'
  find "$firmware" -maxdepth 1 -name 'iwlwifi-*.ucode*' -printf 'has %f\n'
} | awk -v dir="$firmware" '
  {
    name = $2
    sub(/\.ucode.*$/, "", name)
    version = name; sub(/^.*-/, "", version); version += 0
    sub(/-[0-9]+$/, "", name)
    family = name; sub(/^iwlwifi-/, "", family); sub(/-.*$/, "", family)
  }
  $1 == "knows" {
    if (version > exact[name]) exact[name] = version
    if (version > most[family]) most[family] = version
    next
  }
  { n++; file[n] = $2; of[n] = name; kin[n] = family; v[n] = version }
  END {
    for (i = 1; i <= n; i++) {
      limit[i] = (of[i] in exact) ? exact[of[i]] : most[kin[i]]
      if (v[i] <= limit[i] && v[i] > best[of[i]]) best[of[i]] = v[i]
    }
    # One that the driver does not name at all stays.
    for (i = 1; i <= n; i++)
      if (limit[i] && best[of[i]] && v[i] != best[of[i]]) print dir "/" file[i]
  }' | sort

for p in ath10k/{QCA4019,WCN3990} ath11k/{IPQ5018,IPQ6018,IPQ8074,WCN6750} \
  mediatek/{mt7988,mt7988_wo_*,mt81*,sof,sof-tplg} vpu_{d,p}.bin; do
  for found in "$firmware"/$p; do
    [ -e "$found" ] || [ -L "$found" ] || { echo "no firmware at /$found: update firmware-unused.sh" >&2; exit 1; }
    echo "$found"
  done
done
