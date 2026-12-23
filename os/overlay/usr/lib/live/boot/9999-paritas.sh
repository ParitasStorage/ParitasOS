#!/bin/sh
# Paritas: find the boot stick by its label, and nothing else.
#
# live-boot's own find_livefs mounts partition after partition looking for
# the live system, until it finds the stick. An array's data disks have
# filesystems too: mounting one, even read-only, replays its journal after
# an unclean stop (XFS and ext4 do), writing to the disk behind Paritas's
# back and leaving parity stale for those blocks. So this replaces it
# (live-boot sources its components in name order; this one comes last):
# only a FAT partition labelled PARITAS is mounted, found with blkid,
# which reads labels without mounting. With live-media= on the command
# line, only that device is tried. Called once a second until it answers
# or live-boot gives up; nothing else is ever scanned.
#
# Another drive may have Paritas on it as well (an older boot stick left
# plugged in). The boot menu says which one it came from, by its volume ID
# (paritas.stick=): the others are looked at only if that one has not come
# for 20 seconds.

find_livefs ()
{
	if [ -n "${LIVE_MEDIA}" ]
	then
		check_dev "null" "${LIVE_MEDIA}" "skip_uuid_check"
		return
	fi

	stick=
	for word in $(cat /proc/cmdline)
	do
		case "${word}" in
			paritas.stick=*) stick="${word#paritas.stick=}" ;;
		esac
	done
	PARITAS_LOOKS=$((${PARITAS_LOOKS:-0} + 1))

	for dev in $(blkid -c /dev/null -o device -t LABEL=PARITAS 2>/dev/null)
	do
		if [ -n "${stick}" ] && [ "${PARITAS_LOOKS}" -le 20 ]
		then
			[ "$(blkid -c /dev/null -o value -s UUID "${dev}" 2>/dev/null)" = "${stick}" ] || continue
		fi
		[ "$(blkid -c /dev/null -o value -s TYPE "${dev}" 2>/dev/null)" = "vfat" ] || continue
		if check_dev "null" "${dev}"
		then
			return 0
		fi
	done
	return 1
}
