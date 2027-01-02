#!/bin/bash
# Boots a built Paritas image in QEMU (UEFI; software emulation if there is
# no KVM, so it is slow), with the stick and three 1 GiB data disks all on
# USB, as on a small board with USB drives, a fourth to add later and a
# fifth for the cache. First boot: checks the system came up, sets the web
# password and creates the array from the web page, formats a disk, makes a
# share and a user, adds the fourth disk to the array from the web page,
# makes the cache on the fifth, and powers off. Second boot: checks that
# everything was kept: the array and the cache start by themselves (the
# mover then moves the cache's file to the array), files,
# settings, user, password and SSH host key are still there; then it
# crashes (no sync), and the third boot checks the array recovers and the
# stick's settings are backed up to the data disks. Later boots: without a
# disk (the start is held), then as a new stick without settings, which
# restores them from the array's backups; then updates: a changed release
# refused, one uploaded on the web page installed and started, a rollback,
# and a new system that does not start, so the previous one is started
# instead by itself. The image must be signed, with its zip beside it: by
# a test key that the runtime was built to trust (docs/os.md, "Test
# builds"), or by the release key. The
# stick is attached after the data disks, so it is not the first disk
# found: early boot must still never mount an array disk's partition
# directly (that replays a journal behind parity's back).
#
#   os/test/boot-test.sh out/paritas-<version>.img   (and out/paritas-<version>.zip)
#
# Needs: qemu-system-x86 ovmf mtools openssh-client curl smbclient.
# Works on copies in a temporary folder; the image is not changed.
#
# With BOOT_TEST_FROM="a.img.xz b.img.xz", the images of earlier releases, a
# server set up with each is updated to this one, and back.
#
# With HEADSCALE=/path/to/headscale (github.com/juanfont/headscale, a
# coordination server for Tailscale), the server also joins a Tailscale
# network of the test's own, whose other device reaches it.
#
# With HOSTAPD=/path/to/hostapd (the program in Debian's package `hostapd`), Wi-Fi
# is tried with an access point, on radios that the kernel makes up.
# With PEBBLE=/path/to/pebble (Debian's package `pebble`, a certificate
# authority for tests), the web page's certificate is gotten from it.
#
# Every included stack (Docker > Templates), run for real, before a release:
#
#   node os/test/stacks.mjs > /tmp/stacks.json
#   STACKS=/tmp/stacks.json BOOT_TEST_PARTS=stacks BOOT_TEST_MEMORY=8192 os/test/boot-test.sh IMAGE
set -euo pipefail
img=$(realpath "$1")
zip=${img%.img}.zip
[ -f "$zip" ] || { echo "no $zip beside the image" >&2; exit 1; }
# A few GB: on a memory disk ($TMPDIR), the test is much quicker.
work=$(mktemp -d "${TMPDIR:-/var/tmp}/paritas-boot-test.XXXXXX")
qemu=
others=()
decoy=
# Disks plugged in later on, for the starts after.
more=()
trap '[ -n "$qemu" ] && kill $qemu 2> /dev/null; [ ${#others[@]} -eq 0 ] || kill "${others[@]}" 2> /dev/null; sleep 1; rm -rf "$work"' EXIT
# A part (see the end) has ports of its own.
n=${BOOT_TEST_PORTS:-0}
ssh_port=$((18022 + n)) https_port=$((18443 + n)) smb_port=$((18445 + n)) http_port=$((18080 + n)) hs_port=$((18090 + n)) socks_port=$((18091 + n))
part=${BOOT_TEST_PART:-}
boot_timeout=${BOOT_TIMEOUT:-1200}

last=0
pass() {
  echo "PASS: $1"
  # What takes the time, if asked: each check's seconds, in the file named.
  [ -z "${TIMES:-}" ] || echo "$((SECONDS - last)) $1" >> "$TIMES"
  last=$SECONDS
}
fail() {
  # The emulated computer stops where it is when it cannot write its disks.
  local room=$(df -m --output=avail "$work" | tail -1)
  [ "$room" -gt 1500 ] || echo "--- only $room MiB are free for the test's disks: it needs about 10 GiB a part"
  echo "FAIL: $1"
  if on true 2> /dev/null; then
    echo "--- failed units, and the Paritas logs"
    on 'systemctl --no-pager --failed; journalctl -b --no-pager -u paritas-flash -u paritas -u paritas-web | tail -60'
    echo "--- network"
    on 'ip -o address; ls -l /etc/systemd/network /boot/config/network; networkctl --no-pager list; journalctl -b --no-pager -u systemd-networkd | tail -20'
    echo "--- Tailscale"
    on '! command -v tailscale > /dev/null || { systemctl --no-pager status paritas-tailscale | head -12; tailscale status; ls -l /var/lib/tailscale /boot/config/paritas/tailscale*; journalctl -b --no-pager -u paritas-tailscale | grep -v "magicsock\|netcheck" | tail -60 | cut -c1-220; }'
  else
    echo "--- serial console (last 40 lines)"
    tail -40 "$work/serial.log"
  fi
  exit 1
}

export MTOOLS_SKIP_CHECK=1
if [ "$part" = older ]; then
  # An earlier release, and new disks.
  xz -dc "$BOOT_TEST_OLD" > $work/old.img
  base=$work/old.img
else
  base=$img
fi
if [ -n "$part" ] && [ "$part" != older ]; then
  # The disks as the first part left them.
  cp --sparse=always --reflink=auto "$BOOT_TEST_BASE"/{stick.img,disk[1-6].img,vars.fd,key,key.pub} $work/
else
cp "$base" $work/stick.img
truncate -s +2G $work/stick.img   # a real stick is larger than the image: it grows to fill it
for d in 1 2 3 4; do truncate -s 1G $work/disk$d.img; done
truncate -s 2G $work/disk5.img   # the cache needs over 1 GiB
truncate -s 1G $work/disk6.img   # on USB Attached SCSI (uas), never used
ssh-keygen -q -t ed25519 -N '' -f $work/key
mmd -i $work/stick.img@@1M ::/config/ssh 2> /dev/null || true
mcopy -o -i $work/stick.img@@1M $work/key.pub ::/config/ssh/authorized_keys
cp /usr/share/OVMF/OVMF_VARS_4M.fd $work/vars.fd
fi
volume_id=$(minfo -i $work/stick.img@@1M | awk '/serial number/ {print $NF}')

# boot [DISK…]: boots with every disk but those named (1 to 5; the stick
# is on port 5, disk 5 on port 6). Disk 6, on port 7, is an external disk
# on USB Attached SCSI (the uas driver; the others use usb-storage). Each device
# keeps its USB port, as on real hardware: the firmware's boot entry for
# the stick names its port.
boot() {
  : > $work/serial.log
  local kvm=() disks=()
  [ -w /dev/kvm ] && kvm=(-enable-kvm -cpu host)
  for d in 1 2 3 4 5; do
    case " $* " in *" $d "*) continue ;; esac
    disks+=(-drive if=none,id=d$d,format=raw,file=$work/disk$d.img
      -device usb-storage,id=usb$d,bus=xhci.0,port=$((d < 5 ? d : d + 1)),drive=d$d,serial=DISK$d)
  done
  disks+=(-drive if=none,id=d6,format=raw,file=$work/disk6.img
    -device usb-uas,id=uas6,bus=xhci.0,port=7
    -device scsi-hd,bus=uas6.0,scsi-id=0,lun=0,drive=d6,serial=DISK6)
  # With an IOMMU, as most servers have, and a USB controller alone in its
  # group, to be given to a virtual machine; out of the way, as the network
  # interfaces are named by their place.
  qemu-system-x86_64 "${kvm[@]}" -machine q35,kernel-irqchip=split -m ${BOOT_TEST_MEMORY:-3072} -smp 4 \
    -device intel-iommu,intremap=on \
    -device pcie-root-port,id=spare,chassis=9,slot=9,addr=0x10 -device qemu-xhci,id=spareusb,bus=spare \
    -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
    -drive if=pflash,format=raw,file=$work/vars.fd \
    -device qemu-xhci,id=xhci,p2=8,p3=8 \
    "${disks[@]}" \
    -drive if=none,id=stick,format=raw,file=$work/stick.img \
    -device usb-storage,bus=xhci.0,port=5,drive=stick,serial=PARITASSTICK,removable=on \
    -netdev user,id=net,hostfwd=tcp:127.0.0.1:$ssh_port-:22,hostfwd=tcp:127.0.0.1:$https_port-:443,hostfwd=tcp:127.0.0.1:$smb_port-:445,hostfwd=tcp:127.0.0.1:$http_port-:80 \
    -device e1000,netdev=net,mac=52:54:00:12:34:01 \
    -netdev socket,id=lone,mcast=230.0.0.1:$((20000 + RANDOM % 10000)) \
    -device e1000,netdev=lone,mac=52:54:00:12:34:02 \
    -chardev null,id=adapter -device usb-serial,id=adapter,bus=xhci.0,port=8,chardev=adapter,serial=ZIG1,always-plugged=on \
    -device i6300esb -action watchdog=reset \
    "${more[@]}" \
    ${decoy:+-drive if=none,id=decoy,format=raw,file=$decoy -device ide-hd,drive=decoy,bus=ide.0,serial=DECOY} \
    -monitor unix:$work/monitor,server,nowait \
    -display none -serial file:$work/serial.log \
    -daemonize -pidfile $work/qemu.pid
  qemu=$(cat $work/qemu.pid)
  local started=$SECONDS
  until on true 2> /dev/null; do
    [ $((SECONDS - started)) -lt $boot_timeout ] || { stuck; fail "no SSH after ${boot_timeout}s"; }
    sleep 5
  done
  echo "booted in $((SECONDS - started))s"
}
# Tells the machine's monitor something: a device plugged in or pulled out.
monitor() {
  python3 - $work/monitor "$1" <<'END' > /dev/null
import socket, sys, time
m = socket.socket(socket.AF_UNIX)
m.connect(sys.argv[1])
time.sleep(0.5)
m.sendall(sys.argv[2].encode() + b"\n")
time.sleep(1)
END
}
# Pulls one of the disks 1 to 4 out of its USB port, and plugs it in again.
pull() { monitor "device_del usb$1"; }
plug() {
  # The machine forgot its file with it.
  monitor "drive_add 0 if=none,id=d$1,format=raw,file=$work/disk$1.img"
  monitor "device_add usb-storage,id=usb$1,bus=xhci.0,port=$1,drive=d$1,serial=DISK$1"
}
# What the machine's processors and timers are doing, when it does not start:
# its kernel was seen to freeze before init, for no reason found yet.
stuck() {
  echo "--- the machine"
  python3 - $work/monitor <<'END' | tr -d '\r' | grep -E "^==|^\*? *CPU|RIP|HLT|LVT|timer|IRR|ISR|hpet|irq" | cut -c1-160 | head -120 || true
import socket, sys, time
m = socket.socket(socket.AF_UNIX)
m.connect(sys.argv[1])
m.settimeout(2)
for round in range(2):
    for c in ["info status", "info cpus", "info registers -a"] + [f"info lapic {n}" for n in range(4)]:
        m.sendall(c.encode() + b"\n")
        time.sleep(1)
        print("==", c)
        print(m.recv(1 << 20).decode(errors="replace"))
    time.sleep(5)
END
  echo "--- how it began"
  tr -d '\033' < $work/serial.log | cut -c1-160 | head -60
}
# Runs a command on the system, in bash whatever root's shell is.
on() {
  sshed "exec bash -c $(printf %q "$*")"
}
sshed() {
  ssh -o LogLevel=ERROR -i $work/key -p $ssh_port -o UserKnownHostsFile=$work/known_hosts \
    -o StrictHostKeyChecking=${STRICT:-accept-new} -o ConnectTimeout=${CONNECT:-30} -o BatchMode=yes \
    root@127.0.0.1 "$@"
}
shutdown() {
  # Should it take long, the serial console says what for.
  on 'systemd-run -q --expand-environment=no --unit=slow-stop --property=DefaultDependencies=no --property=IgnoreOnIsolate=yes sh -c "sleep 60; while :; do { echo; echo \"== still stopping\"; systemctl list-jobs --no-pager | grep -v waiting; journalctl -b -u paritas -n 25 --no-pager -o short-precise; ps -eo pid,stat,wchan:24,etimes,args | grep -v \"\\[\" | tail -40; for p in \$(pidof paritas); do for t in /proc/\$p/task/*; do echo \"\$p \$(cat \$t/comm) \$(cat \$t/wchan)\"; done; done | sort | uniq -c; } > /dev/ttyS0 2>&1; sleep 45; done"; systemctl poweroff' || true
  for i in $(seq 1 120); do
    kill -0 $qemu 2> /dev/null || { qemu=; return 0; }
    sleep 2
  done
  tail -150 "$work/serial.log" | grep -A140 -m1 "still stopping" || true
  fail "did not power off"
}
# The server is killed, and the machine turned off before a next one comes: how long that takes.
killed_off() { # SECONDS AT MOST
  local a=$SECONDS
  on 'sync; kill -9 $(systemctl show -P MainPID paritas); systemctl poweroff' || true
  while kill -0 $qemu 2> /dev/null && [ $((SECONDS - a)) -lt 180 ]; do sleep 1; done
  echo "off after $((SECONDS - a)) s"
  if kill -0 $qemu 2> /dev/null; then echo "it is still on"; tail -30 $work/serial.log; kill $qemu; wait $qemu 2> /dev/null; qemu=; return 1; fi
  qemu=
  [ $((SECONDS - a)) -le $1 ]
}
# Turns the machine off, and takes the power from it if that lasts too long.
goes_off() { # SECONDS AT MOST, WHAT TO DO JUST BEFORE
  local a=$SECONDS
  on "${2:-sync}; systemctl poweroff" || true
  while kill -0 $qemu 2> /dev/null && [ $((SECONDS - a)) -lt 200 ]; do sleep 1; done
  echo "off after $((SECONDS - a)) s"
  if kill -0 $qemu 2> /dev/null; then echo "it is still on"; tail -25 $work/serial.log | cut -c1-300; kill $qemu; wait $qemu 2> /dev/null; qemu=; return 1; fi
  qemu=
  [ $((SECONDS - a)) -le $1 ]
}
# The power is cut SECONDS after COMMAND began, and the machine starts by itself.
power_cut() { on "sync; ($2) > /dev/null 2>&1 < /dev/null & (sleep $1; echo b > /proc/sysrq-trigger) > /dev/null 2>&1 < /dev/null &" || true; sleep $((${1%.*} + 10)); served; }
unclean() { on 'paritas notify list | grep -c "not stopped cleanly" || true'; }
# What the server said before this start, from the log on the stick.
said_before() { on "cd /boot/config/logs && zcat \$(ls *.log.gz | tail -1) | grep -m1 '$1' | cut -c1-250"; }
web() { curl -sk -H 'Host: localhost' "https://127.0.0.1:$https_port$1" "${@:2}"; }
# With BOOT_TEST_GO_ON=1, one that fails does not end the test at once.
failed=0
check() {
  local what=$1; shift
  if "$@"; then pass "$what"; elif [ -n "${BOOT_TEST_GO_ON:-}" ]; then echo "FAIL: $what"; failed=$((failed + 1)); else fail "$what"; fi
}
disk() { echo /dev/disk/by-id/usb-QEMU_QEMU_HARDDISK_$1-0:0; }

# Posts to the web page, logged in.
webpost() { web "$1" -b $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/json' -H "X-Paritas-CSRF: $csrf" -d "$2"; }
# Logs in to the web page: a login does not last over a restart.
weblogin() { web /api/login -c $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d '{"password":"web test pass"}' > $work/login.json && grep -q csrf $work/login.json; }
# The same, where the cookies change; and an app's code for a second step.
post2() { web "$1" -b $work/cookies -c $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/json' -H "X-Paritas-CSRF: $csrf" -d "$2"; }
code() { python3 - "$1" "${2:-0}" <<'END'
import base64, hashlib, hmac, struct, sys, time
t = struct.pack(">Q", int(time.time()) // 30 + int(sys.argv[2]))
h = hmac.new(base64.b32decode(sys.argv[1]), t, hashlib.sha1).digest()
print("%06d" % ((struct.unpack(">I", h[h[19] & 15:][:4])[0] & 0x7FFFFFFF) % 1000000))
END
}
# Waits until the array is served.
served() { for i in $(seq 1 40); do on 'paritas status 2> /dev/null | grep -q "served by process"' && return 0; sleep 3; done; return 1; }
# The same, with its shares there too.
mounted() { served && for i in $(seq 1 30); do on 'mountpoint -q /mnt/disk1 && mountpoint -q /mnt/disk2 && mountpoint -q /mnt/user/media' && return 0; sleep 2; done; return 1; }

# The test has a first part, which sets the server up, and five more that go on
# from there, each with a copy of its disks: side by side, as most of the time
# is spent waiting, or one after another where there is little memory.
# A disk missing at boot, a new stick, and a recovery drive.
part_missing() {
echo "== fourth boot, without disk 2"
boot 3
for i in $(seq 1 60); do on 'paritas status 2> /dev/null | grep -q "^held"' && break; sleep 5; done
check "a disk missing at boot holds the array stopped" on 'paritas status | grep -q "^held .*Disk 2 was not found at boot"'
check "and says so" on 'paritas notify list | grep -q "The array was not started"'
check "started when asked, without it" on 'paritas start --force > /dev/null && paritas status | grep -q "disk 2 .*missing"'
shutdown

echo "== fifth boot, disk 2 still out"
boot 3
check "a disk already missing is neither waited nor held for" on 'for i in $(seq 1 20); do paritas status 2> /dev/null | grep -q "served by process" && exit 0; sleep 3; done; exit 1'
check "and the files are there" on 'sleep 3; test "$(cat /mnt/user/media/file.txt)" = kept'
shutdown

echo "== sixth boot: a new stick, its settings restored from the array"
# As a stick written without settings: everything set is gone (SSH's
# files stay, so the test can log in; the backup has them too).
for f in paritas samba users network; do mdeltree -i $work/stick.img@@1M ::/config/$f 2> /dev/null || true; done
mdel -i $work/stick.img@@1M ::/config/hostname ::/config/timezone 2> /dev/null || true
boot 3
check "the new stick has none of the settings" on '! id tuser 2> /dev/null && test "$(hostname)" = paritas'
check "the array is found and started all the same" on 'for i in $(seq 1 40); do paritas status 2> /dev/null | grep -q "served by process" && exit 0; sleep 3; done; exit 1'
check "the backups are found on the array's disks, and a restore offered" on 'sleep 3; paritas system stick | grep -q "no settings of its own yet" || { paritas system stick; find /boot/config -type f; false; }'
check "the newest is restored" on 'paritas system restore --yes | grep -q "restored from /mnt/disk1/.paritas/stick-backups/stick-"'
check "the settings are back on the stick" on 'test -s /boot/config/paritas/shares.json && grep -q tower /boot/config/hostname && grep -q ^tuser: /boot/config/users/passwd'
check "and it is no longer offered" on '! paritas system stick | grep -q "no settings of its own"'
shutdown
boot 3
for i in $(seq 1 40); do on 'paritas status 2> /dev/null | grep -q "served by process"' && break; sleep 3; done
check "after a restart, the host name is back" on 'test "$(hostname)" = tower'
check "the user is back" on 'id tuser > /dev/null'
check "the share and its file" on 'sleep 3; test "$(cat /mnt/user/media/file.txt)" = kept'
check "the web password" eval "web /api/login -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d '{\"password\":\"web test pass\"}' | grep -q csrf"
check "root's password" on 'paritas system show | grep -q "password set"'
shutdown

echo "== a recovery drive"
# As Paritas Installer writes one: no settings, and a file asking for
# them. It restores the newest backup and restarts, with nobody there.
as_recovery_drive() {
  for f in paritas samba users network; do mdeltree -i $work/stick.img@@1M ::/config/$f 2> /dev/null || true; done
  mdel -i $work/stick.img@@1M ::/config/hostname ::/config/timezone 2> /dev/null || true
  : > $work/recover
  mcopy -i $work/stick.img@@1M $work/recover ::/config/recover
}
restored() {
  for i in $(seq 1 100); do
    on 'grep -q tower /etc/hostname && test ! -e /boot/config/recover' 2> /dev/null && break
    sleep 5
  done
  on 'test "$(hostname)" = tower && id tuser > /dev/null'
}
as_recovery_drive
boot 3
check "it restores the settings from the array and restarts by itself" restored
check "once" on 'sleep 30; test "$(cut -d. -f1 /proc/uptime)" -gt 30 && test -s /boot/config/paritas/shares.json'
shutdown
# The server may have lost a disk with its stick: the array is then held
# back for someone to start it, but the settings come back all the same.
as_recovery_drive
boot 1 3
check "with an array disk missing too, the settings are restored" restored
check "and the array waits for someone to start it" on 'for i in $(seq 1 60); do paritas status 2> /dev/null | grep -q "^held" && exit 0; sleep 4; done; paritas status; exit 1'
check "nothing of the search is left mounted" on '! mount | grep -q /run/paritas/recover'
shutdown

echo "== a replaced disk turns up again"
boot 3
served || fail "the array is not served"
check "the missing disk is replaced" on 'paritas replace disk2 /dev/disk/by-id/usb-QEMU_QEMU_HARDDISK_*-7-0:0 --force > /dev/null || { ls /dev/disk/by-id; exit 1; }; for i in $(seq 1 60); do paritas status | grep -qE "^ *disk 2 .* active" && exit 0; sleep 2; done; paritas status; exit 1'
shutdown
boot
served || fail "the array is not served with the old disk there again"
weblogin || fail "log in to the web page"
check "its old disk, back again, is not taken for it" on 'paritas status | grep -E "^ *disk 2 .* active" && paritas status | grep -q "^health *Protected" && for i in $(seq 1 20); do test "$(cat /mnt/user/media/file.txt 2> /dev/null)" = kept && exit 0; sleep 1; done; paritas status; exit 1'
check "and says that it was replaced" on 'paritas scan > /tmp/scan; test $(grep -c "disk 2 .*replaced since" /tmp/scan) = 1 && test $(grep -c "replaced since" /tmp/scan) = 1 || { cat /tmp/scan; false; }'
check "on the web page too" eval "web /api/disks -b $work/cookies > $work/disks.json; grep -q '\"kind\":\"replaced\"' $work/disks.json || { cat $work/disks.json; false; }"
shutdown
}

# Updates, a rollback, and systems that do not start.
part_updates() {
echo "== seventh boot: updates"
boot
check "the array is served" served
check "the version running is shown" on 'paritas system update | grep -q "^running "'
check "scheduled parity checks keep to hours" on 'paritas check --every 45 --hours 1:00-6:00 | grep -q "every 45 days, from 01:00 to 06:00 only" && ! paritas check --hours 6-7 2> /dev/null && paritas check --every 30 > /dev/null && paritas status | grep "^check" | grep -q "from 01:00 to 06:00 only" && grep -q "06:00" /var/lib/paritas/parity-checks.json && paritas check --hours any | grep -q "at any time"'
check "the disks' self-tests are scheduled" on 'paritas smart schedule --every 60 | grep -q "every 60 days" && ! paritas smart schedule --every 3 2> /dev/null && grep -q 60 /var/lib/paritas/self-tests.json'
# A release list served here, as GitHub would serve it: a newer version,
# and a test release newer still.
cat > $work/list.sh << 'LIST'
mkdir -p /tmp/rel /run/systemd/system/paritas.service.d
entry() {
  printf '{"tag_name":"v%s","prerelease":%s,"assets":[{"name":"paritas-%s.zip","browser_download_url":"https://example.com/z","size":1}]}' $1 $2 $1
}
echo "[$(entry 10.0.0-rc.1 true),$(entry 9.9.9 false)]" > /tmp/rel/list.json
systemd-run -q --unit=releases python3 -m http.server -b 127.0.0.1 -d /tmp/rel 8099
# Paritas looks 5 seconds after its start, so the list has to be there by then; and only if it has not
# read one today, as `paritas system update` did above, from GitHub.
for i in $(seq 1 60); do (exec 3<> /dev/tcp/127.0.0.1/8099) 2> /dev/null && break; sleep 1; done
printf '[Service]\nEnvironment=PARITAS_RELEASES_URL=http://127.0.0.1:8099/list.json\n' \
  > /run/systemd/system/paritas.service.d/test.conf
systemctl daemon-reload
systemctl stop paritas
rm -f /var/lib/paritas/releases.json /boot/config/state/releases.json
systemctl start paritas
LIST
# Asked to stop while it is starting Docker, the server does not hold the
# stop up (systemd starts nothing ordered after it meanwhile).
check "stopping right after a start is quick" on 't=$(date +%s); systemctl restart paritas; sleep 3; systemctl restart paritas; sleep 1; systemctl restart paritas; t=$(($(date +%s) - t)); echo "$t s"; test $t -lt 100'
# In the middle of its shares: systemd must not have one wait for the other.
check "also while it starts its shares" on 'for i in $(seq 1 60); do mountpoint -q /mnt/user/media && break; sleep 1; done; for i in 1 2 3 4 5 6 7 8; do paritas share create race$i > /dev/null; done; most=0; for w in 0.8 0.9 1 1.1 1.2 1.3 0.95 1.05; do systemctl reset-failed paritas; systemctl restart paritas; sleep $w; t=$(date +%s); timeout 60 systemctl stop paritas || { pgrep -ax systemd-run; pkill -x systemd-run; exit 1; }; t=$(($(date +%s) - t)); [ $t -le $most ] || most=$t; done; echo "$most s at most"; systemctl start paritas; for i in $(seq 1 60); do mountpoint -q /mnt/user/race8 && break; sleep 1; done; for i in 1 2 3 4 5 6 7 8; do paritas share remove race$i > /dev/null || exit 1; done; test $most -le 30'
on 'cat > /tmp/list.sh && bash /tmp/list.sh' < $work/list.sh
told='paritas notify list | grep -c "Paritas 9.9.9 is available"'
check "a new release is told of, a test release not" on "for i in \$(seq 1 30); do test \$($told) = 1 && break; sleep 2; done; test \$($told) = 1 && ! paritas notify list | grep -q '10.0.0-rc.1'"
# (More starts than systemd allows a service that keeps failing.)
on 'systemctl reset-failed paritas; systemctl restart paritas'
check "once" on "sleep 20; test \$($told) = 1"
# Where a test release runs, the next one is told of too, if nothing finished is newer.
on 'cd /tmp/rel && sed -i "s/,{\"tag_name\":\"v9.9.9\".*/]/" list.json && cat list.json; systemctl reset-failed paritas; systemctl stop paritas; rm -f /var/lib/paritas/releases.json /boot/config/state/releases.json; systemctl start paritas'
check "a newer test release alone is told of, where one runs" on 'for i in $(seq 1 30); do paritas notify list | grep -q "Paritas 10.0.0-rc.1 is available" && break; sleep 2; done; test $(paritas notify list | grep -c "Paritas 10.0.0-rc.1 is available") = 1 || { paritas notify list | head; paritas system update | tail; false; }'
on 'rm /run/systemd/system/paritas.service.d/test.conf; systemctl daemon-reload; systemctl stop releases; systemctl reset-failed paritas; systemctl restart paritas'
check "the array is served again" served
on 'cat > /root/release.zip' < "$zip"
# A release with a file changed is refused, before the stick changes. It
# is made here: the image has no Python.
python3 - "$zip" "$work/bad.zip" << 'PYTHON'
import sys, zipfile
src = zipfile.ZipFile(sys.argv[1])
with zipfile.ZipFile(sys.argv[2], "w", zipfile.ZIP_DEFLATED) as dst:
    for info in src.infolist():
        data = src.read(info.filename)
        if info.filename.endswith("/paritas/version"):
            data = b"6.6.6\n"
        dst.writestr(info, data)
PYTHON
on 'cat > /root/bad.zip' < "$work/bad.zip"
check "a changed release is refused" on 'paritas system update install --file /root/bad.zip 2>&1 | grep -q "does not match its checksum"'
check "and nothing on the stick changed" on 'rm /root/bad.zip; test ! -e /boot/paritas.new && test ! -e /boot/paritas.previous'
check "log in to the web page" eval "web /api/login -c $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d '{\"password\":\"web test pass\"}' > $work/login.json && grep -q csrf $work/login.json"
csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
web /api/login -c $work/other -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d '{"password":"web test pass"}' > /dev/null
webpost /api/password '{"current":"web test pass","new":"another test pass"}' > $work/changed.json
check "changing the web password on the page ends other logins, not this one" eval "grep -q 'every other login ended' $work/changed.json && web /api/status -b $work/other | grep -q 'log in first' && web /api/status -b $work/cookies | grep -q running"
webpost /api/password '{"current":"another test pass","new":"web test pass"}' > /dev/null
# A certificate of the administrator's own, signed by an authority made here.
( cd $work && for n in ca nas; do openssl ecparam -name prime256v1 -genkey -noout -out $n.key; done
  openssl req -x509 -new -key ca.key -subj "/CN=Test CA" -days 30 -out ca.pem
  openssl req -new -key nas.key -subj "/CN=nas.test" -out nas.csr
  echo "subjectAltName=DNS:nas.test" > nas.ext
  openssl x509 -req -in nas.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 10 -extfile nas.ext -out nas.pem ) > /dev/null 2>&1
trusted() { curl -s --cacert $work/ca.pem --resolve nas.test:$https_port:127.0.0.1 https://nas.test:$https_port/ > $work/trusted.html && grep -q '<title>' $work/trusted.html; }
page() { web / > $work/page.html && grep -q '<title>' $work/page.html; }
pem() { python3 -c 'import json, sys; print(json.dumps({"pem": "".join(open(f).read() for f in sys.argv[1:])}))' "$@"; }
own_cert() { webpost /api/certificate "$(pem "$@")"; }
refused() { own_cert $work/nas.pem | grep -q 'no key in it' && own_cert $work/nas.pem $work/ca.key | grep -q 'does not belong' && ! trusted; }
check "a certificate without its key, or with another's, is refused" refused
taken() { own_cert $work/nas.pem $work/nas.key | grep -q 'your certificate now, for nas.test, signed by Test CA' && trusted && web /api/certificate -b $work/cookies | grep -q '"own":true'; }
check "one's own is used at once, and browsers trust it" taken
# The page itself stands in for a push service at home: it refuses what is sent, but over TLS.
own_authority() {
  on 'cat > /tmp/ca.pem' < $work/ca.pem
  on 'cp /etc/hosts /tmp/hosts; echo "127.0.0.1 nas.test" >> /etc/hosts; paritas notify push add webhook --url https://nas.test/ > /dev/null
    paritas notify test > /tmp/before 2>&1; paritas notify trust /tmp/ca.pem > /dev/null && paritas notify test > /tmp/after 2>&1; paritas notify show > /tmp/shown
    paritas notify push remove 1 > /dev/null; paritas notify trust --off > /dev/null; cat /tmp/hosts > /etc/hosts
    grep -q "not trusted" /tmp/before && ! grep -q "not trusted" /tmp/after && grep -qE "answered 4|refused|not found" /tmp/after || { cat /tmp/before /tmp/after; exit 1; }'
}
check "a push service whose certificate is of one's own authority" own_authority
# A mail server at home, here: it speaks TLS on one port, and STARTTLS on another.
( cd $work && openssl ecparam -name prime256v1 -genkey -noout -out mail.key
  openssl req -new -key mail.key -subj "/CN=mail.test" -out mail.csr
  openssl x509 -req -in mail.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 10 -extfile <(echo "subjectAltName=DNS:mail.test") -out mail.pem ) > /dev/null 2>&1
python3 "$(dirname "$0")/mail.py" $work/mail.pem $work/mail.key $work/mail.txt > $work/mail.ports &
others+=($!)
for i in $(seq 1 50); do [ -s $work/mail.ports ] && break; sleep 0.1; done
mailed() { # SECURITY PORT
  rm -f $work/mail.txt
  on 'cp /etc/hosts /tmp/hosts; echo "10.0.2.2 mail.test" >> /etc/hosts; paritas notify email --server mail.test --port '$2' --security '$1' --from nas@example.com --to me@example.com > /dev/null
    paritas notify test > /tmp/before 2>&1; paritas notify trust /tmp/ca.pem > /dev/null && paritas notify test > /tmp/after 2>&1
    paritas notify email --off > /dev/null; paritas notify trust --off > /dev/null; cat /tmp/hosts > /etc/hosts
    grep -q "not trusted" /tmp/before && ! grep -q "not trusted" /tmp/after || { cat /tmp/before /tmp/after; exit 1; }' &&
    test "$(grep -c "^Subject: .*Test notification" $work/mail.txt)" = 1 || { cat $work/mail.txt; false; }
}
check "a mail server's too" mailed tls $(cut -d' ' -f1 $work/mail.ports)
check "also one that begins without TLS" mailed starttls $(cut -d' ' -f2 $work/mail.ports)
secret() { on 'test $(stat -c %a /boot/config/state/web-own.pem) = 600' && ! web /api/certificate -b $work/cookies | grep -q PRIVATE; }
check "it is on the stick, for root only, and the page never gives its key" secret
again() { on 'systemctl restart paritas-web'; for i in $(seq 1 20); do trusted && return 0; sleep 1; done; return 1; }
check "it is used after a restart too" again
broken() { on 'cp /boot/config/state/web-own.pem /tmp/own.pem; echo broken > /var/lib/paritas/web-own.pem'; sleep 4; page && ! trusted; }
check "one broken on the stick does not keep the page away" broken
put_back() { on 'paritas certificate set /tmp/own.pem | grep -q nas.test && paritas certificate show | grep -q "signed by *Test CA"' && sleep 4 && trusted; }
check "the command line puts it back, without a restart" put_back
gone() { on 'paritas certificate remove > /dev/null && ! test -e /boot/config/state/web-own.pem' && sleep 4 && ! trusted && page; }
check "and removes it" gone
weblogin || fail "log in to the web page again"
csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
web /api/update/upload -b $work/cookies -H 'Origin: https://localhost' -H "X-Paritas-CSRF: $csrf" -H 'Content-Type: application/zip' --data-binary @$zip > $work/upload.json || true
check "a release uploaded on the web page is taken" eval "grep -q installing $work/upload.json || { cat $work/upload.json; false; }"
check "and installed" on 'for i in $(seq 1 150); do paritas system update | grep -q "^last .* done" && exit 0; sleep 2; done; paritas system update; exit 1'
check "the version running is kept, the new one marked for a try" on 'test -f /boot/paritas.previous/version && test -f /boot/paritas/SHA256SUMS.minisig && grep -q "^paritas_trial=1" /boot/EFI/paritas/grubenv'
check "the upload is gone from memory" on 'test ! -e /var/cache/paritas-web/upload.zip'
check "the boot menu is the release's" on 'cmp /boot/EFI/debian/grub.cfg /boot/paritas/EFI/debian/grub.cfg'
shutdown
boot
check "the installed package is there after the update" on 'iperf3 --version | grep -q "^iperf 3" && paritas package list | grep "^iperf3 " | grep -qv "not "'
check "the new system started, and kept its place" on 'grep -q "live-media-path=/paritas " /proc/cmdline && ! grep -q "^paritas_trial" /boot/EFI/paritas/grubenv'
check "the watchdog was armed for its try, and stopped once it was up" on 'for i in $(seq 1 20); do journalctl -b -u paritas-trial-watchdog > /tmp/watchdog; grep -q "watchdog armed" /tmp/watchdog && grep -q "watchdog stopped" /tmp/watchdog && exit 0; sleep 1; done; cat /tmp/watchdog; exit 1'
check "and it does not fire afterwards" on 'sleep 45; test "$(cut -d. -f1 /proc/uptime)" -gt 45'
check "it says so" on 'paritas notify list | grep -q "Paritas was updated to"'
check "the previous version is kept" on 'paritas system update | grep -q "kept on the stick to start instead"'
check "the array is served" served
on 'touch /boot/paritas.previous/marker'
check "a rollback makes the previous version the one that starts" on 'paritas system update rollback | grep -q "starts now" && test -f /boot/paritas/marker && test ! -e /boot/paritas.previous/marker'
check "and back again" on 'paritas system update rollback > /dev/null && test -f /boot/paritas.previous/marker && rm /boot/paritas.previous/marker'

echo "== a new system that does not start"
on 'cat > /root/release.zip' < "$zip"
check "another update is installed" on 'paritas system update install --file /root/release.zip 2>&1 | tail -1 | grep -q "is on the stick"'
# As a release whose system cannot start: its initramfs cut short, so the
# kernel panics (and restarts, panic=30).
on 'truncate -s 4096 /boot/paritas/initrd.img && sync'
shutdown
boot
check "the previous version was started instead, and put back in its place" on 'grep -q "live-media-path=/paritas.previous" /proc/cmdline && test "$(stat -c %s /boot/paritas/initrd.img)" -gt 1000000 && test ! -e /boot/paritas.previous && ! grep -q "^paritas_trial" /boot/EFI/paritas/grubenv'
check "with an alert" on 'paritas notify list | grep -q "did not start"'
check "the array is served" served
shutdown
boot
check "it starts as before" on 'grep -q "live-media-path=/paritas " /proc/cmdline'
check "the array is served" served
check "no watchdog outside a new version's try" on '! journalctl -b -u paritas-trial-watchdog | grep -q armed'
# A new system that hangs during its try (here, the watchdog's script on a
# made-up try, with a short limit): the watchdog restarts the board.
this_start=$(on 'cat /proc/sys/kernel/random/boot_id')
on 'printf "paritas_trial=2\n" > /tmp/trying && systemd-run --unit=hang-test /usr/local/lib/paritas/trial-watchdog /tmp/trying 10' > /dev/null
# Another start is another ID, however soon it answers again.
restarted() {
  local id
  for i in $(seq 1 60); do
    id=$(CONNECT=5 on 'cat /proc/sys/kernel/random/boot_id' 2> /dev/null) || id=
    [ -n "$id" ] && [ "$id" != "$this_start" ] && return 0
    sleep 3
  done
  return 1
}
check "a system that hangs during its try is restarted by the watchdog" restarted
check "and it starts again" on 'test "$(cut -d. -f1 /proc/uptime)" -lt 600'
check "the array is served" served
}

# Disks taken out, damaged, changed for larger ones; a UPS.
part_disks() {
# Disk 2 is missing from here on: what is written to it is held by parity
# alone.
boot 3
for i in $(seq 1 60); do on 'paritas status 2> /dev/null | grep -q "^held"' && break; sleep 5; done
on 'paritas start --force > /dev/null'
mounted || fail "the array is not served without disk 2"
echo "== disks are taken out of the array"
check "files on a disk that is missing" on 'mkdir -p /mnt/disk2/media/only && head -c 30M /dev/urandom > /mnt/disk2/media/only/parity.bin && sync && cd /mnt/user/media && find . -type f | sort | xargs -d "\n" sha256sum > /tmp/media.sum && grep -q only/parity.bin /tmp/media.sum'
check "a disk that was not emptied stays" on '! paritas remove disk2 --yes > /tmp/out 2>&1 && grep -q "was not emptied" /tmp/out && findmnt /mnt/disk2 > /dev/null || { cat /tmp/out; false; }'
check "the missing disk is emptied from parity" on 'paritas empty plan disk2 && paritas empty start && for i in $(seq 1 90); do paritas empty show | grep -q "^Disk 2 is empty" && exit 0; sleep 1; done; paritas empty show; exit 1'
check "its files are on another disk, the same" on 'test -f /mnt/disk1/media/only/parity.bin && cd /mnt/user/media && sha256sum -c --quiet /tmp/media.sum'
gone='for i in $(seq 1 120); do paritas status | grep -q "disk $n" || exit 0; sleep 2; done; paritas status; exit 1'
check "it is taken out" on 'n=2; paritas remove disk2 --yes | grep -q "being taken out" && ! findmnt /mnt/disk2 > /dev/null && '"$gone"
check "and told" on 'for i in $(seq 1 30); do paritas notify list | grep -q "Disk 2 was taken out of the array" && exit 0; sleep 1; done; paritas notify list; exit 1'
check "a disk that is there is taken out too, holding nothing" on 'n=3; paritas remove disk3 --yes | grep -q "being taken out" && '"$gone"
check "the last one stays" on '! paritas remove disk1 --with-files --yes > /tmp/out 2>&1 && grep -q "only data disk" /tmp/out && findmnt /mnt/disk1 > /dev/null || { cat /tmp/out; false; }'
check "parity agrees" on 'before=$(paritas status | grep "^check"); paritas check > /dev/null; for i in $(seq 1 120); do now=$(paritas status | grep "^check  *last") && [ "$now" != "$before" ] && break; sleep 2; done; echo "$now" | grep -q ": 0 mismatched byte(s)" || { paritas status; false; }'
check "the array starts with what is left" on 'systemctl reset-failed paritas; paritas stop > /dev/null && paritas start > /dev/null; for i in $(seq 1 60); do paritas status | grep -q "served by process" && break; sleep 2; done; ! paritas status | grep -qE "disk [23]|missing" && for i in $(seq 1 30); do mountpoint -q /mnt/user/media && break; sleep 1; done; cd /mnt/user/media && sha256sum -c --quiet /tmp/media.sum || { paritas status; false; }'
check "a disk that does not mount is said so" on 'paritas stop > /dev/null && rmdir /mnt/disk1 && touch /mnt/disk1 && paritas start > /dev/null; for i in $(seq 1 30); do paritas status | grep -q "xfs, not mounted" && exit 0; sleep 1; done; paritas status; exit 1'
check "it is tried again, and mounts" on 'rm /mnt/disk1; for i in $(seq 1 90); do findmnt /mnt/disk1 > /dev/null && ls /mnt/user/media > /dev/null && exit 0; sleep 1; done; paritas status; journalctl -u paritas -n 20 --no-pager; exit 1'
# An older boot drive left plugged in, which is found before the stick: a
# system of its own, that says so.
mkdir -p $work/decoy/root $work/decoy/fs
touch $work/decoy/root/decoy
mcopy -n -i $work/stick.img@@1M ::/paritas/filesystem.squashfs $work/decoy/fs/
mksquashfs $work/decoy/root $work/decoy/fs/filesystem.squashfs -quiet -no-progress -no-recovery > /dev/null
# A program that uses a disk, does not end when asked to, and is left out of
# the shutdown: it must not cost the array its clean stop.
on 'systemd-run -q --unit=stubborn -p DefaultDependencies=no -p WorkingDirectory=/mnt/disk1 -p KillMode=none sh -c "trap : TERM; while :; do sleep 1; done"'
down=$SECONDS
shutdown
echo "down in $((SECONDS - down)) s"
decoy=$work/decoy.img
truncate -s 1G $decoy
printf 'label: gpt\nstart=2048, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B\n' | sfdisk -q $decoy
mkfs.vfat -F 32 -n PARITAS --offset 2048 $decoy $((1022 * 1024)) > /dev/null
mmd -i $decoy@@1M ::/paritas ::/config
mcopy -i $decoy@@1M $work/decoy/fs/filesystem.squashfs ::/paritas/
echo 0.0.9 | mcopy -i $decoy@@1M - ::/paritas/version
rm -r $work/decoy
boot 3
check "a program that would not end did not keep the array from stopping cleanly" on 'for i in $(seq 1 30); do paritas status 2> /dev/null | grep -q "served by process" && break; sleep 2; done; ! journalctl -b -u paritas | grep -q "not stopped cleanly" && paritas system logs last | grep -q "the system goes down: killed sh"'
check "with an older boot drive plugged in too, the system comes from the stick it started from" on 'test $(blkid -t LABEL=PARITAS -o device | wc -l) = 2 && ! test -e /decoy && grep -q "paritas.stick=$(findmnt -no UUID /boot) " /proc/cmdline && test "$(lsblk -no SERIAL /dev/$(lsblk -no PKNAME $(findmnt -no SOURCE /boot)))" = PARITASSTICK'
check "what the stick refuses to answer was never taken for I/O errors" on '! paritas notify list | grep -q "I/O error"'
check "and nothing is told of another" on '! paritas notify list | grep -q "came from another drive"'

echo "== silent damage"
# One byte of a file is changed on its disk, below the array: nobody wrote
# to the file, so nothing but a check can know.
check "the checksums of the files are taken" on 'paritas checksums start > /dev/null; for i in $(seq 1 90); do paritas checksums show | grep -q "^last .*new or changed, 0 damaged" && break; sleep 2; done; paritas checksums show; f=$(ls /mnt/disk*/media/silent.bin | head -1); grep -q " media/silent.bin$" "${f%/media/silent.bin}/.paritas/checksums"'
# damage BYTE: writes BYTE at a place in the file, with the array stopped.
damage() {
  on 'if ! [ -e /run/silent-at ]; then
      f=$(ls /mnt/disk*/media/silent.bin | head -1); echo "$f" > /run/silent-file
      n=$(echo "$f" | grep -o "[0-9]*" | head -1); paritas status | grep "^ *disk $n " | grep -o "/dev/sd[a-z]*" | head -1 > /run/silent-disk
      echo $(($(xfs_io -r -c fiemap "$f" | sed -n "s/.*: \([0-9]*\)\.\.[0-9]*$/\1/p" | head -1) * 512)) > /run/silent-at
    fi
    paritas stop > /dev/null; for i in $(seq 1 30); do mountpoint -q /mnt/disk1 || break; sleep 1; done
    p=$(cat /run/silent-disk)2; echo "one byte at $(cat /run/silent-at) of $p, for $(cat /run/silent-file)"
    blockdev --setrw $p; printf '"$1"' | dd of=$p bs=1 seek=$(cat /run/silent-at) conv=notrunc status=none; sync; blockdev --setro $p; paritas start > /dev/null'
}
damage X
check "a parity check names the file" on 'paritas check > /dev/null; for i in $(seq 1 120); do paritas status | grep -q "^check  *last finished .*: 1 mismatched" && paritas status | grep -q "damaged: " && break; sleep 2; done; paritas status | grep -A3 "^check"; paritas status | grep -qF "may be damaged: $(cat /run/silent-file)" && ! paritas status | grep -q "not known on"'
check "and its notification does" on 'for i in $(seq 1 10); do paritas notify list | grep -qF "$(cat /run/silent-file)" && break; sleep 1; done; paritas notify list | grep -qF "$(cat /run/silent-file)"'
check "its checksum tells that this file is the damaged one" on 'paritas checksums start > /dev/null; for i in $(seq 1 90); do sleep 2; paritas checksums show | grep -q "^comparing" || break; done; paritas checksums show; test "$(paritas checksums show | grep "^damaged: ")" = "damaged: $(cat /run/silent-file)"'
check "the web page shows both" eval "weblogin && web /api/checksums -b $work/cookies | grep -q 'silent.bin' && web /api/status -b $work/cookies | grep -q 'silent.bin'"
mended='for i in $(seq 1 60); do paritas checksums show | grep -q "being repaired" || break; sleep 1; done; paritas checksums show'
check "it is repaired from parity" on 'f=$(cat /run/silent-file); test "$(dd if=$f bs=1 count=1 status=none)" = X && paritas checksums mend $f > /dev/null; '"$mended"'; ! paritas checksums show | grep -q "^damaged: " && test "$(dd if=$f bs=1 count=1 status=none)" = S && paritas notify list | grep -q "it was repaired from parity (4.0 KiB were wrong)" || { paritas notify list | head -5; false; }'
agrees='paritas check > /dev/null; for i in $(seq 1 120); do paritas status | grep -q "^check  *last finished .*: 0 mismatched" && exit 0; sleep 2; done; exit 1'
check "and parity agrees again" on "$agrees"
# Damaged again, and parity made to agree with that: it cannot give the file back.
damage X
on 'paritas check --policy rewrite > /dev/null; for i in $(seq 1 120); do paritas status | grep -q "^check  *last finished .*: 1 mismatched" && break; sleep 2; done
  paritas checksums start > /dev/null; for i in $(seq 1 90); do sleep 2; paritas checksums show | grep -q "^comparing" || break; done'
check "where parity agrees with the damage, nothing is written" on 'f=$(cat /run/silent-file); before=$(sha256sum < $f); paritas checksums mend $f > /dev/null; '"$mended"' | grep -q "not repaired: parity and the other disks do not give its old contents back" && test "$(sha256sum < $f)" = "$before" || { paritas checksums show; paritas status | grep -A3 "^check"; dd if=$f bs=1 count=1 status=none; journalctl -u paritas -n 12 --no-pager -o short; false; }'
damage S
check "put right by hand, it is not named any more" on 'paritas checksums start > /dev/null; for i in $(seq 1 90); do sleep 2; paritas checksums show | grep -q "^comparing" || break; done; paritas checksums show | grep -q "^last .*, 0 damaged"'
on 'paritas check --policy rewrite > /dev/null; for i in $(seq 1 120); do paritas status | grep -q "^check  *last finished .*: 1 mismatched" && break; sleep 2; done'
check "and parity agrees once more" on "$agrees"

echo "== larger disks"
# The array's disks are 1 GiB. Two larger ones are plugged in, on the spare
# USB controller: parity first, then a data disk, with files written all the
# while.
for n in 7 8; do
  truncate -s $((n - 4))G $work/disk$n.img
  monitor "drive_add 0 if=none,id=d$n,format=raw,file=$work/disk$n.img"
  monitor "device_add usb-storage,id=big$n,bus=spareusb.0,port=$((n - 6)),drive=d$n,serial=DISK$n"
  more+=(-drive if=none,id=d$n,format=raw,file=$work/disk$n.img
    -device usb-storage,id=big$n,bus=spareusb.0,port=$((n - 6)),drive=d$n,serial=DISK$n)
done
check "two larger disks are plugged in" on 'for i in $(seq 1 30); do ls /dev/disk/by-id/ | grep -q "DISK7-0:0$" && ls /dev/disk/by-id/ | grep -q "DISK8-0:0$" && exit 0; sleep 1; done; lsusb; exit 1'
big=/dev/disk/by-id/usb-QEMU_QEMU_HARDDISK_DISK
on 'find /mnt/user/media -type f -name "*.bin" -exec sha256sum {} + > /run/before.sums; touch /run/writing
  cat > /run/writer <<"END"
n=0
while [ -e /run/writing ]; do n=$((n + 1)); [ -e /run/paused ] || head -c 300K /dev/urandom > /mnt/user/media/live-$((n % 40)); sleep 0.05; done
END
  nohup sh /run/writer > /dev/null 2>&1 &'
# changed MEMBER: waits for the change, and that nothing was unprotected.
cat > $work/changed << 'END'
for i in $(seq 1 600); do
  s=$(paritas status)
  echo "$s" | grep -q "^health .*survive 1 more" || { echo "$s"; exit 1; }
  echo "$s" | grep -q "^changing" || break
  sleep 0.3
done
for i in $(seq 1 20); do paritas notify list | grep -q "$1 is on its new disk" && exit 0; sleep 0.5; done
paritas status; exit 1
END
sshed 'cat > /run/changed' < $work/changed
check "a smaller disk is refused, and one that is not blank" on '! paritas swap P '${big}6-0:0' --erase 2> /dev/null; ! paritas swap P /dev/sd_none 2> /dev/null'
# Cut short twice: the copy goes on, from where it was. Slowed for that, or it
# would be done before it could be.
monitor "block_set_io_throttle d7 0 0 80000000 0 0 0"
cat > $work/goes-on << 'END'
copied() { paritas status | sed -n "s/^changing .*: \([0-9]*\)\.[0-9]*%, .*/\1/p"; }
for i in $(seq 1 100); do n=$(copied); [ "${n:-0}" -ge "$1" ] && break; sleep 0.2; done
[ "${n:-0}" -ge "$1" ] || { echo "it did not come to $1%"; paritas status; exit 1; }
touch /run/paused; sleep 0.3
before=$(journalctl -b -u paritas | grep -c "from where it was")
if [ "$2" = kill ]; then systemctl kill -s KILL paritas; else paritas stop > /dev/null; for i in $(seq 1 60); do mountpoint -q /mnt/disk1 || break; sleep 1; done
  paritas scan | grep -q "being filled to become parity P" || { paritas scan; exit 1; }; paritas start > /dev/null; fi
for i in $(seq 1 90); do [ "$(journalctl -b -u paritas | grep -c "from where it was")" -gt "$before" ] && mountpoint -q /mnt/user/media && paritas status 2> /dev/null | grep -q "^health .*survive 1 more" && break; sleep 1; done
rm /run/paused
journalctl -b -u paritas | grep "from where it was" | tail -1
[ "$(journalctl -b -u paritas | grep -c "from where it was")" -gt "$before" ]
END
sshed 'cat > /run/goes-on' < $work/goes-on
check "a larger parity disk is copied to" on 'paritas swap P '${big}7-0:0' | grep -q "being copied"'
check "the copy goes on after the array was stopped" on 'bash /run/goes-on 10 stop'
check "and after the server was killed" on 'bash /run/goes-on 25 kill'
monitor "block_set_io_throttle d7 0 0 0 0 0 0"
check "parity is changed for a larger disk, protected all the while" on 'bash /run/changed "Parity P" && paritas status | grep -E "^ *parity P .* 3\.0 GiB  active"'
check "a data disk too" on 'n=$(paritas status | sed -n "s/^ *disk \([0-9]\) .* active.*/\1/p" | head -1); echo $n > /run/changed-disk; paritas swap disk$n '${big}8-0:0' > /tmp/swapped 2>&1 && bash /run/changed "Disk $n" && paritas status | grep -E "^ *disk $n .* [23]\.[0-9] GiB  active" || { echo "n=$n"; cat /tmp/swapped; paritas status; false; }'
check "its room is there once the array was started again" on 'rm /run/writing; sleep 1; n=$(cat /run/changed-disk); paritas stop > /dev/null; for i in $(seq 1 60); do mountpoint -q /mnt/disk$n || break; sleep 1; done; paritas start > /dev/null; for i in $(seq 1 60); do mountpoint -q /mnt/disk$n && mountpoint -q /mnt/user/media && break; sleep 1; done; df -h /mnt/disk$n; test $(df --output=size -B1M /mnt/disk$n | tail -1) -gt 2000'
# That disk is 4 GiB, of which 3 are used, as parity has no more. With parity on
# one as large, the rest of it can be used too: made ready while the shares are
# used, also over a crash, and there after the next start.
truncate -s 4G $work/disk9.img
wide="if=none,id=d9,format=raw,discard=unmap,detect-zeroes=unmap,file=$work/disk9.img"
monitor "drive_add 0 $wide"
monitor "device_add usb-storage,id=big9,bus=spareusb.0,port=3,drive=d9,serial=DISK9"
more+=(-drive $wide -device usb-storage,bus=spareusb.0,port=3,drive=d9,serial=DISK9)
check "a data disk cannot grow past parity" on 'n=$(cat /run/changed-disk); paritas grow disk$n 2>&1 | grep -q "as large as the smallest parity disk"; ! paritas grow P 2> /dev/null'
check "parity is changed for a disk as large as the data disk" on 'for i in $(seq 1 30); do ls /dev/disk/by-id/ | grep -q "DISK9-0:0$" && break; sleep 1; done; paritas swap P '${big}9-0:0' > /dev/null && bash /run/changed "Parity P" && paritas status | grep -E "^ *parity P .* 4\.0 GiB  active"'
check "and the data disk can use the rest of its own then" on 'paritas notify list | grep -q "can use more of its disk"'
monitor "block_set_io_throttle d8 0 0 60000000 0 0 0"
check "it is made ready while the shares are used" on 'n=$(cat /run/changed-disk); paritas grow disk$n | grep -q "being made ready" && ! paritas grow disk$n 2> /dev/null && head -c 3M /dev/urandom > /mnt/user/media/grown.bin && sha256sum /mnt/user/media/grown.bin > /run/grown.sum; for i in $(seq 1 60); do paritas status | grep -Eq "^growing .* [1-9][0-9.]*%, " && exit 0; sleep 0.3; done; paritas status; exit 1'
check "it goes on after the server was killed" on 'systemctl kill -s KILL paritas; sleep 2; for i in $(seq 1 90); do mountpoint -q /mnt/user/media && paritas status 2> /dev/null | grep -q "^growing" && exit 0; sleep 1; done; paritas status; exit 1'
monitor "block_set_io_throttle d8 0 0 0 0 0 0"
check "nothing is larger before the array was started again" on 'n=$(cat /run/changed-disk); for i in $(seq 1 240); do paritas status | grep -q "^growing .*ready to be larger" && break; sleep 0.5; done; paritas status | grep "^growing .*ready to be larger" && test $(blockdev --getsize64 /dev/ublkb$((n - 1))) -lt 3300000000'
check "its room and its filesystem are there after that" on 'n=$(cat /run/changed-disk); paritas stop > /dev/null; for i in $(seq 1 60); do mountpoint -q /mnt/disk$n || break; sleep 1; done; paritas start > /dev/null; for i in $(seq 1 60); do mountpoint -q /mnt/disk$n && mountpoint -q /mnt/user/media && break; sleep 1; done; df -h /mnt/disk$n; test $(df --output=size -B1M /mnt/disk$n | tail -1) -gt 3500 && paritas notify list | grep -q "Disk $n is larger" && ! paritas status | grep -q "^growing" && sha256sum --quiet -c /run/grown.sum'
check "the disks they replaced are not called members any more" on 'paritas scan > /tmp/scan; test $(grep -c " array " /tmp/scan) = $(paritas status | grep -cE "^ +(disk|parity) .* active") && ! grep -q "replaced since" /tmp/scan || { cat /tmp/scan; paritas status; false; }'
check "the files are as they were" on 'sha256sum --quiet -c /run/before.sums'
check "and parity agrees with all of it" on 'paritas check > /dev/null; for i in $(seq 1 240); do paritas status | grep -q "^check  *last finished just now: 0 mismatched" && exit 0; sleep 1; done; paritas status; exit 1'

echo "== a UPS"
# There is none on USB here: NUT's own simulated one stands in, first on
# "another computer" (another NUT server, here), then for the one on USB.
check "without a UPS, turning it on says so, and stays off" on 'paritas ups on 2>&1 | grep -q "no UPS was found on USB" && paritas ups show | grep -q "^ups  *off" && ! test -s /boot/config/paritas/ups.json'
on 'mkdir -p /run/xups/conf && cd /run/xups/conf && printf "[rack]\ndriver = dummy-ups\nport = rack.dev\n" > ups.conf && echo "LISTEN 127.0.0.1 3500" > upsd.conf && echo "#" > upsd.users
  printf "ups.mfr: Test\nups.model: Dummy 900\nups.status: OL\nbattery.charge: 100\nbattery.runtime: 1800\nups.load: 21\n" > rack.dev
  for c in "dummy-ups -a rack" upsd; do systemd-run -q --setenv=NUT_CONFPATH=/run/xups/conf --setenv=NUT_STATEPATH=/run/xups /usr/lib/nut/$c -F -u root; sleep 2; done'
check "one on another computer is watched" on 'paritas ups on --from rack@127.0.0.1:3500 | grep -q "Test Dummy 900 is watched" && paritas ups show | grep -q "the power is on"'
check "one there is not is told, and the other stays" on 'paritas ups on --from none@127.0.0.1:3500 2>&1 | grep -q "no UPS named none" && paritas ups show | grep -q "the power is on"'
check "the web page shows it" eval "weblogin && web /api/ups -b $work/cookies | grep -q '\"model\":\"Test Dummy 900\"'"
check "a power cut is told, and does not stop the server" on 'sed -i "s/OL/OB/" /run/xups/conf/rack.dev; sleep 14; paritas ups show | grep -q "on battery" && paritas notify list | grep -q "The power is out"'
check "and its end" on 'sed -i "s/OB/OL/" /run/xups/conf/rack.dev; sleep 14; paritas ups show | grep -q "the power is on" && paritas notify list | grep -q "The power is back"'
check "the programs for one on USB run, answering here only" on 'paritas ups off > /dev/null && systemctl stop paritas && sed -i "s/\"enabled\": false/\"enabled\": true, \"found\": {\"driver\":\"dummy-ups\",\"vendor\":\"\",\"product\":\"\"}/; s/\"source\": \"network\"/\"source\": \"usb\"/" /boot/config/paritas/ups.json && rm -f /boot/config/paritas/ups.json.tmp && mkdir -p /run/paritas/ups && cp /run/xups/conf/rack.dev /run/paritas/ups/auto && systemctl start paritas && sleep 14 && paritas ups show | grep -q "the power is on" && ss -ltn | grep -q "127.0.0.1:3493" && ! ss -ltn | grep -qE "(0.0.0.0|\*|\[::\]):3493"'
check "in a sandbox" on 'systemctl show -p CapabilityBoundingSet --value paritas-ups-driver | grep -qx "cap_setgid cap_setuid" && systemctl show -p DevicePolicy --value paritas-ups-driver | grep -qx closed'
check "its package stays while it is watched" on '! paritas package remove nut 2> /dev/null'
check "with the array started" on 'paritas status | grep -q "^health"'
# The battery nears its end: the server stops the array and turns off.
on 'sed -i "s/OL/OB LB/" /run/paritas/ups/auto'
for i in $(seq 1 90); do kill -0 $qemu 2> /dev/null || { qemu=; break; }; sleep 2; done
check "with its battery nearly empty, the server turns itself off" test -z "$qemu"
boot 3
check "having told why, and stopped the array cleanly" on 'paritas notify list | grep -q "shutting down: the power is out" && ! journalctl -b -u paritas | grep -qi "not stopped cleanly"'
check "it is watched again after the start" on 'systemctl is-active -q paritas-ups-driver paritas-ups || systemctl is-active -q paritas-ups; paritas ups show | grep -q "shuts down at 40% charge"'

echo "== every data disk is gone at once"
# One more data disk and a second parity disk, on the spare USB controller:
# one of them in the port of the old parity disk, which nothing uses any more.
monitor "device_del big7"
for n in 10 11; do
  truncate -s $((n == 11 ? 5 : 1))G $work/disk$n.img
  monitor "drive_add 0 if=none,id=d$n,format=raw,file=$work/disk$n.img"
  monitor "device_add usb-storage,id=big$n,bus=spareusb.0,port=$((n == 11 ? 1 : 4)),drive=d$n,serial=DISK$n"
done
on 'for i in $(seq 1 30); do ls /dev/disk/by-id/ | grep -q "DISK10-0:0$" && ls /dev/disk/by-id/ | grep -q "DISK11-0:0$" && break; sleep 1; done'
# settled N: waits until the array is served, survives N disks, and has none
# that is still being added.
settled() { served && on 'for i in $(seq 1 150); do s=$(paritas status); echo "$s" | grep -q "^health  *Protected: can survive '$1' more" && ! echo "$s" | grep -qE "^changing|folding|rebuilding" && exit 0; sleep 2; done; paritas status; exit 1'; }
check "another data disk" eval "on 'paritas stop > /dev/null; paritas add $(disk DISK10) --erase' && settled 1"
check "and a second parity disk" eval "on 'paritas stop > /dev/null; paritas add $(disk DISK11) --erase --parity' && settled 2"
cat > $work/all-gone << 'END'
names=$(paritas status | sed -n "s/^ *\(disk [0-9]*\) .* active .*/\1/p" | tr -d " ")
[ "$(echo "$names" | wc -l)" = 2 ] || { paritas status; exit 1; }
for d in $names; do findmnt /mnt/$d > /dev/null || paritas format $d --yes || exit 1; done
for d in $names; do mkdir -p /mnt/$d/media && head -c 20M /dev/urandom > /mnt/$d/media/gone-$d.bin || exit 1; done
sync; cd /mnt/user/media && find . -type f | sort | xargs -d "\n" sha256sum > /run/gone.sums && [ "$(grep -c gone-disk /run/gone.sums)" = 2 ] || exit 1
devices=$(paritas status | sed -n "s/^ *disk [0-9]* .*\/dev\/\(sd[a-z]*\) .*/\1/p")
[ "$(echo "$devices" | wc -l)" = 2 ] || { paritas status; exit 1; }
for d in $devices; do echo 1 > /sys/block/$d/device/delete; done
echo 3 > /proc/sys/vm/drop_caches
sha256sum -c --quiet /run/gone.sums || { paritas status; journalctl -u paritas -n 40 --no-pager; exit 1; }
for i in $(seq 1 30); do paritas status | grep -q "^health  *Unprotected" && exit 0; sleep 1; done
paritas status; exit 1
END
sshed 'cat > /run/all-gone' < $work/all-gone
check "every file is there, from parity alone" on 'bash /run/all-gone'
shutdown
}

# An array that begins without parity: disks 1 and 2, then disk 3, then parity on disk 5.
part_alone() {
boot
weblogin
csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
served || fail "the array is not served"

echo "== who may reach the server"
# A neighbour, near, in a network of the server's, and behind it someone with a public address, far.
on 'cat > /root/lab.sh << "END"
probe() { ip netns exec $1 python3 - "$2" << "PY"
import socket, sys
from concurrent.futures import ThreadPoolExecutor
def open_(a):
    s = socket.socket(socket.AF_INET6 if ":" in a[0] else socket.AF_INET); s.settimeout(1.5)
    try: return s.connect_ex(a) == 0
    finally: s.close()
ask = [(h, int(p)) for h in ("192.168.77.1", "fd00:77::1") for p in sys.argv[1].split(",")]
with ThreadPoolExecutor(50) as e: print(*(("6" if ":" in a[0] else "4") + ":" + str(a[1]) for a, o in zip(ask, e.map(open_, ask)) if o))
PY
}
listening() { ss -Hltn | awk "{print \$4}" | grep -v "127.0.0.\|\[::1\]" | sed "s/.*://" | sort -un | paste -sd,; }
END
printf "[Match]\nName=v0\n[Link]\nUnmanaged=yes\n" > /run/systemd/network/05-lab.network; networkctl reload; ip netns add near; ip netns add far
ip link add v0 type veth peer name v1 netns near; ip addr add 192.168.77.1/24 dev v0; ip -6 addr add fd00:77::1/64 dev v0 nodad; ip link set v0 up
ip -n near addr add 192.168.77.2/24 dev v1; ip -n near -6 addr add fd00:77::2/64 dev v1 nodad; ip -n near link set v1 up; ip -n near link set lo up
ip -n near link add w0 type veth peer name w1 netns far; ip -n near addr add 203.0.113.1/24 dev w0; ip -n near -6 addr add 2001:db8:9::1/64 dev w0 nodad; ip -n near link set w0 up
ip -n far addr add 203.0.113.9/24 dev w1; ip -n far -6 addr add 2001:db8:9::9/64 dev w1 nodad; ip -n far link set w1 up; ip -n far link set lo up; ip -n far route add default via 203.0.113.1; ip -n far -6 route add default via 2001:db8:9::1
ip netns exec near sysctl -qw net.ipv4.ip_forward=1 net.ipv6.conf.all.forwarding=1; ip route add 203.0.113.0/24 via 192.168.77.2; ip -6 route add 2001:db8:9::/64 via fd00:77::2; paritas share set media --nfs 192.168.77.0/24 > /dev/null; sleep 3'
check "nothing that listens is open from outside, over IPv4 or IPv6" on '. /root/lab.sh; p=$(listening); echo "listening: $p"; n=$(probe near "$p"); f=$(probe far "$p"); echo "near: $n"; echo "far: $f"; test -z "$f" && for x in 4:22 4:111 4:443 4:445 4:2049 6:22 6:443 6:445; do case " $n " in *" $x "*) ;; *) exit 1 ;; esac; done'
check "a service is opened to everyone, and a network added" on '. /root/lab.sh; paritas allowlist --open ssh > /dev/null && test "$(probe far 22,443,445)" = "4:22 6:22" && paritas allowlist --open containers --networks 203.0.113.0/24 > /dev/null && test "$(probe far 22,443)" = "4:22 4:443" && paritas allowlist --networks none > /dev/null && test -z "$(probe far 22,443)" && ! paritas allowlist --networks 0.0.0.0/0 2> /dev/null'
# One that Docker passes on, and one in the server's own network: over IPv6, both are programs on the server.
check "what containers offer is open, until it is closed, also with Docker started anew" on '. /root/lab.sh; for i in $(seq 1 60); do docker info > /dev/null 2>&1 && break; sleep 1; done; py="-v /usr:/usr:ro -v /lib:/lib:ro -v /lib64:/lib64:ro --entrypoint /usr/bin/python3 paritas-test:1 -m http.server --bind ::"
  docker run -d --name lab -p 7001:7000 $py 7000 > /dev/null; docker run -d --name lab2 --network host $py 7002 > /dev/null; all="4:7001 4:7002 6:7001 6:7002"
  for i in $(seq 1 20); do test "$(probe far 7001,7002)" = "$all" && break; sleep 1; done; echo "open after $i s: $(probe far 7001,7002)"; test "$(probe far 22,7001,7002)" = "$all" && paritas allowlist --open none > /dev/null && test -z "$(probe far 7001,7002)" && test "$(probe near 7001,7002)" = "$all" && paritas docker disable > /dev/null 2>&1; paritas docker enable > /dev/null 2>&1; for i in $(seq 1 60); do docker info > /dev/null 2>&1 && break; sleep 1; done; docker start lab lab2 > /dev/null; sleep 12; test -z "$(probe far 22,7001,7002)" && test "$(probe near 7001,7002)" = "$all"; r=$?; echo "closed: far: $(probe far 7001,7002) near: $(probe near 7001,7002)"; docker rm -f lab lab2 > /dev/null; exit $r'
check "rules that someone emptied, or removed, are put back" on '. /root/lab.sh; for i in iptables ip6tables; do $i -t mangle -F; $i -t mangle -X; done; for i in $(seq 1 30); do test -z "$(probe far 22,445)" && break; sleep 1; done; echo "after $i s"; test -z "$(probe far 22,445)" && test -n "$(probe near 22)"'
check "the rules stay while the server dies and the next one comes" on '. /root/lab.sh; kill -9 $(systemctl show -P MainPID paritas); a=$(probe far 22,443,445); sleep 12; b=$(probe far 22,443,445); test -z "$a$b" && test -n "$(probe near 22)"'
check "turned off, all is as before" on '. /root/lab.sh; paritas allowlist --enabled false > /dev/null && test "$(probe far 22,445)" = "4:22 4:445 6:22 6:445"; r=$?; paritas allowlist --enabled true --open containers > /dev/null; exit $r'
on 'ip netns del near; ip netns del far; rm /run/systemd/network/05-lab.network; paritas share set media --nfs off > /dev/null'
echo "== copies of other servers are taken in"
check "not before that is chosen" on 'paritas mirror receive show | grep -q "are not taken in" && ! command -v restic > /dev/null && ! paritas mirror receive invite Ann 2> /dev/null'
check "it is turned on, with its package" on 'paritas share set safe --cache no > /dev/null; for i in $(seq 1 30); do mountpoint -q /mnt/user/safe && break; sleep 1; done; paritas mirror receive on --share safe --room 1 | grep -q "in the share safe" && paritas mirror receive show | grep -q "are taken in" && ! paritas package remove restic 2> /dev/null'
check "without powers, and with nothing else in sight" on 'p=$(systemctl show -P MainPID paritas-mirror-receiving); grep -q "^CapEff:.*0000000000000000$" /proc/$p/status && ls "/proc/$p/root/mnt/user/safe/Mirror Backups" > /dev/null && ! ls /proc/$p/root/mnt/disk1 2> /dev/null && ! ls /proc/$p/root/etc/paritas 2> /dev/null | grep -q .'
on 'paritas mirror receive invite "Ann'"'"'s" 2> /dev/null' > $work/invitation
invited() { # KEY: what the invitation says, as the other server reads it.
  python3 -c 'import base64,json,sys; t="".join(open(sys.argv[1]).read().split()).split(".",1)[1]; print(json.loads(base64.urlsafe_b64decode(t+"="*(-len(t)%4))[:-4])[sys.argv[2]])' $work/invitation $1
}
login=$(invited name) pass=$(invited password)
check "an invitation says where, and no more than once" eval "invited addresses | grep -q '10\.0\.2\.15' && ! on 'cat /etc/paritas/mirror-receiving.json /run/paritas/mirror-receiving/logins' | grep -q -- '$pass'"
# The other server, here: it knows the name in the certificate by its own list of names.
# All it has of this one is the invitation: the certificate too.
{ echo "-----BEGIN CERTIFICATE-----"; invited certificate | fold -w 64; echo "-----END CERTIFICATE-----"; } > $work/invited.pem
on "mkdir -p /run/ann && cd /run/ann && echo '$(base64 -w0 $work/invited.pem)' | base64 -d > certificate.pem && echo '127.0.0.1 mirror.paritas.internal' >> /etc/hosts && echo a-key > key && mkdir films && head -c 20M /dev/urandom > films/one && echo hello > films/two
  printf 'export RESTIC_REST_USERNAME=$login RESTIC_REST_PASSWORD=$pass RESTIC_PASSWORD_FILE=/run/ann/key RESTIC_CACHE_DIR=/run/ann/cache\nr() { timeout 60 restic --cacert /run/ann/certificate.pem -r rest:https://mirror.paritas.internal:8480/$login/ \"\$@\"; }\n' > env"
check "the certificate is the one of the invitation" eval "test \"\$(on 'openssl x509 -in /run/paritas/mirror-receiving/certificate.pem -outform der | base64 -w0')\" = '$(invited certificate)'"
check "a copy is taken in" on '. /run/ann/env; for i in $(seq 1 30); do r init > /tmp/out 2>&1 && break; sleep 2; done; cd /run/ann && r backup films > /tmp/out 2>&1 && paritas mirror receive show | grep -q "Ann.s .*sends here" || { cat /tmp/out; paritas mirror receive show; journalctl -u paritas-mirror-receiving -n 10 --no-pager; false; }'
check "nobody here can read it, nor open it over the network" on 'cd "/mnt/user/safe/Mirror Backups" && test -s */config && ! grep -rq hello . && case $(stat -c %a .) in *00) ;; *) exit 1 ;; esac; cd /; ! setpriv --reuid=nobody --regid=users --clear-groups ls "/mnt/user/safe/Mirror Backups" 2> /dev/null && setpriv --reuid=nobody --regid=users --clear-groups ls /mnt/user/safe > /dev/null'
check "the sender cannot remove it" on '. /run/ann/env; r forget latest > /tmp/out 2>&1; grep -q 403 /tmp/out && r snapshots 2> /dev/null | grep -q "^1 snapshots"'
check "it stops with the array, and comes back with it" on 'paritas stop > /dev/null && ! systemctl is-active -q paritas-mirror-receiving && paritas start > /dev/null; for i in $(seq 1 60); do systemctl is-active -q paritas-mirror-receiving && break; sleep 1; done; . /run/ann/env; cd /run/ann; r restore latest --target back > /tmp/out 2>&1; diff -r films back/films || diff -r films back/run/ann/films || { cat /tmp/out; false; }'
check "its login ends, and the copies stay until they are deleted" on '. /run/ann/env; ! paritas mirror receive end "Ann'"'"'s" --delete 2> /dev/null; paritas mirror receive end "Ann'"'"'s" | grep -q "sends no more" && for i in $(seq 1 40); do r snapshots 2>&1 | grep -q 401 && break; sleep 1; done; r snapshots 2>&1 | grep -q 401 && test "$(ls "/mnt/user/safe/Mirror Backups" | wc -l)" = 1'
echo "== a share is sent to another server: this one, by its own invitation"
# A share on two disks, with names and files of every kind.
on 'chmod 700 /run/ann; paritas share set "my films" --cache no > /dev/null; cat > /boot/config/mirror.sh << "END"
s="/mnt/user/my films"
# The other server as any restic sees it, with the invitation and the key: r LOGIN PASSWORD ARGS…
r() { local n=$1 p=$2; shift 2; RESTIC_REST_USERNAME=$n RESTIC_REST_PASSWORD=$p RESTIC_PASSWORD_FILE=/run/ann/own-key timeout 60 restic --no-cache --cacert /run/ann/certificate.pem -r rest:https://mirror.paritas.internal:8480/$n/ "$@"; }
# How many runs there were.
runs() { python3 -c "import json; print(sum(len(p[\"runs\"]) for p in json.load(open(\"/boot/config/state/mirror-runs.json\")).values()))" 2> /dev/null || echo 0; }
# Waits until there were more than N, and prints how the last one went: ran N [SECONDS]
ran() { for i in $(seq 1 ${2:-90}); do [ $(runs) -gt $1 ] && break; sleep 1; done; [ $(runs) -gt $1 ] && paritas mirror show | grep "last "; }
sending() { systemctl list-units --all --plain --no-legend "paritas-mirror-sending*" | cut -d" " -f1; }
snapshots() { ls -d /mnt/snapshots/"my films"/@GMT* /mnt/disk*/.snapshots/"my films"/* 2> /dev/null; }
# What is in a folder: names, kinds, modes, owners, times, attributes and contents.
list() { python3 - "$1" << "PY"
import hashlib, os, sys
for base, folders, files in os.walk(sys.argv[1]):
    for n in sorted(folders + files):
        p = os.path.join(base, n); s = os.lstat(p); link = os.path.islink(p)
        noted = {a: os.getxattr(p, a) for a in ([] if link else os.listxattr(p)) if a.startswith("user.")}
        what = os.readlink(p) if link else hashlib.md5(open(p, "rb").read()).hexdigest() if n in files else ""
        print(os.path.relpath(p, sys.argv[1]), oct(s.st_mode), s.st_uid, s.st_gid, s.st_mtime_ns, noted, what, sep="|")
PY
}
# The size of what was sent, in MiB, and of what the last version added.
there() { du -sm "/mnt/user/safe/Mirror Backups" | cut -f1; }
restoring() { systemctl list-units --all --plain --no-legend "paritas-mirror-restoring*" | grep -q .; }
# Waits for the restore that was just asked for: its unit comes, and goes.
restored() { for i in $(seq 1 100); do restoring && break; sleep 0.1; done; for i in $(seq 1 120); do restoring || break; sleep 0.5; done; sleep 1; }
version() { paritas mirror versions "my films" | head -1 | cut -d" " -f1; }
END
  mkdir -p "/mnt/disk1/my films/a" "/mnt/disk2/my films/b"; cd "/mnt/disk1/my films/a" && head -c 9M /dev/urandom > big && echo one > "with spaces" && echo two > "10:30 \"best\" o'"'"'clock" && echo three > "Müller & Söhne €" && echo four > "50%n \$HOME" && chown 1234:2345 "with spaces" && chmod 600 "with spaces" && chmod 2755 "50%n \$HOME" && touch -d "2001-02-03 04:05:06.789" "with spaces" && ln -s ../nowhere link && ln big hard && : > empty && python3 -c "import os; os.setxattr(\"big\", \"user.note\", b\"kept\")"
  cd "/mnt/disk2/my films/b" && head -c 5M /dev/urandom > other && echo five > closed && chown 1235 closed && chmod 000 closed && mkdir -m 700 mine && echo six > mine/file && chown -R 1236 mine; sync'
check "an invitation is accepted, once" on 'paritas mirror receive invite Own 2> /dev/null > /run/ann/own; for i in $(seq 1 20); do paritas mirror accept < /run/ann/own > /tmp/out 2>&1 && break; sleep 2; done; echo "tries: $i"; grep -q "ready to take copies" /tmp/out && grep -q "write down the key" /tmp/out && ! paritas mirror accept < /run/ann/own 2> /dev/null && paritas mirror receive show | grep -q "Own .*sends here" || { cat /tmp/out; false; }'
on 'cat /run/ann/own' > $work/invitation
own=$(invited name) own_pass=$(invited password)
check "nothing is sent before the key was typed back" on '! paritas mirror send "my films" --now > /tmp/out 2>&1 && grep -q "write the key down" /tmp/out && ! echo ABCD-EFGH | paritas mirror key --enter > /dev/null 2>&1 && ! paritas mirror send "my films" 2> /dev/null && paritas mirror show | grep -q "not typed back" && paritas mirror key 2> /dev/null > /run/ann/own-key && tr A-Z a-z < /run/ann/own-key | tr -d "-" | paritas mirror key --enter | grep -q "that is the key"'
check "then the share is sent" on '. /boot/config/mirror.sh; paritas mirror send "my films" --at 23:59 --now > /dev/null && ran 0 > /tmp/out; grep -q "last sent: 10 files are there" /tmp/out || { cat /tmp/out; paritas mirror show; journalctl -b --no-pager -n 40 | cut -c1-250; false; }'
check "its snapshot is gone, and all else of the run" on '. /boot/config/mirror.sh; test -z "$(snapshots)" && test -z "$(sending)" && ! ls -d /run/paritas/mirror-* | grep -v "mirror-receiving$" || { snapshots; sending; ls /run/paritas; false; }'
check "any restic gets it back with the key: every name, byte, owner, mode and time" on ". /boot/config/mirror.sh; r $own '$own_pass' restore latest:/share --target /run/back > /tmp/out 2>&1; list \"\$s\" | sort > /tmp/here; list /run/back | sort > /tmp/there; rm -rf /run/back; test \$(wc -l < /tmp/here) = 14 && diff /tmp/here /tmp/there || { cat /tmp/out /tmp/here; false; }"
went() { on ". /boot/config/mirror.sh; r $own '$own_pass' snapshots --json 2> /dev/null" | python3 -c 'import json, sys
s = json.load(sys.stdin)[-1]["summary"]; print(*(s["files_" + k] for k in ("new", "changed", "unmodified")))'; }
again() { on '. /boot/config/mirror.sh; echo new > "$s/a/new"; echo changed > "$s/a/empty"; n=$(runs); paritas mirror send "my films" --now > /dev/null; ran $n > /tmp/out; grep -q "last sent" /tmp/out || { cat /tmp/out; false; }' && test "$(went)" = "1 1 9" || { went; false; }; }
check "sent again, only what is new or changed is read" again
check "the versions are listed, the newest first" on 'paritas mirror versions "my films" > /tmp/out; test "$(grep -o "1[0-9] files" /tmp/out | xargs)" = "11 files 10 files" || { cat /tmp/out; false; }'
gets_back() { on '. /boot/config/mirror.sh; v=$(version); list "$s" | sort > /tmp/here; for name in "Restored $v" "Restored $v (2)"; do paritas mirror restore $v --into media > /tmp/out 2>&1; restored; list "/mnt/user/media/$name" | sort | diff /tmp/here - || { cat /tmp/out; journalctl -b --no-pager -n 20 | cut -c1-250; ls -la /mnt/user/media; exit 1; }; done; rm -r /mnt/user/media/Restored*'; }
check "and one is got back, twice, each time into a new folder: every byte, owner, mode and time" gets_back
check "and one folder of it" on '. /boot/config/mirror.sh; v=$(version); paritas mirror restore $v --path b/mine --into media > /tmp/out 2>&1; restored; list "$s/b/mine" > /tmp/here; list "/mnt/user/media/Restored $v/mine" | diff /tmp/here - && test "$(stat -c "%u %a %y" "/mnt/user/media/Restored $v/mine")" = "$(stat -c "%u %a %y" "$s/b/mine")" || { cat /tmp/out; ls -la /mnt/user/media/Rest*; false; }; r=$?; rm -r /mnt/user/media/Restored*; exit $r'
check "and one file of it" on '. /boot/config/mirror.sh; v=$(version); paritas mirror restore $v --path "a/with spaces" --into media > /tmp/out 2>&1; restored; test "$(cat "/mnt/user/media/Restored $v/with spaces")" = one && test "$(stat -c "%u %g %a" "/mnt/user/media/Restored $v/with spaces")" = "1234 2345 600" || { cat /tmp/out; ls -la /mnt/user/media/Rest*; journalctl -b --no-pager -n 12 | cut -c1-250; false; }; r=$?; rm -rf /mnt/user/media/Restored*; exit $r'
check "what is not in it is said, and leaves nothing" on '. /boot/config/mirror.sh; paritas mirror restore $(version) --path "a/nothing" --into media > /dev/null 2>&1; restored; ! ls -d /mnt/user/media/Restored* 2> /dev/null'
# The same by the web page: another pair, whose copy is made, read and got back.
mirror() { webpost "/api/mirror/$1" "$2" > $work/mirror.json; }
got() { python3 -c 'import json, sys
d = json.load(open(sys.argv[1])); print(eval(sys.argv[2], {"d": d}))' "$work/mirror.json" "$1"; }
by_page() {
  weblogin && csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json) && mirror invite '{"label":"By the page"}' && got 'd["invitation"]' > $work/invitation && page_pass=$(invited password) && to=$(invited name) \
    && mirror accept "$(got '__import__("json").dumps({"invitation": d["invitation"]})')" && got 'd["done"]' && mirror key '{}' && test "$(got 'd["key"]')" = "$(on 'cat /run/ann/own-key')" \
    && mirror copy "{\"share\":\"my films\",\"to\":\"$to\",\"at\":\"23:59\",\"days\":[0,2]}" && got 'd["done"]' && mirror copy/run "{\"share\":\"my films\",\"to\":\"$to\"}" && got 'd["done"]' || return 1
  for i in $(seq 1 60); do web /api/mirror -b $work/cookies > $work/mirror.json; [ "$(got '[c["runs"][0]["result"] for c in d["sending"]["copies"] if c["to"] == "'$to'" and c["runs"]]')" = "['done']" ] && break; sleep 1; done
  test $i -lt 60 && got '[(s["label"], s["used"]) for s in d["receiving"]["senders"]]' | grep -q "('By the page', True)" && ! grep -qF -e "$page_pass" -e "$(on 'cat /run/ann/own-key')" $work/mirror.json \
    && mirror versions "{\"to\":\"$to\"}" && test "$(got '[(v["share"], v["files"]) for v in d["versions"]]')" = "[('my films', 11)]" && id=$(got 'd["versions"][0]["id"]') \
    && mirror restore "{\"to\":\"$to\",\"version\":\"$id\",\"into\":\"media\"}" && got 'd["done"]' && on ". /boot/config/mirror.sh; restored; list \"\$s\" | sort > /tmp/here; list \"/mnt/user/media/Restored $id\" | sort | diff /tmp/here -; r=\$?; rm -r /mnt/user/media/Restored*; exit \$r" \
    && mirror copy/forget "{\"share\":\"my films\",\"to\":\"$to\"}" && got 'd["done"]' && mirror forget "{\"name\":\"$to\"}" && got 'd["done"]' && mirror end "{\"name\":\"$to\",\"delete\":true}" && got 'd["done"]' && test "$(on 'ls "/mnt/user/safe/Mirror Backups" | wc -l')" = 2
}
check "the web page does all of it too" eval "by_page || { cat $work/mirror.json; false; }"
page_pass=${page_pass:-none}
check "but nothing of it without a login" eval "web /api/mirror | grep -q 'log in first' && web /api/mirror/key -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d '{}' | grep -q 'log in first'"
# Slowly, to look at it and to be in its middle.
on '. /boot/config/mirror.sh; head -c 160M /dev/urandom > "$s/slow"; sync; runs > /tmp/before; there > /tmp/size; paritas mirror send "my films" --limit 1500 --now > /dev/null; for i in $(seq 1 60); do grep -qsx restic /proc/$(systemctl show -P MainPID "$(sending)" 2> /dev/null)/comm && break; sleep 0.5; done; for i in $(seq 1 60); do test $(there) -ge $(($(cat /tmp/size) + 45)) && break; sleep 1; done'
check "it runs with one power, and sees nothing else of the array" on '. /boot/config/mirror.sh; p=$(systemctl show -P MainPID "$(sending)"); grep -q "^CapEff:.*0000000000000004$" /proc/$p/status && ls "/proc/$p/root/share/a" > /dev/null && ! ls -A /proc/$p/root/mnt | grep -q . && ! ls /proc/$p/root/etc/paritas 2> /dev/null | grep -q .'
nobody='setpriv --reuid=nobody --regid=users --clear-groups'
secrets() { on "key=\$(cat /run/ann/own-key); { $nobody ps axwwe; ps axww; systemctl show '*'; journalctl -b --no-pager; paritas system diagnostics; paritas mirror show; paritas mirror receive show; } > /run/ann/said 2>&1; ! grep -F -e \"\$key\" -e '$own_pass' -e '$page_pass' /run/ann/said | grep -v \"grep -F\" | cut -c1-200 | grep . && ! $nobody grep -rIlsF -e \"\$key\" -e '$own_pass' -e '$page_pass' /boot /etc /run /tmp /var /mnt/disk1/.paritas /mnt/disk2/.paritas | grep ."; }
check "neither the key nor the password is seen by others, or said" secrets
check "the array stops soon in the middle of it" on '. /boot/config/mirror.sh; test $(runs) = $(cat /tmp/before) && a=$(date +%s) && paritas stop > /tmp/out 2>&1 && b=$(($(date +%s) - a)) && echo "after $b s" && test $b -le 30 && test -z "$(sending)" && ! grep -q " /mnt/disk" /proc/mounts || { cat /tmp/out; sending; grep " /mnt/" /proc/mounts; false; }'
check "and it goes on by itself once it is started" on '. /boot/config/mirror.sh; paritas start > /dev/null; for i in $(seq 1 60); do mountpoint -q "$s" && break; sleep 1; done; paritas mirror show | grep -q "last cut short"; paritas mirror send "my films" --limit 0 > /dev/null; ran $(($(cat /tmp/before) + 1)) 150 > /tmp/out; grep -q "last sent" /tmp/out && test -z "$(snapshots)" || { cat /tmp/out; snapshots; paritas mirror show; journalctl -u paritas -b --no-pager | tail -30; false; }'
added() { on ". /boot/config/mirror.sh; r $own '$own_pass' snapshots --json 2> /dev/null" | python3 -c 'import json, sys
print(json.load(sys.stdin)[-1]["summary"]["data_added_packed"] >> 20)'; }
check "without sending again what was there" eval 'a=$(added); echo "$a MiB of 160"; test $a -gt 40 && test $a -lt 145'
check "the first of two runs that fail is told of, with why" on '. /boot/config/mirror.sh; paritas mirror receive off > /dev/null; for i in 1 2; do n=$(runs); paritas mirror send "my films" --now > /dev/null; ran $n > /tmp/out; grep -q "last failed: .* is not reached" /tmp/out || { cat /tmp/out; exit 1; }; done; test $(paritas notify list | grep -c "Share my films was not sent to") = 1 || { paritas notify list | head; false; }'
check "and that it works again" on '. /boot/config/mirror.sh; paritas mirror receive on > /dev/null; for i in $(seq 1 20); do ss -ltn | grep -q ":8480 " && break; sleep 1; done; n=$(runs); paritas mirror send "my films" --now > /dev/null; ran $n > /tmp/out; grep -q "last sent" /tmp/out && paritas notify list | grep -q "Share my films is sent to .* again" || { cat /tmp/out; false; }'
# As if others had sent a lot: a file that is mostly a hole.
check "the other server is full: told within a minute" on '. /boot/config/mirror.sh; paritas mirror receive off > /dev/null; truncate -s 1020M "/mnt/user/safe/Mirror Backups/hole"; paritas mirror receive on > /dev/null; for i in $(seq 1 20); do ss -ltn | grep -q ":8480 " && break; sleep 1; done; head -c 20M /dev/urandom > "$s/slow"; n=$(runs); a=$(date +%s); paritas mirror send "my films" --now > /dev/null; ran $n > /tmp/out; b=$(($(date +%s) - a)); echo "after $b s"; paritas mirror receive off > /dev/null; rm "/mnt/user/safe/Mirror Backups/hole"; paritas mirror receive on > /dev/null; test $b -le 60 && grep -q "last failed: .*no more room" /tmp/out || { cat /tmp/out; false; }'
check "a server dies in the middle of it: the next one can send it" on '. /boot/config/mirror.sh; echo more > "$s/more"; head -c 30M /dev/urandom > "$s/slow"; n=$(runs); paritas mirror send "my films" --limit 300 --now > /dev/null; for i in $(seq 1 60); do test -n "$(sending)" && break; sleep 0.5; done; sleep 3; p=$(systemctl show -P MainPID paritas); kill -9 $p; for i in $(seq 1 60); do q=$(systemctl show -P MainPID paritas); [ "$q" != 0 ] && [ "$q" != "$p" ] && paritas status 2> /dev/null | grep -q "served by process $q" && break; sleep 1; done; paritas mirror send "my films" --limit 0 --now > /dev/null; ran $n > /tmp/out; grep -q "last sent" /tmp/out && test -z "$(snapshots)" && test -z "$(sending)" || { cat /tmp/out; sending; snapshots; paritas mirror show; journalctl -b --no-pager -n 40 | cut -c1-250; false; }'
echo "== old copies are removed there, once a month"
# 12 versions of a year, and a month gone by on both sides.
on '. /boot/config/mirror.sh; echo "10.0.2.15 mirror.paritas.internal" > /dev/null; mkdir -p /share; mount --bind "$s" /share; export OWN='"$own"' PASS='"'$own_pass'"'; cd /; for d in $(seq 360 -30 30); do r $OWN "$PASS" backup -q /share --tag="share=my films" --host=$(hostname) --group-by=tags --ignore-inode --time "$(date -d "$d days ago" "+%F %T")"; done; umount /share
  cat > /root/month.sh << "END"
paritas stop > /dev/null; systemctl stop paritas
python3 - << "PY"
import json, os, time
def change(p, f):
    d = json.load(open(p)); f(d); open(p, "w").write(json.dumps(d))
    if os.path.exists(p + ".tmp"): os.remove(p + ".tmp")
def theirs(d):
    for s in d["senders"]: s["invited"] = int(time.time()) - 40 * 86400; s["door"]["opened"] = 0
def ours(d):
    for k in d: d[k]["removed"] = 0
change("/boot/config/paritas/mirror-receiving.json", theirs); change("/boot/config/state/mirror-runs.json", ours)
PY
systemctl reset-failed paritas; systemctl start paritas; for i in $(seq 1 90); do paritas mirror receive show 2> /dev/null | grep -q "are taken in" && mountpoint -q "/mnt/user/my films" && break; [ $i != 20 ] || paritas start > /dev/null 2>&1; sleep 1; done
END
closed() { for i in $(seq 1 50); do systemctl is-active -q paritas-mirror-removing || return 0; sleep 5; done; return 1; }
declare -f closed >> /boot/config/mirror.sh'
check "what the rule does not keep goes, and the state before is kept" on '. /boot/config/mirror.sh; before=$(paritas mirror versions "my films" | wc -l); paritas mirror send "my films" --keep daily=7,monthly=3 > /dev/null; bash /root/month.sh; n=$(runs); paritas mirror send "my films" --now > /dev/null; ran $n 240 > /tmp/out; cat /tmp/out; after=$(paritas mirror versions "my films" | wc -l); names=$(find /mnt/*/safe/"Mirror Backups"/.before -path "*/snapshots/*" -type f | sort -u | wc -l); echo "$before versions, $after left, $names kept from before"; grep -q "old versions were removed" /tmp/out && test $before -ge 14 && test $after -le 10 && test $names -ge $before && closed || { paritas mirror show; paritas mirror receive show; find /mnt/user/safe/"Mirror Backups" -path "*/locks/*" | head -3; ls -lat /mnt/user/safe/"Mirror Backups"/*/snapshots | head -4; python3 -c "import json; d=json.load(open(\"/boot/config/paritas/mirror-receiving.json\")); print([(s[\"label\"], s[\"invited\"], s[\"removes\"], {k: v for k, v in s[\"door\"].items() if k != \"before\"}) for s in d[\"senders\"]]); print(open(\"/boot/config/state/mirror-runs.json\").read())"; date +%s; journalctl -b -u paritas --no-pager -o cat | grep "Mirror Backup" | tail; false; }'
check "a thief removes all of it: the owner is told, and has it back" on '. /boot/config/mirror.sh; paritas mirror receive that-is-right Own > /dev/null 2>&1; bash /root/month.sh; paritas mirror versions "my films" | cut -d" " -f1 | sort > /tmp/versions; n=$(runs); paritas mirror send "my films" --now > /dev/null; ran $n 240 > /dev/null; paritas mirror versions "my films" | cut -d" " -f1 | sort > /tmp/versions; systemctl is-active -q paritas-mirror-removing || exit 1
  python3 - '"$own '$own_pass'"' << "PY"
import base64, json, ssl, sys, urllib.request
c = ssl.create_default_context(cafile="/run/ann/certificate.pem"); me, word = sys.argv[1:]
a = {"Authorization": "Basic " + base64.b64encode(f"{me}:{word}".encode()).decode(), "Accept": "application/vnd.x.restic.rest.v2"}
def ask(how, what): return urllib.request.urlopen(urllib.request.Request(f"https://mirror.paritas.internal:8481/{me}/{what}", method=how, headers=a), context=c)
for k in ("snapshots", "index", "data", "keys"):
    for f in json.load(ask("GET", k + "/")): ask("DELETE", k + "/" + f["name"])
ask("DELETE", "config")
PY
  closed; for i in $(seq 1 20); do paritas notify list | grep -q "were removed: is that right" && break; sleep 1; done; paritas mirror receive show | grep -q "MUCH WAS REMOVED" && ! paritas mirror versions "my films" > /dev/null 2>&1 && paritas mirror receive bring-back Own | grep -q "as they were before" && ! paritas mirror versions "my films" | cut -d" " -f1 | sort | comm -13 - /tmp/versions | grep . && r '"$own '$own_pass'"' check --read-data --no-lock > /tmp/out 2>&1 || { paritas mirror receive show; tail -5 /tmp/out; journalctl -u paritas -b --no-pager -o cat | grep "Mirror Backup" | tail; false; }'
# After a fire: nothing is left of the server that sent, but the key on paper.
check "a new server gets the place of a lost one, and its copies with the key" on '. /boot/config/mirror.sh; paritas mirror versions "my films" > /tmp/were; test -s /tmp/were && paritas stop > /dev/null; rm -f /boot/config/paritas/mirror-{sending,key}.json /boot/config/state/mirror-runs.json; systemctl reset-failed paritas; systemctl restart paritas; for i in $(seq 1 90); do paritas mirror receive show 2> /dev/null | grep -q "are taken in" && break; [ $i != 20 ] || paritas start > /dev/null 2>&1; sleep 1; done; paritas mirror show | grep -q "none yet" && paritas mirror receive invite "New one" --instead-of Own 2> /dev/null > /run/ann/new; for i in $(seq 1 20); do ! paritas mirror accept < /run/ann/new > /tmp/out 2>&1 || exit 1; grep -q "another key" /tmp/out && break; sleep 2; done; grep -q "another key" /tmp/out && paritas mirror key --enter < /run/ann/own-key > /tmp/out 2>&1 && paritas mirror accept < /run/ann/new > /tmp/out 2>&1; grep -q "has copies made with this key" /tmp/out && paritas mirror versions "my films" | diff - /tmp/were && v=$(version) && paritas mirror restore $v --into media > /tmp/out 2>&1; restored; list "$s" | sort > /tmp/here; list "/mnt/user/media/Restored $v" | sort | diff /tmp/here - || { cat /tmp/out /tmp/were; paritas mirror show; paritas mirror receive show; false; }'
check "the lost one is let in no more" on ". /boot/config/mirror.sh; r $own '$own_pass' snapshots 2>&1 | grep -q 401"
on 'paritas mirror forget "$(paritas mirror show | sed -n "s/^server .*  //p" | head -1)" > /dev/null; paritas mirror receive end "New one" --delete --yes > /dev/null; rm -r /mnt/user/media/Restored*; paritas share remove "my films" --delete-files > /dev/null 2>&1; true'
on 'paritas mirror receive off > /dev/null; ! systemctl is-active -q paritas-mirror-receiving; paritas share remove safe > /dev/null 2>&1; true'
echo "== an array without a parity disk"
on 'paritas docker disable > /dev/null 2>&1; paritas cache remove --force > /dev/null 2>&1; true'
by=/dev/disk/by-id/usb-QEMU_QEMU_HARDDISK_DISK
on "paritas stop > /dev/null && for d in 1 2 3 4 5; do dd if=/dev/zero of=\$(readlink -f ${by}\$d-0:0) bs=1M count=40 conv=fsync status=none; blkdiscard -f \$(readlink -f ${by}\$d-0:0) 2> /dev/null || dd if=/dev/zero of=\$(readlink -f ${by}\$d-0:0) bs=1M status=none; partprobe \$(readlink -f ${by}\$d-0:0) 2> /dev/null; done; true"
new="\"parity\":[],\"data\":[\"${by}1-0:0\",\"${by}2-0:0\"],\"erase\":true"
check "it is not made unasked" eval "webpost /api/create '{$new}' | grep -q 'no parity disk is chosen'"
check "agreed to, it is made" eval "webpost /api/create '{$new,\"unprotected\":true}' | grep -q 'nothing protects it'"
served || fail "the array without parity is not served"
check "and said to be unprotected" on 'paritas status | grep -q "^health  *Unprotected: there is no parity disk"'
check "it takes files" on 'paritas format disk1 --yes > /dev/null && paritas format disk2 --yes > /dev/null && paritas share set alone > /dev/null && for i in 1 2 3 4; do head -c 9M /dev/urandom > /mnt/disk$((i % 2 + 1))/alone/$i; done; sync; cd /mnt/user/alone && sha256sum * > /boot/config/alone.sum && sync && test $(wc -l < /boot/config/alone.sum) = 4'
check "there is nothing to check" on '! paritas check 2> /tmp/out && grep -q "no parity disk" /tmp/out'
check "a share of it is sent to another server" on '. /boot/config/mirror.sh; paritas share set safe --cache no --disks 1 > /dev/null; for i in $(seq 1 30); do mountpoint -q /mnt/user/safe && break; sleep 1; done; paritas mirror receive on --share safe > /dev/null && paritas mirror receive invite Own 2> /dev/null > /run/ann/own && paritas mirror accept < /run/ann/own > /tmp/out 2>&1 && n=$(runs) && paritas mirror send alone --at 23:59 --now > /dev/null; ran $n > /tmp/out; grep -q "last sent: 4 files" /tmp/out || { cat /tmp/out; paritas mirror show; false; }'
sums='for i in $(seq 1 60); do mountpoint -q /mnt/user/alone && cd /mnt/user/alone && sha256sum -c --quiet /boot/config/alone.sum > /tmp/sums 2>&1 && exit 0; cd /; sleep 2; done; cat /tmp/sums; paritas status; paritas notify list | head -12; exit 1'
told=$(on 'paritas notify list | grep -ci parity' || true)
pull 2
check "a disk is pulled out: its files are away, those of the other are not" on 'for i in $(seq 1 60); do paritas status | grep -q "disk 2 .*missing" && break; sleep 1; done; paritas status | grep -q "^health  *Disk 2 is missing" && ! dd if=/dev/zero of=/mnt/disk2/alone/no bs=4K count=1 conv=fsync 2> /dev/null && for i in $(seq 1 20); do head -c 1M /dev/urandom > /mnt/user/alone/meanwhile$i && test -s /mnt/disk1/alone/meanwhile$i && break; echo "one more file went to the disk that is gone"; sleep 1; done; test -s /mnt/disk1/alone/meanwhile$i && { rm -f /mnt/user/alone/meanwhile*; true; } || { paritas status; ls -la /mnt/disk1/alone /mnt/disk2/alone; paritas spin-up; journalctl -b -u paritas --no-pager -o cat | tail -15; false; }'
check "and the share is not sent as if they had been deleted" on '. /boot/config/mirror.sh; n=$(runs); paritas mirror send alone --now > /dev/null; ran $n > /tmp/out; grep -q "last failed: .*disk 2.*files would be missing" /tmp/out && test $(paritas mirror versions alone | wc -l) = 1 || { cat /tmp/out; paritas mirror versions alone; false; }'
plug 2
# Its filesystem is mounted anew, as what it was given last may be lost: until then, writes fail.
check "plugged in again, its filesystem is mounted anew" on 'for i in $(seq 1 60); do journalctl -b -u paritas | grep -q "Disk 2 is back, and mounted anew" && exit 0; sleep 1; done; journalctl -u paritas -n 25 --no-pager; exit 1'
check "it is used again, with its files" on "$sums"
# The copies are on disk 1, so disk 2 has the most room: it was chosen for new files while it was away once.
check "and takes new files again, as it has the most room" on 'for i in $(seq 1 15); do echo x > /mnt/user/alone/onto && test -e /mnt/disk2/alone/onto && break; rm -f /mnt/user/alone/onto; sleep 1; done; test -e /mnt/disk2/alone/onto && rm /mnt/user/alone/onto || { df /mnt/disk1 /mnt/disk2; grep share: /proc/mounts; ls -l /mnt/disk*/alone; false; }'
check "and is written to" on 'echo x > /mnt/disk2/alone/again && sync /mnt/disk2/alone/again && rm /mnt/disk2/alone/again && paritas status | grep -q "^health  *Unprotected: there is no parity disk" || { date +%T.%N; journalctl -u paritas -n 25 --no-pager -o short-precise; dmesg | tail -20; grep disk2 /proc/mounts; paritas status; false; }'
check "and nothing was said to be protected, or made from parity" on "paritas notify list | grep -i parity | head -5; test \$(paritas notify list | grep -i parity | grep -vc 'has no parity disk') -le $told"
on 'systemd-run -q --unit=shell --property=WorkingDirectory=/mnt/disk2 sleep 900'
pull 2
check "with a shell in its folder too, the array is stopped soon, or says what is in the way" on 'for i in $(seq 1 60); do paritas status | grep -q "disk 2 .*missing" && break; sleep 1; done; a=$(date +%s); timeout 60 paritas stop > /tmp/out 2>&1; r=$?; b=$(($(date +%s) - a)); echo "exit $r after $b s: $(tail -2 /tmp/out)"; systemctl stop shell; test $b -le 40 && { test $r = 0 || grep -q "in use" /tmp/out; } || { paritas status; false; }'
check "stopped without it, the array waits for it" on 'for i in $(seq 1 60); do paritas status | grep -q "disk 2 .*missing" && break; sleep 1; done; paritas stop > /dev/null; ! paritas start 2> /tmp/out && grep -q "there is no parity disk to stand in for it" /tmp/out || { cat /tmp/out; false; }'
plug 2
check "and starts with it there again" on 'for i in $(seq 1 30); do paritas start > /dev/null 2>&1 && break; sleep 1; done; '"$sums"
# (In the background: a connection cut by the crash may never end.)
check "after a crash it starts by itself, with its files" eval "on '(sleep 1; echo b > /proc/sysrq-trigger) > /dev/null 2>&1 < /dev/null &'; sleep 6; served && on 'for i in \$(seq 1 30); do mountpoint -q /mnt/user/alone && break; sleep 1; done; cd /mnt/user/alone && sha256sum -c --quiet /boot/config/alone.sum'"
weblogin; csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
check "a data disk is added, and is in use at once" eval "on 'paritas stop > /dev/null'; webpost /api/add '{\"disk\":\"${by}3-0:0\",\"erase\":true}' | grep -q 'nothing protects it until a parity disk is added' && served && on 'paritas status | grep -q \"disk 3 .*active\"'"
check "a share with files on a disk with ext4 is sent too, without a snapshot" on '. /boot/config/mirror.sh; paritas format disk3 --yes --filesystem ext4 > /dev/null; mkdir -p /mnt/disk3/alone && echo ext4 > /mnt/disk3/alone/on-ext4; for i in $(seq 1 30); do test -e /mnt/user/alone/on-ext4 && test -d "/mnt/user/safe/Mirror Backups" && break; sleep 1; done; n=$(runs); paritas mirror send alone --now > /dev/null; ran $n > /tmp/out; grep -q "last sent: [56] files" /tmp/out && ! ls -d /mnt/disk*/.snapshots/alone/* 2> /dev/null || { cat /tmp/out; ls -l /mnt/user/alone; false; }'
on 'paritas mirror forget "$(paritas mirror show | sed -n "s/^server .*  //p" | head -1)" > /dev/null; paritas mirror receive end Own --delete --yes > /dev/null; paritas mirror receive off > /dev/null; paritas share remove safe --delete-files > /dev/null 2>&1; true'
check "disks that come up one after another, by a limit that is always passed" on 'paritas spin-up --at-once 1 --limit 1 > /dev/null; paritas spin-up; a=$(date +%s); paritas stop > /dev/null; paritas start > /dev/null; for i in $(seq 1 60); do mountpoint -q /mnt/user/alone && break; sleep 1; done; b=$(($(date +%s) - a)); echo "stopped and started in $b s"; test $b -le 60'
check "a parity disk is added" eval "on 'paritas stop > /dev/null'; webpost /api/add '{\"disk\":\"${by}5-0:0\",\"erase\":true,\"parity\":true}' | grep -q 'added as parity P' && served"
check "it is computed, and protects them" on 'for i in $(seq 1 120); do paritas status | grep -q "^health  *Protected: can survive 1 more" && exit 0; sleep 2; done; paritas status; exit 1'
check "and parity is right" on 'paritas check > /dev/null; for i in $(seq 1 60); do paritas status | grep -q "^check  *last finished .*: 0 mismatched" && exit 0; sleep 2; done; paritas status; exit 1'
on 'paritas spin-up --at-once all --limit none > /dev/null; paritas spin-up | head -3'
# more_parity SERIAL NAME N: that disk becomes parity NAME, and N disks may fail
# then.
more_parity() {
  local new=$(on 'readlink -f "$(ls /dev/disk/by-id/*'"$1"'* | grep -v part | head -1)"')
  webpost /api/add "{\"disk\":\"$new\",\"erase\":true,\"parity\":true}" | grep -q "added as parity $2" || return 1
  served && on 'for i in $(seq 1 150); do paritas status | grep -q "^health  *Protected: can survive '$3' more" && exit 0; sleep 2; done; paritas status; exit 1'
}
check "a second parity disk is added" more_parity DISK4 Q 2
check "and a third" more_parity HARDDISK_*-7-0:0 3 3
check "three disks are gone at once, two of them with files: every file is there" on 'for i in $(seq 1 30); do mountpoint -q /mnt/user/alone && break; sleep 1; done; cd /mnt/user/alone && sha256sum * > /run/alone.sum && test $(wc -l < /run/alone.sum) -ge 4 && sync && for m in "disk 1" "disk 2" "parity P"; do d=$(paritas status | sed -n "s/^ *$m .*\/dev\/\(sd[a-z]*\) .*/\1/p" | head -1); test -n "$d" && echo 1 > /sys/block/$d/device/delete || exit 1; done; echo 3 > /proc/sys/vm/drop_caches; sha256sum -c --quiet /run/alone.sum && for i in $(seq 1 30); do paritas status | grep -q "^health  *Unprotected" && exit 0; sleep 1; done; paritas status; journalctl -u paritas -n 40 --no-pager -o short-precise; dmesg | tail -25; exit 1'
shutdown
}

# Power cuts just after systems on the stick were renamed: one of the two always starts, by itself.
part_torn() {
boot
served || fail "the array is not served"
on 'cat > /root/release.zip' < "$zip"
# Runs COMMAND, and cuts the power SECONDS after it; then something has to start, and be whole.
torn() { # SECONDS COMMAND
  local id was
  # If nothing starts any more, no later one can say anything.
  [ ! -e $work/nothing ] || { echo "nothing starts since an earlier one"; return 1; }
  was=$(on 'cat /proc/sys/kernel/random/boot_id')
  on "$2 > /tmp/did 2>&1 || { cat /tmp/did; exit 1; }" || return 1
  on "ls -d /boot/paritas*; (sleep $1; echo b > /proc/sysrq-trigger) > /dev/null 2>&1 < /dev/null &" || true
  for i in $(seq 1 80); do
    id=$(CONNECT=5 on 'cat /proc/sys/kernel/random/boot_id' 2> /dev/null) || id=
    [ -n "$id" ] && [ "$id" != "$was" ] && break
    sleep 3
  done
  [ -n "$id" ] && [ "$id" != "$was" ] || { echo "nothing started after $1 s"; touch $work/nothing; tail -20 $work/serial.log; return 1; }
  served || { echo "the array is not served after $1 s"; return 1; }
  # What a start still has to put in place is done soon after it.
  on 'for i in $(seq 1 30); do [ -d /boot/paritas ] && [ ! -d /boot/paritas.new ] && break; sleep 1; done; grep -o "live-media-path=[^ ]*" /proc/cmdline; cd /boot && ls -d paritas*; sha256sum --quiet -c paritas/SHA256SUMS && { [ ! -d paritas.previous ] || sed "s#  paritas/#  paritas.previous/#" paritas.previous/SHA256SUMS | sha256sum --quiet -c -; } && ! ls /boot/FSCK* 2> /dev/null'
}
upto3() { echo "$((RANDOM % 3)).$((RANDOM % 10))"; }
check "an update, and the power is cut 1 s after it" torn 1 'paritas system update install --file /root/release.zip'
on 'cat > /root/release.zip' < "$zip"
for k in 1 2 3 4; do
  s=$(upto3)
  check "an update, and the power is cut $s s after it" torn $s 'paritas system update install --file /root/release.zip'
  on 'cat > /root/release.zip' < "$zip"
done
check "back to the previous one, and the power is cut 1 s after it" torn 1 'paritas system update rollback'
for k in 1 2 3; do
  s=$(upto3)
  check "back to the previous one, and the power is cut $s s after it" torn $s 'paritas system update rollback'
done
# The first start of a new system notes that it started, and puts folders in their place.
for k in 1 2 3; do
  s=$(upto3)
  on 'cat > /root/release.zip' < "$zip"
  check "a new one is installed" on 'paritas system update install --file /root/release.zip > /dev/null 2>&1 && sync'
  shutdown
  boot
  check "the power is cut $s s after its first start" torn $s true
done
check "in the end the new one has its place, and is no try any more" on 'grep -q "live-media-path=/paritas " /proc/cmdline && ! grep -q "^paritas_trial" /boot/EFI/paritas/grubenv && paritas system update | grep -q "kept on the stick to start instead"'
shutdown
}

# Power cuts while settings are written.
part_cuts() {
boot
served || fail "the array is not served"
echo "== settings that a power cut left empty"
# Each has a copy beside it. As the repair of the stick's filesystem leaves them, all at once.
on 'paritas system set --time-servers "192.0.2.1" > /dev/null; paritas share set cutter --smb public > /dev/null; paritas docker disable > /dev/null 2>&1; cd /boot/config; test -f users/shadow.tmp && test -f paritas/shares.json.tmp && test -f paritas/web-password.tmp && test -f hostname.tmp || ls -R /boot/config
  find paritas users network hostname timezone timeservers ssh state/machine-id -type f ! -name "*.tmp" | sort | tr "\n" "\0" | xargs -0 sha256sum > /root/kept.sum; sync' || true
on 'cat /root/kept.sum' > $work/kept.sum
shutdown
in_stick() { local how=$1; shift; "$how" -i $work/stick.img@@1M "$@"; }
# The repair looks at a stick that was not unmounted, which is noted there.
not_unmounted() { printf '\001' | dd of=$work/stick.img bs=1 seek=$((1048576 + 65)) conv=notrunc status=none; }
: > $work/empty
in_stick mdir -/ -b ::/config 2> /dev/null | tr -d '\r' | grep '\.tmp$' | sed 's/\.tmp$//' > $work/copied
n=0
while IFS= read -r f; do in_stick mcopy -o $work/empty "$f" < /dev/null && n=$((n + 1)); done < $work/copied
echo "$n files emptied"
# One that was removed on purpose is not to come back from its copy.
in_stick mdel ::/config/timeservers
in_stick mcopy -o $work/empty ::/config/ssh/ssh_host_rsa_key
not_unmounted
boot
served || fail "the array is not served with settings from their copies"
check "every one of them is taken from its copy, and said so" on "test $n -ge 12 && test \$(journalctl -b -u paritas-flash | grep -c 'was cut by the power cut') -ge \$(($n - 1)) && cat > /tmp/kept.sum << 'END'
$(grep -v ' timeservers$\|ssh_host_rsa' $work/kept.sum)
END
cd /boot/config && sha256sum -c --quiet /tmp/kept.sum || { journalctl -b -u paritas-flash; false; }"
check "shares, users, passwords, name and time zone are as they were" eval "on 'paritas share list | grep -q \"^cutter\" && paritas share list | grep -q \"^media\" && id tuser > /dev/null && test \"\$(hostname)\" = tower && test \"\$(readlink /etc/localtime)\" = /usr/share/zoneinfo/Europe/London' && smbclient -p $smb_port -U 'tuser%user pass' -L //127.0.0.1 > $work/smb.out 2>&1 && grep -q cutter $work/smb.out && weblogin"
check "what was removed stays away, and an SSH key that was cut is made anew" on '! test -e /boot/config/timeservers && ssh-keygen -y -f /etc/ssh/ssh_host_rsa_key > /dev/null && test -s /boot/config/ssh/ssh_host_rsa_key && sshd -t'
on ': > /boot/config/paritas/transfer-key.pub; cp /boot/config/hostname /root/; : > /boot/config/hostname; sync'
shutdown
boot
check "after a clean stop, what someone emptied stays empty" on 'test -f /boot/config/hostname && ! test -s /boot/config/hostname; r=$?; hostname tower; paritas system set --hostname tower > /dev/null; exit $r'
# What an earlier release kept has no copy: then it is the backup on the array.
on 'paritas share set older --smb public > /dev/null; paritas system backup > /dev/null; sync'
shutdown
in_stick mdel ::/config/paritas/shares.json.tmp ::/config/paritas/web-password.tmp
for f in shares.json web-password; do in_stick mcopy -o $work/empty ::/config/paritas/$f; done
not_unmounted
boot
check "without a copy, they are taken from the backup on the array, which is told" eval "served && on 'for i in \$(seq 1 20); do mountpoint -q /mnt/user/media && mountpoint -q /mnt/user/older && break; sleep 1; done; paritas share list | grep -q \"^older\" && mountpoint -q /mnt/user/media && paritas notify list | grep -q \"A setting was lost, and is back\"' && weblogin"
echo "== a setting that a power cut left in part"
# The file is longer than a cluster, and only its first cluster is there: as the repair finds it.
cat > $work/cutfat.py <<'END'
import struct, sys
f = open(sys.argv[1], "r+b"); base = 1048576
f.seek(base); b = f.read(512)
bps, spc, res, nf = struct.unpack("<HBHB", b[11:17]); spf = struct.unpack("<I", b[36:40])[0]; root = struct.unpack("<I", b[44:48])[0]
data = base + (res + nf * spf) * bps; size = spc * bps
def fat(c): f.seek(base + res * bps + 4 * c); return struct.unpack("<I", f.read(4))[0] & 0x0FFFFFFF
def chain(c):
    while 2 <= c < 0x0FFFFFF8: yield c; c = fat(c)
def entries(c):
    raw = b"".join((f.seek(data + (k - 2) * size), f.read(size))[1] for k in chain(c)); long = ""
    for i in range(0, len(raw), 32):
        e = raw[i:i + 32]
        if e[0] == 0: return
        if e[0] == 0xE5: long = ""; continue
        if e[11] == 15:
            long = (e[1:11] + e[14:26] + e[28:32]).decode("utf-16-le").split("\0")[0].rstrip("\uffff") + long; continue
        short = e[:8].decode("latin-1").strip() + ("." + e[8:11].decode("latin-1").strip() if e[8:11].strip() else "")
        yield (long or short), struct.unpack("<H", e[20:22])[0] << 16 | struct.unpack("<H", e[26:28])[0], struct.unpack("<I", e[28:32])[0], bool(long)
        long = ""
c = root
for part in sys.argv[2].split("/"):
    name, c, length, long = next(x for x in entries(c) if x[0].lower() == part.lower())
    print(name, "with a long name" if long else "short name only")
assert length > size, (length, size)
for n in range(nf): f.seek(base + (res + n * spf) * bps + 4 * c); f.write(struct.pack("<I", 0x0FFFFFFF))
print(length, "bytes, of which", size, "are left")
END
for name in config CONFIG; do
  on 'for i in $(seq 1 45); do paritas share set '"$name"'-long-name-of-a-share-$i --smb public > /dev/null || exit 1; done; sync; cat /boot/config/paritas/shares.json | sha256sum | cut -c1-64' > $work/long.sum
  shutdown
  # Its name in capitals only, as another computer writes it.
  if [ $name = CONFIG ]; then in_stick mren ::/config ::/PARCONF && in_stick mren ::/PARCONF ::/CONFIG; fi
  python3 $work/cutfat.py $work/stick.img config/paritas/shares.json
  not_unmounted
  boot
  served || fail "the array is not served with a list of shares that was cut"
  check "a list of shares cut in its middle is taken from its copy (the folder is $name)" on 'test "$(sha256sum < /boot/config/paritas/shares.json | cut -c1-64)" = '"$(tail -1 $work/long.sum)"' && journalctl -b -u paritas-flash | grep -i "config/paritas/shares.json was cut" && paritas share list | grep -c "long-name" || { journalctl -b -u paritas-flash; ls -la /boot /boot/config/paritas; false; }'
done
on 'for s in $(paritas share list | grep -o "^[A-Za-z]*-long-name-of-a-share-[0-9]*"); do paritas share remove $s --delete-files > /dev/null; done; paritas docker enable > /dev/null; sync'
echo "== the power is cut just after settings were changed"
lost= cut=0
for n in 1 2 3 4 5 6 7 8 9 10; do
  mounted || true
  on "paritas share set cut$n --smb public > /dev/null && echo 'user pass' | paritas user add cutter$n --stdin > /dev/null && echo 'cut pass $n' | paritas web-password --stdin > /dev/null && paritas system set --timezone Etc/GMT-$n > /dev/null" || lost="$lost $n:not-set"
  # A certificate, a stack and two-step login too, each time in another order.
  ( cd $work && openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -subj "/CN=cut$n.test" -addext "subjectAltName=DNS:cut$n.test" -days 30 -keyout cut.key -out cut.crt 2> /dev/null; cat cut.crt cut.key > cut.pem )
  on 'cat > /tmp/cut.pem' < $work/cut.pem
  web /api/login -c $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d "{\"password\":\"cut pass $n\"}" > $work/login.json; csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
  two() { post2 /api/two-step/new '{}' > $work/two.json; secret=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["secret"])' $work/two.json); post2 /api/two-step/on "{\"password\":\"cut pass $n\",\"secret\":\"$secret\",\"code\":\"$(code $secret)\"}" | grep -q '"codes"' || lost="$lost $n:two-step-not-set"; }
  stack() { printf 'services: {a: {image: "paritas-test:1", command: "true # %s"}}\n' "cut$n" | on 'cat > /tmp/cut.yaml; for i in $(seq 1 60); do paritas compose set cut - < /tmp/cut.yaml > /tmp/stack 2>&1 && exit; grep -q "is busy" /tmp/stack || break; sleep 1; done; cat /tmp/stack; false' || lost="$lost $n:stack-not-set"; }
  cert() { on 'paritas certificate set /tmp/cut.pem > /dev/null' || lost="$lost $n:certificate-not-set"; }
  case $((n % 3)) in 0) two; stack; cert ;; 1) stack; cert; two ;; 2) cert; two; stack ;; esac
  on "(sleep $(((n - 1) / 4)).$((n * 3 % 10)); echo b > /proc/sysrq-trigger) > /dev/null 2>&1 < /dev/null &" || true
  sleep 8
  served || { lost="$lost $n:not-served"; on 'journalctl -b -u paritas -u paritas-flash --no-pager | tail -40'; break; }
  on "for i in 1 2 3 4 5 6 7 8 9 10; do paritas share list 2> /dev/null | grep -q '^media' && break; sleep 1; done; for i in \$(seq 1 $n); do paritas share list | grep -qx \"cut\$i\" && id cutter\$i > /dev/null || { echo \"cut\$i is not there\"; paritas share list; cat /boot/config/users/passwd; exit 1; }; done; grep -qx Etc/GMT-$n /boot/config/timezone" || lost="$lost $n"
  on "grep -q 'cut$n\"' /boot/config/paritas/compose/cut/compose.yaml" || lost="$lost $n:stack"
  on "paritas certificate show | grep -q cut$n.test" || lost="$lost $n:certificate"
  web /api/login -c $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d "{\"password\":\"cut pass $n\"}" | grep -q code_needed || lost="$lost $n:two-step"
  on 'paritas web-password --two-step-off > /dev/null'
  web /api/login -c $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d "{\"password\":\"cut pass $n\"}" | grep -q csrf || lost="$lost $n:password"
  cut=$((cut + $(on 'journalctl -b -u paritas-flash | grep "was cut" >&2; journalctl -b -u paritas-flash | grep -c "was cut"' || true)))
done
echo "files taken from their copies in ten cuts: $cut; lost:${lost:- nothing}"
check "ten times: no share, user, password, second step, stack, certificate or setting is lost" test -z "$lost" || true
[ -z "$lost" ] || echo "lost:$lost"
echo "== the power is cut as files are moved"
for n in 1 2 3; do
  mounted || true
  on 'paritas share set moving --cache yes > /dev/null; for i in $(seq 1 20); do mountpoint -q /mnt/user/moving && break; sleep 1; done; cd /mnt/user/moving; for i in $(seq 1 30); do head -c 7M /dev/urandom > '$n'-$i; done; mkdir -p d; mkdir -p /mnt/cache/moving/d; ln /mnt/cache/moving/'$n'-1 /mnt/cache/moving/d/'$n'-link; sha256sum '$n'-* d/'$n'-link >> /boot/config/moving.sums; sync'
  power_cut 1 'paritas cache mover start' || true
  mounted || true
  echo "in two places: $(on 'cd /mnt; for p in cache disk1 disk2 disk3; do (cd $p/moving 2> /dev/null && find . -type f); done | sort | uniq -d | wc -l')"
  on 'for k in 1 2; do paritas cache mover start > /dev/null; sleep 2; for i in $(seq 1 60); do ls /mnt/cache/moving/*-* > /dev/null 2>&1 || break; sleep 1; done; done; paritas cache show | grep "left" || true'
done
check "each file is in one place in the end, and right" on 'cd /mnt; n=$(for p in cache disk1 disk2 disk3; do (cd $p/moving 2> /dev/null && find . -type f); done | sort | uniq -d | wc -l); echo "$n in two places"; ls cache/moving | head -3; test $n = 0 && ! find cache/moving -type f 2> /dev/null | grep . && cd /mnt/user/moving && sha256sum -c --quiet /boot/config/moving.sums && test "$(find . -type f | wc -l)" = 93 && test "$(stat -c %h /mnt/disk?/moving/d/*-link | sort -u)" = 2; r=$?; rm /boot/config/moving.sums; exit $r'
shutdown
}

# The server dies, and the next one goes on with its devices.
part_crash() {
boot
mounted || fail "the array is not served"
echo "== the server crashes"
on 'paritas share set crashes --cache no > /dev/null; for i in $(seq 1 20); do mountpoint -q /mnt/user/crashes && break; sleep 1; done
  cat > /tmp/write.sh << "END"
i=0; while ! [ -e /tmp/stop ]; do i=$((i + 1)); f=/mnt/user/crashes/$((i % 20)); head -c 1M /dev/urandom > /tmp/one; { dd if=/tmp/one of=$f.new bs=1M conv=fsync status=none && mv $f.new $f && cmp /tmp/one $f; } || echo "failed: $f"; done; echo "$i written"
END
  rm -f /tmp/stop; systemd-run -q --unit=writer --property=StandardOutput=file:/tmp/written --property=StandardError=file:/tmp/written bash /tmp/write.sh'
crashed='sleep 3; p=$(systemctl show -P MainPID paritas); kill -9 $p; for i in $(seq 1 300); do q=$(systemctl show -P MainPID paritas); [ "$q" != 0 ] && [ "$q" != "$p" ] && journalctl _PID=$q -o cat --no-pager | grep -q "went on with the devices of the server that died" && exit 0; sleep .1; done; journalctl -u paritas -n 40 --no-pager; exit 1'
check "the next server goes on with its devices" on "$crashed"
check "again" on "$crashed"
# As its blkid did: the read waits for the next server, which must not wait for its end.
on 'setsid bash -c "echo \$\$ > /sys/fs/cgroup/system.slice/paritas.service/cgroup.procs; while :; do dd if=/dev/ublkb0 of=/dev/null bs=1M count=500 iflag=direct; done" > /dev/null 2>&1 < /dev/null &
  sleep 1; grep -q . /sys/fs/cgroup/system.slice/paritas.service/cgroup.procs'
check "and once more, while a program it started reads one of its devices" on "$crashed"
check "which is ended" on 'for i in $(seq 1 20); do pgrep -f "[i]f=/dev/ublkb0" > /dev/null || exit 0; sleep 0.5; done; pgrep -af "[i]f=/dev/ublkb0"; cat /sys/fs/cgroup/system.slice/paritas.service/cgroup.procs; exit 1'
check "what wrote files only waited" on 'touch /tmp/stop; for i in $(seq 1 60); do systemctl is-active -q writer || break; sleep 1; done; cat /tmp/written; grep -q " written" /tmp/written && ! grep -v " written" /tmp/written | grep -q .'
check "nothing was unmounted" on '! dmesg | grep -qE "ublkb[0-9]*\): (Unmounting|Block device removal)" && test $(find /mnt/disk*/crashes -type f | wc -l) -gt 2'
check "parity agrees" on 'paritas check > /dev/null; for i in $(seq 1 120); do paritas status | grep -q "^check  *last finished .*: 0 mismatched" && exit 0; sleep 2; done; paritas status; exit 1'
# Devices the next server cannot take over, while a container has files open on them. (Docker does not make
# sure that what it notes of a container is on the disk: of one made seconds before, it may not know that it ran.)
check "a container writes to a share, with a file open" on 'for i in $(seq 1 60); do docker inspect -f "{{.State.Running}}" sleeper-sleeper-1 2> /dev/null | grep -q true && break; sleep 1; done
  docker run -d --restart unless-stopped --name holder -v /mnt/disk1/crashes:/m --entrypoint /usr/bin/bash $(docker inspect -f "{{.Image}}" sleeper-sleeper-1) -c "trap : TERM; exec 3>> /m/held; while :; do echo x >&3; sleep 0.1; done" > /dev/null && sleep 3 && test -s /mnt/disk1/crashes/held && sync'
check "devices that are not taken over are removed, and it is started again" on 'sed -i "s/\"block_size\": *[0-9]*/\"block_size\": 1/" /run/paritas/devices.json && grep -q "\"block_size\": *1\b" /run/paritas/devices.json || exit 1; p=$(systemctl show -P MainPID paritas); kill -9 $p
  for i in $(seq 1 90); do q=$(systemctl show -P MainPID paritas); [ "$q" != 0 ] && [ "$q" != "$p" ] && timeout 5 paritas status 2> /dev/null | grep -q "served by process $q" && mountpoint -q /mnt/user/crashes && docker ps --format "{{.Names}}" 2> /dev/null | grep -q holder && break; sleep 1; done
  journalctl _PID=$q -o cat --no-pager | grep -q "are not taken over" && a=$(stat -c %s /mnt/disk1/crashes/held) && sleep 2 && test $(stat -c %s /mnt/disk1/crashes/held) -gt $a || { cat /run/paritas/devices.json; journalctl -u paritas -n 40 --no-pager; docker ps -a; false; }; r=$?; docker rm -f holder > /dev/null; exit $r'
# One that crashes each time is given up: nothing waits for it then, nor writes to memory.
check "a server that cannot be kept up is given up, its devices with it" on 'mkdir -p /run/systemd/system/paritas.service.d; printf "[Unit]\nStartLimitBurst=2\n" > /run/systemd/system/paritas.service.d/test.conf; systemctl daemon-reload; systemctl reset-failed paritas
  for k in 1 2 3 4; do p=$(systemctl show -P MainPID paritas); [ "$p" = 0 ] || kill -9 $p; for i in $(seq 1 50); do q=$(systemctl show -P MainPID paritas); { [ "$q" != 0 ] && [ "$q" != "$p" ]; } || systemctl is-failed -q paritas && break; sleep .1; done; sleep 2; done
  for i in $(seq 1 20); do ls /sys/block | grep -q ublkb || break; sleep 1; done; systemctl is-failed paritas; ls /sys/block | grep ublkb; mount | grep mergerfs; systemctl is-failed -q paritas && ! ls /sys/block | grep -q ublkb && ! mount | grep -q mergerfs'
check "started again, all is there" on 'rm /run/systemd/system/paritas.service.d/test.conf; systemctl daemon-reload; systemctl reset-failed paritas; systemctl start paritas; for i in $(seq 1 60); do mountpoint -q /mnt/user/crashes && break; sleep 1; done; sleep 2; test $(ls /mnt/user/crashes | wc -l) -gt 2 || { journalctl -u paritas -n 25 --no-pager -o cat; paritas status | head -20; false; }'
on 'cd /mnt/user/crashes && sha256sum * > /root/sums; cp /root/sums /boot/config/sums; sync'
check "killed just before the machine is turned off, it goes off all the same" killed_off 60
boot
check "with what was written there, and the array is served again" eval "mounted && on 'cd /mnt/user/crashes && sha256sum -c --quiet /boot/config/sums; r=\$?; rm /boot/config/sums; paritas notify list | grep -m1 \"not stopped cleanly\"; exit \$r'"
shutdown
}

# Another drive becomes a copy of the stick, and the server starts from it.
part_newstick() {
echo "== a new boot drive, made by the server itself"
truncate -s 8G $work/new.img; more=(-device virtio-scsi-pci,id=new,addr=0x12 -drive if=none,id=newstick,format=raw,discard=unmap,file=$work/new.img -device scsi-hd,bus=new.0,drive=newstick,serial=NEWSTICK)
boot
mounted || fail "the array is not served"
new='d=$(readlink -f /dev/disk/by-id/*NEWSTICK); '
check "it does not become one unasked, nor does a disk of the array" on "$new"'! paritas system copy-stick $d 2> /tmp/a && grep -q -- "--confirm" /tmp/a && ! paritas system copy-stick $d --confirm yes 2> /tmp/a && grep -q "to confirm" /tmp/a && m=$(paritas scan | sed -n "s/ *array.*disk 1 .*//p" | head -1) && ! paritas system copy-stick $m --confirm $m 2> /tmp/a && cat /tmp/a && grep -q "not an unassigned disk" /tmp/a'
check "its settings are of now" on 'paritas share set onboth > /dev/null; paritas system set --hostname newtower > /dev/null; test "$(cat /etc/hostname)" = newtower'
check "it is copied while the server runs" on "$new"'paritas system copy-stick $d --confirm $d && for i in $(seq 1 200); do s=$(paritas system stick | grep "^copy "); echo "$s" | grep -q "ready to start from" && break; echo "$s" | grep -q "not made" && break; sleep 2; done; echo "$s"; echo "$s" | grep -q "ready to start from" && paritas notify list | grep -q "new boot drive is ready" && ! mount | grep -q new-boot-drive'
check "every file is on it, for root only" on "$new"'mkdir -p /tmp/new && mount -o ro ${d}1 /tmp/new && diff -r /boot/paritas /tmp/new/paritas && diff -r /boot/EFI /tmp/new/EFI && test "$(blkid -o value -s LABEL ${d}1)" = PARITAS; r=$?; umount /tmp/new; exit $r'
shutdown
mv $work/new.img $work/stick.img; more=()
boot
mounted || fail "the array is not served from the new drive"
check "the server starts from it, with every setting" on 'test "$(hostname)" = newtower && paritas share list | grep -q "^onboth" && test "$(cat /mnt/user/media/file.txt)" = kept && test $(($(findmnt -bno SIZE /boot) >> 30)) -ge 7'
check "and keeps new ones on it" on 'paritas system set --hostname tower > /dev/null && grep -qx tower /boot/config/hostname'
shutdown
}

# Shares of other computers, mounted here. The other computer is this one too: its own Samba, which is
# stopped, or hears nothing any more, when that is wanted.
part_remotes() {
boot
mounted || fail "the array is not served"
weblogin
csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
echo "== shares of other computers"
on 'cat > /boot/config/remotes.sh' <<'END'
odd=$(printf 'a b,c"d\047e')
remote() { paritas remote-share set "$@" 2>&1; }
# How one is, in the list.
is() { paritas remote-share | grep -A3 "^$1\$" | grep -q "$2"; }
all() { for i in $(seq 1 ${1:-90}); do [ "$(paritas remote-share | grep -c ": connected")" = 3 ] && { echo "after $i s"; return 0; }; sleep 1; done; paritas remote-share; return 1; }
# The other computer swallows every packet, as one that lost its power.
dead() { for w in --dport --sport; do iptables -I INPUT 1 -p tcp $w 445 -j DROP; done; }
alive() { for w in --dport --sport; do iptables -D INPUT -p tcp $w 445 -j DROP; done; }
# In how many seconds a command ends, whatever it says.
within() { local a=$(date +%s) most=$1; shift; timeout 300 "$@" > /tmp/within 2>&1; a=$(($(date +%s) - a)); echo "$*: $a s"; [ $a -le $most ] || { head -5 /tmp/within; false; }; }
END
on '. /boot/config/remotes.sh; echo "$odd" | paritas user add odd --stdin > /dev/null; paritas share set private --smb private --smb-write odd,tuser > /dev/null; sleep 2; systemd-run -q --unit=watcher sh -c "while :; do ps axwwo args; ls -l /run/paritas; sleep 0.02; done > /run/watched 2>&1"'
check "one is mounted as a guest, one for a user" on '. /boot/config/remotes.sh; remote pub --from //127.0.0.1/media | grep -q "is at /mnt/remotes/pub" && echo "user pass" | remote "Old NAS" --from "\\\\127.0.0.1\\private" --user tuser --stdin | grep -q "is at /mnt/remotes/Old NAS" && ls /mnt/remotes/pub/file.txt && echo a > /mnt/remotes/pub/twice && echo b >> /mnt/remotes/pub/twice && test "$(xargs < /mnt/remotes/pub/twice)" = "a b" && rm /mnt/remotes/pub/twice && is "Old NAS" ": connected, .* free of"'
check "a password with a space, a comma and quotes" on '. /boot/config/remotes.sh; echo "$odd" | remote odd --from //127.0.0.1/private --user odd --stdin | grep -q "is at /mnt/remotes/odd" && echo mine > /mnt/remotes/odd/f1 && test "$(cat /mnt/user/private/f1)$(stat -c %U /mnt/user/private/f1)" = mineodd && echo yours > /mnt/user/private/f2 && test "$(cat "/mnt/remotes/Old NAS/f2")" = yours'
check "to read only, nothing is changed there, not by root" on '. /boot/config/remotes.sh; remote odd --read-only | grep -q "to read only" && cd /mnt/remotes/odd && test "$(cat f1)" = mine && ! echo x 2> /dev/null > new && ! rm f1 2> /dev/null && ! chmod 600 f1 2> /dev/null && ! mv f1 f3 2> /dev/null && ! mkdir d 2> /dev/null && test "$(ls /mnt/user/private | xargs)" = "f1 f2"'
unchanged() {
  web '/api/files/list?place=remote/odd&path=' -b $work/cookies | grep -q '"name":"f1"' && webpost /api/files/folder '{"place":"remote/odd","path":"","name":"new"}' | grep -q 'Read-only' &&
    webpost /api/files/op '{"op":{"kind":"delete","place":"remote/odd","items":["f1"]}}' > /dev/null && sleep 3 && web /api/files/jobs -b $work/cookies | grep -o '"message":"[^"]*Read-only[^"]*"' | head -1 | grep . && on 'test "$(ls -A /mnt/user/private | xargs)" = "f1 f2"'
}
check "nor through the page" unchanged
check "it writes through the page where it may" eval "webpost /api/files/folder '{\"place\":\"remote/Old NAS\",\"path\":\"\",\"name\":\"by page\"}' > /dev/null; on 'rmdir \"/mnt/user/private/by page\"'"
check "what is wrong is said in plain words" on '. /boot/config/remotes.sh; says() { echo "$said"; echo "$said" | grep -q "$1" && ! echo "$said" | grep -qi "manual\|dmesg\|exit status"; }
  said=$(echo wrong | remote bad --from //127.0.0.1/private --user tuser --stdin); says "refused the user or the password" && says "tried again in an hour" && said=$(remote none --from //127.0.0.1/nosuch); says "has no share called nosuch" && said=$(remote guest --from //127.0.0.1/private); says "does not let guests use private" &&
  said=$(remote gone --from //192.0.2.55/x); says "192.0.2.55 does not answer" && said=$(remote noname --from //no-such-computer/x); says "no computer called no-such-computer"'
check "a wrong password is not tried again soon, but at once when that is asked for" on '. /boot/config/remotes.sh; for r in none guest gone noname; do paritas remote-share disconnect $r > /dev/null; done; tried() { journalctl -b -k --no-pager | grep -c "cifs_mount failed"; }; sleep 2; n=$(tried); sleep 50; m=$(tried); echo "$n before, $m after 50 s"; test $m = $n && ! paritas remote-share connect bad 2> /dev/null && test $(tried) -gt $n && echo "user pass" | remote bad --user tuser --stdin | grep -q "is at /mnt/remotes/bad"; r=$?; echo wrong | remote bad --user tuser --stdin > /dev/null; exit $r'
check "while nothing is mounted, its folder takes no file" on '! echo x 2> /dev/null > /mnt/remotes/none/x && ! mkdir /mnt/remotes/none/d 2> /dev/null && test -z "$(ls -A /mnt/remotes/none)"'
check "forgotten, nothing of them is left" on 'for r in bad none guest gone noname; do paritas remote-share remove $r > /dev/null || exit 1; done; test "$(ls /mnt/remotes | wc -l)" = 3 && ! grep -q wrong /boot/config/paritas/remotes.json'
web /api/remotes -b $work/cookies > $work/remotes.json
web /api/diagnostics -b $work/cookies > $work/diag.txt
seen='user pass\|a b,c'
check "the password is not on the page, nor in the report" eval "! grep -h '$seen' $work/remotes.json $work/diag.txt | cut -c1-200 | grep . && grep -q '\"password\":\"\\*' $work/remotes.json"
check "nor among the programs, in the log or left in a file" on '. /boot/config/remotes.sh; for i in $(seq 1 20); do grep -q "cifs .*//127.0.0.1/private" /run/watched && break; paritas remote-share disconnect odd > /dev/null; paritas remote-share connect odd > /dev/null; done; systemctl stop watcher; so() { "$@" || { echo "not so: $*"; tail -3 /run/watched; exit 1; }; }; none() { ! grep -h "'"$seen"'" "$@" | grep -v grep | head -3 | grep .; }
  so grep -q "cifs .*//127.0.0.1/private" /run/watched; so grep -q "^-rw------- .* remote-[0-9]*$" /run/watched; so test -z "$(grep " remote-[0-9][0-9.a-z]*$" /run/watched | grep -v "^-rw-------")"; so none /run/watched; journalctl -b --no-pager > /run/said; so none /run/said; so none -r /run/paritas; so test -z "$(ls /run/paritas | grep remote-)"; rm /run/watched /run/said'
check "the settings are for root only" on 'test "$(stat -c "%a %u" /boot/config/paritas/remotes.json)" = "600 0"'
check "the report leaves out what they are called" eval "! grep -n 'Old NAS' $work/diag.txt | cut -c1-200 | grep ."
check "one that is in use is only taken off by force" on 'systemd-run -q --unit=user --working-directory=/mnt/remotes/pub sleep 1000; sleep 1; ! paritas remote-share disconnect pub 2> /tmp/out && grep -q "is in use" /tmp/out && mountpoint -q /mnt/remotes/pub && paritas remote-share disconnect pub --force > /dev/null && ! mountpoint -q /mnt/remotes/pub; r=$?; systemctl stop user; exit $r'
check "a container sees it come and go, if it is told to" on 'for i in $(seq 1 60); do docker inspect sleeper-sleeper-1 > /dev/null 2>&1 && break; sleep 1; done; docker run -d --name eyes -v /mnt/remotes/pub:/r:rslave --entrypoint /usr/bin/sleep $(docker inspect -f "{{.Image}}" sleeper-sleeper-1) 9999 > /dev/null; sees() { docker exec eyes /usr/bin/bash -c "echo /r/file*"; }
  ! docker exec eyes /usr/bin/bash -c "echo x > /r/x" 2> /dev/null && sees && paritas remote-share connect pub > /dev/null && test "$(sees)" = /r/file.txt && paritas remote-share disconnect pub > /dev/null && test "$(sees)" != /r/file.txt && paritas remote-share connect pub > /dev/null; r=$?; docker rm -f eyes > /dev/null; exit $r'
quick() { web $1 -b $work/cookies --max-time 20 -o $work/quick -w '%{time_total} %{http_code}' | awk '{print "'"$1"'", $1, "s"; exit !($1 < 3 && $2 == 200)}'; }
check "Samba stops: it is said, and nothing is slow" on '. /boot/config/remotes.sh; systemctl stop smbd; for i in $(seq 1 150); do is pub "not answering" && break; sleep 1; done; echo "said after $i s"; is pub "not answering" && within 3 paritas status && within 3 paritas remote-share && within 60 ls /mnt/remotes/pub'
check "nor is the page" eval "quick /api/status && quick /api/remotes && quick /api/files/roots"
check "it is back by itself, with Samba" on '. /boot/config/remotes.sh; systemctl start smbd; all 150 && test -s /mnt/remotes/pub/file.txt'
check "a computer that is gone holds nothing up" on '. /boot/config/remotes.sh; for i in 1 2 3 4 5 6; do mkdir -p /mnt/user/media/many$i; done; sync; echo 3 > /proc/sys/vm/drop_caches; dead; for i in 1 2 3 4 5 6; do ls /mnt/remotes/pub/many$i > /dev/null 2>&1 & done; sleep 2; within 3 paritas status && within 3 paritas remote-share'
hangs() { for i in 1 2 3 4 5 6; do web "/api/files/list?place=remote/pub&path=many$i" -b $work/cookies --max-time 100 -o /dev/null & done; sleep 2; quick /api/status && quick /api/remotes && quick /api/files/roots; }
check "nor the page, while it is asked for the files there" hangs
check "it is taken off by force, and otherwise says why not" on '. /boot/config/remotes.sh; within 50 paritas remote-share disconnect odd; cat /tmp/within; grep -q "does not answer. By force" /tmp/within && within 45 paritas remote-share disconnect odd --force && ! mountpoint -q /mnt/remotes/odd'
check "nor does it hold up the stop of the array" on '. /boot/config/remotes.sh; within 45 paritas stop && grep -q "^stopped" /tmp/within && within 30 paritas start; for i in $(seq 1 60); do mountpoint -q /mnt/user/media && break; sleep 1; done'
on '. /boot/config/remotes.sh; alive; paritas remote-share connect odd > /dev/null; all 150; rmdir /mnt/user/media/many?'
was=$(unclean)
on 'systemd-run -q --unit=user --working-directory=/mnt/remotes/pub sh -c "exec 3> /mnt/remotes/pub/open; while :; do head -c 3M /dev/zero >&3; sleep 0.2; done"; sleep 3; . /boot/config/remotes.sh; dead; sleep 3'
# Without a `sync` before: that one waits until the kernel gives the other computer up.
check "nor the machine from turning off, with a program in it and more to write" goes_off 35 'sync -f /boot'
boot
mounted || fail "the array is not served after a shutdown with a computer gone"
check "all are mounted again after the start, and the array was stopped cleanly" eval 'now=$(unclean); [ "$now" = "$was" ] && on ". /boot/config/remotes.sh; all"'
# Another Samba of its own, which goes on until the very end, as one on another computer does.
on 'mkdir -p /boot/xs /run/xsmb; printf "[global]\nmap to guest = Bad User\nguest account = root\nsmb ports = 4455\ninterfaces = lo\nbind interfaces only = yes\nprivate dir = /run/xsmb\nlock directory = /run/xsmb\nstate directory = /run/xsmb\ncache directory = /run/xsmb\npid directory = /run/xsmb\nncalrpc dir = /run/xsmb/n\nstore dos attributes = no\n[xs]\npath = /boot/xs\nguest ok = yes\nread only = no\n" > /run/xsmb/conf
  systemd-run -q --unit=xsmb --property=DefaultDependencies=no --property=IgnoreOnIsolate=yes smbd -F --no-process-group -s /run/xsmb/conf; sleep 2; paritas remote-share set live --from //127.0.0.1:4455/xs; ls -d /mnt/remotes/live/' || true
check "a server that is started anew leaves them mounted" on 'ids() { grep " /mnt/remotes/" /proc/self/mountinfo | cut -d" " -f1,5; }; ids > /tmp/ids; test "$(wc -l < /tmp/ids)" = 4 && systemctl reset-failed paritas && systemctl restart paritas && for i in $(seq 1 60); do mountpoint -q /mnt/user/media && break; sleep 1; done; sleep 6; ids | diff /tmp/ids - && test -d /mnt/remotes/live && for i in $(seq 1 120); do test -s /mnt/remotes/pub/file.txt 2> /dev/null && exit; sleep 1; done; false'
check "with one that answers, it is turned off as quickly" goes_off 40 'head -c 60M /dev/urandom > /mnt/remotes/live/new && sha256sum < /mnt/remotes/live/new > /boot/xs.sum; sync /boot/xs.sum'
boot
check "and what was written there last is there" on 'ls -la /boot/xs; sha256sum < /boot/xs/new | diff - /boot/xs.sum; r=$?; rm -r /boot/xs /boot/xs.sum; exit $r'
shutdown
}

# A second array beside the first, on disks of its own.
part_arrays() {
echo "== a second array"
more=(-device virtio-scsi-pci,id=more,addr=0x12)
for d in 1 2 3 4 5; do
  truncate -s $((d == 1 ? 900 : d == 5 ? 780 : 700 + 40 * d))M $work/more$d.img
  more+=(-drive if=none,id=m$d,format=raw,file=$work/more$d.img -device scsi-hd,id=more$d,bus=more.0,scsi-id=$d,drive=m$d,serial=MORE$d)
done
boot
mounted || fail "the array is not served"
weblogin
on 'cat > /boot/config/arrays.sh' <<'END'
d() { readlink -f /dev/disk/by-id/*MORE$1; }
both() { for i in $(seq 1 ${1:-90}); do mountpoint -q /mnt/user/media && mountpoint -q /mnt/user/quickly && return 0; sleep 1; done; paritas status; paritas array; journalctl -b -u paritas --no-pager -o cat | tail -15; return 1; }
right() { sha256sum -c --quiet /boot/config/quickly.sums && test "$(cat /mnt/user/media/file.txt)" = kept; }
anew() { systemctl reset-failed paritas; paritas stop > /dev/null; paritas start; }
# The server dies, now or after a while; the next one is awaited, with the first array's shares.
dies() { sleep ${1:-0}; p=$(systemctl show -P MainPID paritas); kill -9 $p; systemctl reset-failed paritas; for i in $(seq 1 90); do q=$(systemctl show -P MainPID paritas); [ "$q" != 0 ] && [ "$q" != "$p" ] && timeout 5 paritas status 2> /dev/null | grep -q "served by process $q" && mountpoint -q /mnt/user/media && return 0; sleep 1; done; return 1; }
# Has it started, also just after a crash, as the disks are being mounted.
start_fast() { for i in $(seq 1 40); do paritas array start Fast > /tmp/start 2>&1 && return 0; grep -q "is started already" /tmp/start && return 0; sleep 1; done; cat /tmp/start; return 1; }
is_stopped() { paritas array | grep -q "^Fast .*; stopped$" && ! mountpoint -q /mnt/user/quickly && ! test -e /mnt/disk5 && ! test -b /dev/ublkb4; }
clean_parity() { for a in Main Fast; do n=$(paritas check --array $a > /dev/null; for i in $(seq 1 120); do paritas status | grep -A9 "^name  *$a$" | grep -q "^check .*last finished just now: 0 mismatched" && echo right && break; sleep 1; done); [ "$n" = right ] || { paritas status | grep "^name\|^check"; return 1; }; done; }
image() { docker inspect -f "{{.Image}}" sleeper-sleeper-1; }
END
pull_more() { for d in "$@"; do monitor "device_del more$d"; done; }
plug_more() { for d in "$@"; do monitor "drive_add 0 if=none,id=m$d,format=raw,file=$work/more$d.img"; monitor "device_add scsi-hd,id=more$d,bus=more.0,scsi-id=$d,drive=m$d,serial=MORE$d"; done; }
drawn() { # What is on the page, and in the command, against what the kernel lists.
  web /api/drives -b $work/cookies > $work/drives.json
  on 'paritas drives' > $work/drives.txt; cat $work/drives.txt
  on 'lsblk -dnro NAME,TYPE,TRAN,SERIAL | grep " disk " | grep -v "^ublkb\|^zram\|^nbd"' > $work/lsblk.txt
  python3 - $work/drives.json $work/drives.txt $work/lsblk.txt <<'END'
import json, re, sys
t = json.load(open(sys.argv[1]))["drives"]; text = open(sys.argv[2]).read(); parts = {p["id"]: p for p in t["parts"]}
real = {l.split()[0]: l.split()[2:] for l in open(sys.argv[3])}
got = [d["disk"].split("/")[-1] for d in t["drives"]]
assert sorted(got) == sorted(real), (sorted(got), sorted(real))
assert sorted(re.findall(r"^ +/dev/(\S+) ", text, re.M)) == sorted(real), "the command lists others"
def root(p):
    while p.get("parent"): p = parts[p["parent"]]
    return p
for d in t["drives"]:
    name = d["disk"].split("/")[-1]; about = root(parts[d["parent"]])["about"]
    usb = "usb" in " ".join(real[name]); assert ("USB controller" in about) == usb, (name, about, real[name])
    line = next(l for l in text.splitlines() if l.strip().startswith(d["disk"] + " "))
    stick = "PARITASSTICK" in real[name]; assert bool(d.get("boot")) == stick == line.endswith("boot stick"), line
print(len(got), "disks, each once")
END
}
check "every disk is drawn once, behind its controller, the boot stick marked" drawn
check "one is made beside the first while the server runs, and is started at once" on '. /boot/config/arrays.sh; paritas create --parity $(d 1) --data $(d 2) --data $(d 3) | tee /tmp/made; grep -q "an array with disks 4 and 5 is made. Array 2 is started" /tmp/made && test -b /dev/ublkb4 && mountpoint -q /mnt/user/media'
check "it is given a name, which counts at once" on 'paritas array rename "Array 2" Fast > /dev/null && paritas array | grep -q "^Fast .* disks 4 and 5$" && paritas status | grep -q "^name  *Fast$" && paritas status | grep -q "parity P of Fast"'
check "forgotten, it is served no more, also after a new start" on '. /boot/config/arrays.sh; paritas array | sed -n "s/^Fast  *\([0-9a-f-]*\) .*/\1/p" > /boot/config/fast; paritas array forget Fast > /dev/null && ! ls /dev/ublkb3 2> /dev/null && anew > /dev/null; for i in $(seq 1 60); do mountpoint -q /mnt/user/media && break; sleep 1; done; test "$(cat /mnt/user/media/file.txt)" = kept && ! ls /dev/ublkb3 2> /dev/null && paritas array | grep -q "^(not served) .* disks 4 and 5$"'
check "let in again, it is served at once" on '. /boot/config/arrays.sh; paritas array add $(cat /boot/config/fast) --name Fast | grep -q "Fast is started" && test -b /dev/ublkb4 && paritas array | head -1 | grep -q "^Main .* disks 1, 2 and 3$"'
check "nothing is said to be taken out by that" on 'sleep 12; ! paritas notify list | grep "taken out"'
check "it takes a share of its own" on '. /boot/config/arrays.sh; for n in 4 5; do paritas format disk$n --yes > /dev/null || exit 1; done; paritas share set quickly --array Fast --allocation most-free --smb public > /dev/null; both && for i in 1 2 3 4 5 6; do head -c 8M /dev/urandom > /mnt/user/quickly/$i; done; sync; ls /mnt/disk[45]/quickly/? | wc -l; test "$(ls /mnt/disk[45]/quickly/? | wc -l)" = 6 && ! ls -d /mnt/disk[12]/quickly 2> /dev/null && sha256sum /mnt/user/quickly/? > /boot/config/quickly.sums'
check "its parity is computed, and checked by itself" on 'for i in $(seq 1 90); do paritas status | grep -q "^ *parity P of Fast .* active" && break; sleep 1; done; before=$(paritas status | grep -m1 "^check"); paritas check --array Fast > /dev/null; for i in $(seq 1 90); do n=$(paritas status | grep "^check" | tail -1); echo "$n" | grep -q "last finished" && break; sleep 1; done; echo "$n"; echo "$n" | grep -q ": 0 mismatched" && test "$(paritas status | grep -m1 "^check" | sed "s/finished .* ago//")" = "$(echo "$before" | sed "s/finished .* ago//")"'
check "it gets another disk" on '. /boot/config/arrays.sh; paritas add $(d 4) --array Fast | grep -q "added as disk 6" && for i in $(seq 1 90); do paritas status | grep -q "^ *disk 6 .* active" && break; sleep 1; done; paritas format disk6 --yes > /dev/null && paritas array | grep -q "^Fast .* disks 4, 5 and 6$" && paritas array | grep -q "^Main .* disks 1, 2 and 3$"'
check "one of its disks is changed for another" on '. /boot/config/arrays.sh; new=$(d 5); paritas swap disk4 $new > /dev/null && for i in $(seq 1 120); do paritas status | grep -q "^ *disk 4  *$new .* active" && break; sleep 1; done; paritas status | grep "^ *disk 4  *$new .* active" && right'
check "both go on after the server was killed" on '. /boot/config/arrays.sh; gone=$(dmesg | grep -c "Block device removal"); p=$(systemctl show -P MainPID paritas); kill -9 $p; for i in $(seq 1 90); do q=$(systemctl show -P MainPID paritas); [ "$q" != 0 ] && [ "$q" != "$p" ] && timeout 5 paritas status 2> /dev/null | grep -q "served by process $q" && break; sleep 1; done; journalctl _PID=$q -o cat --no-pager | grep -q "went on with the devices" && both && right && test "$(dmesg | grep -c "Block device removal")" = $gone || { echo "$gone before"; dmesg | grep "Block device removal" | tail -3; journalctl _PID=$q -o cat --no-pager | head -20; false; }'
sleep 5
was=$(unclean)
shutdown
boot
check "both are back after a restart, stopped cleanly" eval 'on ". /boot/config/arrays.sh; both && right && paritas array" && [ "$(unclean)" = "$was" ]'
echo "== an array is stopped by itself"
weblogin; csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
check "in use by a program, a container or another computer, it is not stopped, and all is as before" on '. /boot/config/arrays.sh; for i in $(seq 1 60); do docker info > /dev/null 2>&1 && break; sleep 1; done; refused() { ! paritas array stop Fast > /tmp/out 2>&1 && cat /tmp/out && grep -q "$1" /tmp/out && right && mountpoint -q /mnt/user/quickly || { echo "$2: not so"; docker rm -f holder > /dev/null 2>&1; systemctl stop reads 2> /dev/null; umount -l /tmp/smb 2> /dev/null; exit 1; }; }
  f=$(ls /mnt/disk4/quickly/? | head -1); systemd-run -q --unit=reads --collect sh -c "exec 3< $f; sleep 1000"; sleep 1; refused "in use by sleep\|in use by sh" program; systemctl stop reads
  docker rm -f holder > /dev/null 2>&1; docker run -d --name holder -v /mnt/user/quickly:/m --entrypoint /usr/bin/bash $(image) -c "exec 3< /m/1; sleep 1000" > /dev/null; sleep 2; refused "open in one of its shares" container; docker rm -f holder > /dev/null
  mkdir -p /tmp/smb; mount -t cifs -o guest,soft //127.0.0.1/quickly /tmp/smb; systemd-run -q --unit=reads --collect sh -c "exec 3< /tmp/smb/2; sleep 1000"; sleep 1; refused "open in one of its shares" "another computer"; systemctl stop reads; umount /tmp/smb'
check "it is stopped, and the others go on" on '. /boot/config/arrays.sh; paritas share set media --nfs 127.0.0.1 > /dev/null; for i in $(seq 1 20); do paritas array stop Fast > /tmp/out 2>&1 && break; sleep 1; done; cat /tmp/out; is_stopped && test "$(cat /mnt/user/media/file.txt)" = kept && ! paritas share list | grep -A3 "^media" | grep "0 B"; r=$?; paritas share set media --nfs off > /dev/null; exit $r'
check "the page says so, and its disks are no free ones" eval "web /api/arrays -b $work/cookies | grep -q '\"name\":\"Fast\",\"served\":false' && on '. /boot/config/arrays.sh; ! paritas create --parity \$(d 1) --without-parity --data \$(d 2) 2> /dev/null; ! paritas add \$(d 1) 2> /tmp/out && cat /tmp/out && grep -q \"parity P of another array\" /tmp/out'"
check "the page starts it, and the first one is not stopped by itself" eval "webpost /api/arrays/act '{\"array\":\"Fast\",\"action\":\"start\"}' | grep -q 'Fast is started' && webpost /api/arrays/act '{\"array\":\"Main\",\"action\":\"stop\"}' | grep -q 'does not stop by itself' && on '. /boot/config/arrays.sh; both && right'"
check "what the cache has for it stays there until it is back" on '. /boot/config/arrays.sh; paritas share set buffered --array Fast --cache yes > /dev/null; for i in $(seq 1 20); do mountpoint -q /mnt/user/buffered && break; sleep 1; done; head -c 5M /dev/urandom > /mnt/user/buffered/one; paritas array stop Fast > /dev/null && head -c 3M /dev/urandom > /mnt/user/buffered/two; cat /mnt/user/buffered/* | sha256sum > /tmp/buffered; moved() { paritas cache mover start > /dev/null; sleep 2; for i in $(seq 1 60); do paritas cache show | grep -q "last run just now" && break; sleep 1; done; }
  moved; ls /mnt/cache/buffered | xargs; test "$(ls /mnt/cache/buffered | xargs)" = "one two" && ! ls -d /mnt/disk[123]/buffered 2> /dev/null && paritas array start Fast > /dev/null && moved; test "$(ls /mnt/disk[456]/buffered/* | wc -l)" = 2 && cat /mnt/user/buffered/* | sha256sum | diff - /tmp/buffered && paritas share remove buffered --delete-files > /dev/null'
check "the server dies meanwhile: the first one goes on for who uses it, and the other stays stopped" on '. /boot/config/arrays.sh; paritas array stop Fast > /dev/null; gone=$(dmesg | grep -c "Block device removal"); docker rm -f holder > /dev/null 2>&1; docker run -d --name holder -v /mnt/disk1/media:/m --entrypoint /usr/bin/bash $(image) -c "exec 3>> /m/held; while :; do echo x >&3 || exit 7; sleep 0.1; done" > /dev/null; sleep 2; dies; journalctl _PID=$q -o cat --no-pager | grep "stays stopped\|went on with\|not taken over"; is_stopped && test "$(dmesg | grep -c "Block device removal")" = $gone && a=$(stat -c %s /mnt/disk1/media/held) && sleep 2 && test $(stat -c %s /mnt/disk1/media/held) -gt $a && test "$(docker inspect -f "{{.State.Running}} {{.RestartCount}}" holder)" = "true 0"; r=$?; docker rm -f holder > /dev/null; rm -f /mnt/user/media/held; exit $r'
check "started again, its files are right" on '. /boot/config/arrays.sh; start_fast && both && right'
check "an ordinary new start of the server brings it back" on '. /boot/config/arrays.sh; paritas array stop Fast > /dev/null && is_stopped; systemctl reset-failed paritas; systemctl restart paritas; both 90 && right && paritas array | grep "^Fast"'
check "the server dies right as it stops" on '. /boot/config/arrays.sh; for w in 0.05 0.2 0.35 0.5 0.7 0.9; do (paritas array stop Fast > /tmp/out 2>&1) & dies $w || exit 1; start_fast; both 60 && right || { echo "after $w s"; exit 1; }; done'
check "parity agrees in both" on '. /boot/config/arrays.sh; start_fast; clean_parity'
on 'paritas array stop Fast > /dev/null'
pull_more 1 3 4 5
check "its disks are pulled out, and nobody minds" on 'sleep 5; paritas array; ! ls /dev/disk/by-id/*MORE1 2> /dev/null && paritas array | grep -q "^Fast .*connected$" && ! paritas array start Fast 2> /tmp/out && cat /tmp/out && mountpoint -q /mnt/user/media && paritas status | grep -m1 "^health" | grep -q "Protected"'
plug_more 1 3 4 5
check "put back, it is started, with its files" on '. /boot/config/arrays.sh; for i in $(seq 1 30); do ls /dev/disk/by-id/*MORE[1345] 2> /dev/null | wc -l | grep -q 4 && break; sleep 1; done; sleep 2; start_fast && both && right'
on 'paritas array stop Fast > /dev/null'
power_cut 1 true
check "a power cut while it is stopped" on '. /boot/config/arrays.sh; both 150 && right'
power_cut 0.4 'paritas array stop Fast'
check "a power cut right as it stops" on '. /boot/config/arrays.sh; both 150 && right && clean_parity'
# Written to alone as the power goes, and as the server dies: its parity is made anew, not only the first one's.
power_cut 1.5 'for i in $(seq 1 40); do head -c 3M /dev/urandom > /mnt/user/quickly/w$((i % 6)); sync -d /mnt/user/quickly/w$((i % 6)); done'
again='for i in $(seq 1 60); do paritas notify list | grep -A1 "Fast was not stopped cleanly" | tail -1 | grep -q "region(s) being written were checked" && break; sleep 1; done; journalctl -b -u paritas -o cat --no-pager | grep "Fast was not stopped cleanly: resyncing [1-9]\|Fast: resync done"'
check "written to alone as the power is cut, its parity is made anew, which is told" on '. /boot/config/arrays.sh; both 150 && '"$again"' && paritas notify list | grep -A1 "Fast was not stopped cleanly" | cut -c1-200 && right && clean_parity'
check "and as the server is killed, twice" on '. /boot/config/arrays.sh; for n in 1 2; do (for i in $(seq 1 30); do head -c 3M /dev/urandom > /mnt/user/quickly/w$((i % 6)); done) > /dev/null 2>&1 < /dev/null & dies 0.7 || exit 1; sleep 3; done; both && journalctl -b -u paritas -o cat --no-pager | grep -c "Fast: resync done" && test "$(journalctl -b -u paritas -o cat --no-pager | grep -c "Fast: resync done")" -ge 2 && sleep 20; for i in $(seq 1 60); do pgrep -x head > /dev/null || break; sleep 1; done; right && clean_parity && rm /mnt/user/quickly/w?'
# And if its disks are there only later, whether it is started then or let in anew.
for how in 'start_fast' 'paritas array forget Fast > /dev/null && paritas array add $(cat /boot/config/fast) --name Fast'; do
  on 'sync; (for i in $(seq 1 40); do head -c 3M /dev/urandom > /mnt/user/quickly/w$((i % 6)); sync -d /mnt/user/quickly/w$((i % 6)); done) > /dev/null 2>&1 < /dev/null & (sleep 1.5; echo b > /proc/sysrq-trigger) > /dev/null 2>&1 < /dev/null &' || true
  sleep 3; pull_more 1 3 4 5; sleep 8; served || true
  on 'for i in $(seq 1 90); do mountpoint -q /mnt/user/media && break; sleep 1; done; sleep 5; test ! -b /dev/ublkb3 || echo "it is served without its disks?"' || true
  plug_more 1 3 4 5
  check "written to as the power is cut, and there later (${how%% >*}): the same" on '. /boot/config/arrays.sh; for i in $(seq 1 30); do ls /dev/disk/by-id/*MORE[1345] 2> /dev/null | wc -l | grep -q 4 && break; sleep 1; done; sleep 2; '"$how"' && both && '"$again"' && right && clean_parity && rm -f /mnt/user/quickly/w?'
done
was=$(unclean)
on 'paritas array stop Fast > /dev/null'
check "a poweroff while it is stopped" goes_off 60
boot
check "it starts with the server again, and nothing was unclean" eval 'on ". /boot/config/arrays.sh; both 150 && right" && [ "$(unclean)" = "$was" ]'

echo "== a share is moved to another array"
on 'cat >> /boot/config/arrays.sh' <<'END'
# Moves the files of a share into its array, or only begins to.
begin() { paritas share gather $1 > /tmp/plan || { cat /tmp/plan; return 1; }; for i in $(seq 1 30); do paritas empty start > /dev/null 2>&1 && return 0; sleep 0.2; done; paritas empty show; return 1; }
over() { for i in $(seq 1 ${1:-180}); do paritas empty show | grep -q "no disk is being emptied" && return 0; sleep 1; done; paritas empty show; return 1; }
in_use() { echo $(($(df -m --output=used /mnt/disk1 /mnt/disk2 | tail -2 | paste -sd+))); }
big_right() { (cd /mnt/user/big && sha256sum -c --quiet /boot/config/big.sums); }
only_on() { for n in 1 2 3 4 5 6; do case " $2 " in *" $n "*) ;; *) ! ls -A /mnt/disk$n/$1/* 2> /dev/null | head -3 | grep . || return 1 ;; esac; done; ls /mnt/disk*/$1/* | wc -l; }
END
check "while it is used over SMB, with its earlier versions" on '. /boot/config/arrays.sh; paritas share set travel --smb public --snapshots hourly=24 --cache no > /dev/null; for i in $(seq 1 20); do mountpoint -q /mnt/user/travel && break; sleep 1; done; mkdir -p /mnt/user/travel/a/b; for i in 1 2 3 4 5 6; do head -c 12M /dev/urandom > /mnt/user/travel/a/$i; done; f=$(ls /mnt/disk[12]/travel/a/1); ln $f ${f}link; echo 1.0 > /mnt/user/travel/a/b/version; chmod -R a+rwX /mnt/user/travel/a; find /mnt/disk[12]/travel -type f | xargs touch -d "3 hours ago"; sleep 2; paritas share snapshots travel --take first > /dev/null; echo 2.0 > /mnt/user/travel/a/b/version; sync
  cd /mnt/user/travel; sha256sum a/[1-6] a/1link a/b/version > /tmp/travel; before=$(du -scm /mnt/disk[12]/travel | tail -1 | cut -f1); paritas share set travel --array Fast > /dev/null; mkdir -p /tmp/smb; mount -t cifs -o guest,soft,actimeo=0 //127.0.0.1/travel /tmp/smb; systemd-run -q --unit=reads --collect --property=StandardOutput=file:/tmp/reads sh -c "cd /tmp/smb; while :; do sha256sum -c --quiet /tmp/travel && echo right || echo WRONG; date > a/live || echo WRONG; done"
  used=$(in_use); begin travel && sleep 12; systemctl stop reads; cd /; umount /tmp/smb; over 200 && sort /tmp/reads | uniq -c && ! grep -q WRONG /tmp/reads && only_on travel "4 5 6" && cd /mnt/user/travel && sha256sum -c --quiet /tmp/travel && test "$(stat -c %h /mnt/disk?/travel/a/1)" -ge 2
  s=$(ls -d /mnt/snapshots/travel/@GMT* | head -1); test "$(cat "$s/a/b/version")" = 1.0 && for i in 1 2 3 4 5 6; do cmp /mnt/user/travel/a/$i "$s/a/$i" || exit 1; done; sync; for i in $(seq 1 30); do now=$(in_use); [ $((used - now)) -ge $((before - 15)) ] && break; sleep 2; done; echo "$before MiB moved, $((used - now)) MiB freed"; test $((used - now)) -ge $((before - 15)) && cd / && paritas share remove travel --delete-files > /dev/null'
on 'paritas share set big --smb public --cache no > /dev/null; for i in $(seq 1 20); do mountpoint -q /mnt/user/big && break; sleep 1; done; for i in $(seq 1 60); do head -c 7M /dev/urandom > /mnt/user/big/$i; done; cd /mnt/user/big; sha256sum * > /boot/config/big.sums; sync; paritas share set big --array Fast > /dev/null'
check "the server dies in the middle of it, twice: the next one goes on" on '. /boot/config/arrays.sh; begin big && for w in 1 0.7; do dies $w; ls /mnt/disk[12]/big 2> /dev/null | grep -c "^[0-9]"; done; over && big_right && only_on big "4 5 6"'
check "stopped in the middle, all is in the share, and new files go to its array" on '. /boot/config/arrays.sh; paritas share set big --array Main > /dev/null; begin big && sleep 1 && paritas empty stop && big_right && ls /mnt/disk[456]/big | grep -c "^[0-9]"; test "$(ls /mnt/disk[456]/big | grep -c "^[0-9]")" -gt 0 && test "$(ls /mnt/disk[12]/big | grep -c "^[0-9]")" -gt 0 && echo new > /mnt/user/big/new && ls /mnt/disk[12]/big/new && rm /mnt/user/big/new'
check "an array that files are moved from or to is not stopped" on '. /boot/config/arrays.sh; begin big && ! paritas array stop Fast 2> /tmp/out && cat /tmp/out && grep -q "being moved" /tmp/out; r=$?; over && big_right && only_on big "1 2 3"; exit $r'
on '. /boot/config/arrays.sh; paritas share set big --array Fast > /dev/null; begin big'
power_cut 1.2 true
check "a power cut in the middle of it: it goes on by itself" on '. /boot/config/arrays.sh; both 150 && echo "left on the first: $(ls /mnt/disk[12]/big 2> /dev/null | grep -c "^[0-9]")" && over && big_right && only_on big "4 5 6" && ! ls -d /mnt/disk?/.paritas-* /mnt/disk?/*.paritas* 2> /dev/null'
check "both arrays full to the brim: nothing is begun, and what is missing is said" on '. /boot/config/arrays.sh; paritas share set full --cache no > /dev/null; paritas share set full2 --array Fast --cache no > /dev/null; for i in $(seq 1 20); do mountpoint -q /mnt/user/full && mountpoint -q /mnt/user/full2 && break; sleep 1; done; for s in full full2; do i=0; while head -c 9M /dev/urandom > /mnt/user/$s/$i 2> /dev/null; do i=$((i + 1)); done; rm /mnt/user/$s/$i; done; sync; cd /mnt/user/full; sha256sum * > /tmp/full; paritas share set full --array Fast > /dev/null
  ! paritas share gather full > /tmp/plan 2>&1; tail -3 /tmp/plan; grep -q "more is needed on the disks that full may use" /tmp/plan && ! paritas empty start 2> /dev/null && sha256sum -c --quiet /tmp/full && big_right && right'
check "room that is gone in the middle leaves files where they were, which is said" on '. /boot/config/arrays.sh; paritas empty stop > /dev/null 2>&1; paritas share remove full --delete-files > /dev/null; paritas share remove full2 --delete-files > /dev/null; paritas share set full2 --array Fast --cache no > /dev/null; paritas share set big --array Main > /dev/null; begin big && over && paritas share set big --array Fast > /dev/null; for i in $(seq 1 20); do mountpoint -q /mnt/user/full2 && break; sleep 1; done; fallocate -l 500M /mnt/disk4/full2/a; begin big; for d in 4 5 6; do fallocate -l $(($(df -m --output=avail /mnt/disk$d | tail -1) - 60))M /mnt/disk$d/full2/b$d; done
  for i in $(seq 1 60); do paritas empty show | grep -q "not moved\|could not\|left\|no disk has room" && break; sleep 1; done; paritas empty show | head -4; big_right && ls /mnt/disk[12]/big | grep -c "^[0-9]"; for i in $(seq 1 90); do paritas notify list | grep -q "share big was not moved wholly" && break; sleep 1; done; paritas notify list | grep -m1 -A1 "share big was not moved wholly"; rm -r /mnt/user/full2/*; paritas empty start > /dev/null; over && big_right && only_on big "4 5 6"'
check "parity agrees in both after all of it" on '. /boot/config/arrays.sh; right && clean_parity'
on 'paritas share remove big --delete-files > /dev/null; paritas share remove full2 --delete-files > /dev/null'

# The first one's disks come late, as slow USB disks do: the second must not take its place.
shutdown
held=("${more[@]}")
boot 1 2 3 4
check "alone, the second is not taken for the first, which is said" on 'for i in $(seq 1 90); do paritas status 2>&1 | grep -q "Main, the first array, are not there" && break; sleep 2; done; paritas array; paritas status 2>&1 | head -4; names=$(sed -n "s/.*\"name\": \"\(.*\)\".*/\1/p" /boot/config/paritas/arrays.json | xargs); echo "known: $names"; test "$names" = "Main Fast" && ! ls /dev/ublkb? 2> /dev/null && paritas status 2>&1 | grep -q "Main, the first array, are not there"'
for d in 1 2 3 4; do plug $d; done
check "the first one's disks come later: both are served, each with its name" on '. /boot/config/arrays.sh; for i in $(seq 1 40); do [ "$(ls /dev/disk/by-id/usb-QEMU_QEMU_HARDDISK_DISK[1-4]-0:0 2> /dev/null | wc -l)" = 4 ] && break; sleep 1; done; both 150 || { paritas start; both 60; } && right && paritas array | head -1 | grep -q "^Main .* disks 1, 2 and 3$" && paritas array | grep -q "^Fast .* disks 4, 5 and 6$"'
shutdown
# And the other way round.
more=()
boot
check "without its disks, the second is not started, which is said, and the first is" on 'for i in $(seq 1 90); do mountpoint -q /mnt/user/media && break; sleep 1; done; echo "after $i s"; paritas array; test "$(cat /mnt/user/media/file.txt)" = kept && ! mountpoint -q /mnt/user/quickly && ! ls -d /mnt/disk[12]/quickly 2> /dev/null && journalctl -b -u paritas -o cat --no-pager | grep -m1 "Fast was not started" && paritas notify list | grep -m1 "Fast was not started"'
shutdown
more=("${held[@]}")
boot
check "with them, it is again, and parity agrees in both" on '. /boot/config/arrays.sh; both && right && for a in Main Fast; do paritas check --array $a > /dev/null; for i in $(seq 1 180); do paritas status | grep -q "^checking\|^check .*under way\|running now" || break; sleep 1; done; sleep 2; done; for i in $(seq 1 120); do test "$(paritas status | grep -c "^check .*last finished .* 0 mismatched")" = 2 && break; sleep 1; done; paritas status | grep "^check"; test "$(paritas status | grep -c "^check .*last finished .* 0 mismatched")" = 2'
check "every disk is drawn once, with both arrays" eval "weblogin; drawn && grep -q 'parity P of Fast$' $work/drives.txt && grep -q 'disk 6$' $work/drives.txt"
shutdown
}

# Pools: disks that come and go while all runs, and a power cut at work.
part_pools() {
echo "== pools"
more=(-device virtio-scsi-pci,id=pool,addr=0x12)
for d in 1 2 3 4; do
  truncate -s $((d == 4 ? 3600 : 3000))M $work/pool$d.img
  more+=(-drive if=none,id=p$d,format=raw,file=$work/pool$d.img -device scsi-hd,id=pool$d,bus=pool.0,scsi-id=$d,drive=p$d,serial=POOL$d)
done
boot
mounted || fail "the array is not served"
weblogin
csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
on 'cat > /boot/config/pools.sh' <<'END'
d() { readlink -f /dev/disk/by-id/*POOL$1; }
# Nothing is being done, and every disk has everything.
calm() { for i in $(seq 1 ${1:-120}); do paritas pool > /tmp/pool 2> /dev/null && grep -q "may fail without loss" /tmp/pool && ! grep -qE "^  (copying|spreading|putting|checking|going)|does not have|  gone " /tmp/pool && ! grep -qE '"(jobs|stale|uneven)"' /boot/config/paritas/pools.json && return 0; sleep 1; done; paritas pool; journalctl -b -u paritas -o cat --no-pager | tail -15; return 1; }
right() { (cd /mnt/user/vms && sha256sum -c --quiet /boot/config/vms.sums); }
more_files() { for i in 1 2 3; do head -c 60M /dev/urandom > /mnt/user/vms/$1$i; done; sync -f /mnt/pools/Fast; (cd /mnt/user/vms && sha256sum * > /boot/config/vms.sums); sync; }
told() { for i in $(seq 1 60); do paritas notify list | grep -q "$1" && return 0; sleep 1; done; paritas notify list | head; return 1; }
number() { paritas pool | sed -nE "s#^  disk ([0-9]+) +$1 .*#\1#p"; }
whole() { btrfs scrub start -B /mnt/pools/Fast | grep -q "no errors found" && ! btrfs filesystem df /mnt/pools/Fast | grep -v GlobalReserve | grep -q single; }
END
check "one is made on the page" eval "webpost /api/pools \"{\\\"pool\\\":\\\"Fast\\\",\\\"act\\\":{\\\"act\\\":\\\"create\\\",\\\"copies\\\":2,\\\"disks\\\":[\\\"\$(on '. /boot/config/pools.sh; d 1')\\\",\\\"\$(on '. /boot/config/pools.sh; d 2')\\\",\\\"\$(on '. /boot/config/pools.sh; d 3')\\\"]}}\" | tee $work/pool.json | grep -q 'pool Fast was made' || { cat $work/pool.json; false; }"
check "its disks are offered for nothing else" on '. /boot/config/pools.sh; paritas pool | grep -q "1 may fail without loss" && ! paritas disks 2> /dev/null | grep -q "$(d 1) " && ! paritas add $(d 1) --erase 2> /tmp/err && grep -q "of a pool\|not an unassigned" /tmp/err'
check "a share is in it, on Windows too" on '. /boot/config/pools.sh; paritas share set vms --pool Fast --smb public --snapshots hourly=24 > /dev/null; for i in $(seq 1 30); do mountpoint -q /mnt/user/vms && break; sleep 1; done; more_files a && test "$(ls /mnt/pools/Fast/vms | wc -l)" = 3 && ! ls -d /mnt/disk*/vms 2> /dev/null'
check "its first snapshot is there by itself" on 'for i in $(seq 1 60); do ls -d /mnt/snapshots/vms/@GMT* > /dev/null 2>&1 && break; sleep 1; done; s=$(ls -d /mnt/snapshots/vms/@GMT* | head -1); cmp "$s/a1" /mnt/user/vms/a1 && ! echo x 2> /dev/null > "$s/a1" && cmp "$s/a1" /mnt/user/vms/a1 && test "$(stat -c %i "/mnt/pools/Fast/.snapshots/vms/$(basename "$s")")" = 256'
check "Docker runs from it, and its projects' share belongs to it" on '. /boot/config/pools.sh; for i in $(seq 1 60); do docker inspect sleeper-sleeper-1 > /dev/null 2>&1 && break; sleep 1; done; docker save "$(docker inspect -f "{{.Config.Image}}" sleeper-sleeper-1)" > /root/image.tar; name=$(docker inspect -f "{{.Config.Image}}" sleeper-sleeper-1); echo "$name" > /boot/config/image
  paritas docker enable --on pool:Fast > /tmp/enabled 2>&1; cat /tmp/enabled; grep -q started /tmp/enabled && docker info -f "{{.DockerRootDir}}" | grep -qx /mnt/pools/Fast/.paritas/docker && docker load < /root/image.tar > /dev/null && docker run -d --restart unless-stopped --name pooled -v /mnt/user/vms:/m --entrypoint /usr/bin/bash "$name" -c "while :; do echo \$SECONDS > /m/beat; sleep 1; done" > /dev/null; rm /root/image.tar; sleep 3; test -s /mnt/user/vms/beat && paritas share list | grep -A3 "^appdata" | grep -q "may use a pool" && paritas docker show | grep "^data on    the pool Fast" || { docker info 2> /dev/null | grep -i "root dir"; docker ps -a; docker logs pooled 2>&1 | tail -3; paritas docker show; paritas share list; ls -la /mnt/user/vms; exit 1; }'
check "a pool with Docker on it is not deleted" on '! paritas pool delete Fast --confirm Fast 2> /tmp/err; grep "shares are in it\|Docker keeps its data on the pool Fast" /tmp/err'
on 'docker stop pooled > /dev/null; rm -f /mnt/user/vms/beat; . /boot/config/pools.sh; more_files a'
pool_out() { monitor "device_del pool$1"; }
pool_in() { monitor "drive_add 0 if=none,id=p$1,format=raw,file=$work/pool$1.img"; monitor "device_add scsi-hd,id=pool$1,bus=pool.0,scsi-id=$1,drive=p$1,serial=POOL$1"; }
on 'systemd-run -q --unit=writes sh -c "i=0; while sleep 0.05; do i=\$((i+1)); echo \$i >> /mnt/user/vms/../vms/log && sync /mnt/user/vms/log && echo \$i > /tmp/noted; done"'
pool_out 2
check "a disk is pulled out: the pool goes on, and it is told" on '. /boot/config/pools.sh; told "A disk of the pool Fast is gone" && paritas pool | grep -q "none may fail now" && a=$(cat /tmp/noted) && sleep 2 && test $(cat /tmp/noted) -gt $a && grep -q "\"stale\"" /boot/config/paritas/pools.json'
check "files are written without it" on 'systemctl stop writes; test "$(tail -1 /mnt/user/vms/log)" -ge "$(cat /tmp/noted)" && test "$(wc -l < /mnt/user/vms/log)" = "$(tail -1 /mnt/user/vms/log)"; r=$?; rm /mnt/user/vms/log; . /boot/config/pools.sh; more_files b; exit $r'
pool_in 2
check "put back, it is filled again while all runs" on '. /boot/config/pools.sh; told "has a disk more that is whole" && calm && right && whole'
pool_out 3
check "then another may go, and what is there is right" on '. /boot/config/pools.sh; for i in $(seq 1 60); do paritas pool | grep -q "none may fail now" && break; sleep 1; done; echo 3 > /proc/sys/vm/drop_caches; right'
check "a larger disk takes its place" on '. /boot/config/pools.sh; n=$(paritas pool | sed -nE "s/^  disk ([0-9]+) +gone .*/\1/p"); paritas pool replace Fast $n $(d 4) > /dev/null && calm && right && test "$(number $(d 4))" = "$n" && whole'
pool_in 3
check "the old one, put in again, is not taken for it" on '. /boot/config/pools.sh; for i in $(seq 1 30); do [ -b "$(d 3)" ] && break; sleep 1; done; sleep 8; ! paritas pool | grep -q "$(d 3) " && more_files c && right'
echo "== the power is cut while the files are spread"
check "it can be added, and the files are spread over it" on '. /boot/config/pools.sh; head -c 900M /dev/urandom > /mnt/user/vms/big && sync -f /mnt/pools/Fast && (cd /mnt/user/vms && sha256sum * > /boot/config/vms.sums); sync; paritas pool add Fast $(d 3) --erase > /dev/null && for i in $(seq 1 50); do paritas pool | grep "^  spreading" && break; sleep 0.1; done; grep -q "\"spread\"" /boot/config/paritas/pools.json'
power_cut 0.2 true || true
check "the pool is there, with every file, and the work goes on" on '. /boot/config/pools.sh; for i in $(seq 1 90); do mountpoint -q /mnt/user/vms && break; sleep 1; done; right && calm 180 && right && whole && test "$(paritas pool | grep -c "^  disk ")" = 4 || { paritas pool; btrfs filesystem df /mnt/pools/Fast; btrfs scrub status /mnt/pools/Fast; journalctl -b -u paritas -o cat --no-pager | grep -i pool; exit 1; }'
check "a check is done when asked, and said" on '. /boot/config/pools.sh; paritas pool check Fast > /dev/null && for i in $(seq 1 60); do paritas pool | grep -q "checked .*: in order" && break; sleep 1; done; paritas pool | grep "checked .*: in order" && told "The pool Fast is in order"'
check "a syslog server gets what is told" on 'python3 -c "
import socket
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.bind((\"127.0.0.1\", 5514)); s.settimeout(30); open(\"/tmp/syslog\", \"wb\").write(s.recv(4096))" & sleep 1; paritas notify syslog --server 127.0.0.1 --port 5514 --facility local3 > /dev/null; paritas notify send --level warning "Hello there" "from the test" > /dev/null; wait; grep -aq "^<156>1 .* paritas - warning - .*Hello there: from the test" /tmp/syslog; r=$?; cat /tmp/syslog; paritas notify syslog --off > /dev/null; exit $r'
check "the array stops with it, and starts again" on '. /boot/config/pools.sh; paritas stop > /dev/null && ! mountpoint -q /mnt/pools/Fast && paritas start > /dev/null; for i in $(seq 1 60); do mountpoint -q /mnt/user/vms && break; sleep 1; done; right'
check "a machine runs from it" on 'paritas vm enable --on pool:Fast && paritas vm create probe --disk 1 --memory 64 --cpus 1 --bios --network none --autostart true > /dev/null && paritas vm start probe && test -f /mnt/pools/Fast/vms/probe/disk.qcow2 && ! ls -d /mnt/disk*/vms 2> /dev/null && systemctl is-active -q paritas-vm-probe.service && paritas vm list | grep "^disks on   the pool Fast" || { paritas vm list; ls -l /mnt/pools/Fast/vms; exit 1; }'
shutdown
kept=("${more[@]}"); more=()
boot
check "without its disks the array is served, and its share takes nothing" on 'for i in $(seq 1 120); do paritas share list 2> /dev/null | grep -q "its pool Fast is not in use" && break; sleep 1; done; for i in $(seq 1 60); do mountpoint -q /mnt/user/media && break; sleep 1; done; ls -la /mnt/user /mnt/pools; ! systemctl is-active -q docker.service paritas-vm-probe.service && paritas vm list && paritas docker show && ! test -e /mnt/disk1/.paritas/docker/new && paritas share list | grep -q "its pool Fast is not in use" && mountpoint -q /mnt/user/media && ! touch /mnt/user/vms/lost 2> /dev/null && ! ls -d /mnt/disk*/vms /mnt/pools/Fast/vms 2> /dev/null'
shutdown
more=("${kept[@]}")
boot
check "with them, all is there, and Docker and the machine run" on '. /boot/config/pools.sh; for i in $(seq 1 90); do mountpoint -q /mnt/user/vms && break; sleep 1; done; right && calm && for i in $(seq 1 60); do docker inspect pooled > /dev/null 2>&1 && break; sleep 1; done; docker start pooled > /dev/null && docker info -f "{{.DockerRootDir}}" | grep -qx /mnt/pools/Fast/.paritas/docker && for i in $(seq 1 60); do systemctl is-active -q paritas-vm-probe.service && break; sleep 1; done; paritas vm list; systemctl is-active -q paritas-vm-probe.service'
shutdown
}

# A server with encrypted disks waits for its passphrase.
part_locked() {
echo "== encrypted disks"
more=(-device virtio-scsi-pci,id=locked,addr=0x12)
for d in 1 2 3 4; do
  truncate -s $((d < 3 ? 1000 : 3000))M $work/locked$d.img
  more+=(-drive if=none,id=l$d,format=raw,file=$work/locked$d.img -device scsi-hd,id=locked$d,bus=locked.0,scsi-id=$d,drive=l$d,serial=LOCKED$d)
done
boot
mounted || fail "the array is not served"
weblogin; csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
on 'cat > /boot/config/locked.sh' <<'END'
d() { readlink -f /dev/disk/by-id/*LOCKED$1; }
open() { find /dev/mapper -name "paritas-*" | wc -l; }
right() { (cd /mnt/user && sha256sum -c --quiet /boot/config/locked.sums) && test "$(cat /mnt/user/media/file.txt)" = kept; }
back() { for i in $(seq 1 ${1:-90}); do mountpoint -q /mnt/user/media && mountpoint -q /mnt/user/secret && mountpoint -q /mnt/user/vms && return 0; sleep 1; done; paritas encryption; paritas share list; journalctl -b -u paritas --no-pager -o cat | tail -20; return 1; }
beats() { for i in $(seq 1 90); do docker inspect -f "{{.State.Running}}" pooled 2> /dev/null | grep -q true && return 0; sleep 1; done; docker ps -a; paritas docker show; return 1; }
waits() { for i in $(seq 1 60); do paritas encryption 2> /dev/null | grep -q "waits for its passphrase" && return 0; sleep 1; done; paritas encryption; paritas status; return 1; }
END
says() { webpost /api/encryption "$1" > $work/said.json; cat $work/said.json; echo; grep -q "$2" $work/said.json; }
chosen() {
  says '{"act":{"prepare":{"passphrase":"correct horse battery staple"}}}' recovery_key || return 1
  key=$(sed -n 's/.*"recovery_key":"\([0-9A-Z-]*\)".*/\1/p' $work/said.json)
  says "{\"act\":{\"set_up\":{\"recovery\":\"$key\"}}}" "has a passphrase now"
}
check "a passphrase is chosen on the page" chosen
check "a second array is made, and its disk encrypted" on '. /boot/config/locked.sh; paritas create --parity $(d 1) --data $(d 2) | tee /tmp/made; grep -q "Array 2 is started" /tmp/made && ! paritas format disk4 --encrypt --yes 2> /tmp/err && grep "the cache is not encrypted" /tmp/err && for c in $(paritas share list | sed -nE "s/^([a-z]+) .*/\1/p"); do paritas share set $c --cache no > /dev/null 2>&1; done; paritas cache mover start > /dev/null; sleep 5; paritas cache remove --force > /dev/null && paritas format disk4 --encrypt --yes | tee /tmp/made && grep -q "xfs, encrypted" /tmp/made && paritas share set secret --array "Array 2" > /dev/null; for i in $(seq 1 30); do mountpoint -q /mnt/user/secret && exit 0; sleep 1; done; paritas share list; exit 1'
check "an encrypted pool, with Docker on it" on '. /boot/config/locked.sh; paritas pool create Fast $(d 3) $(d 4) --encrypt > /dev/null && paritas share set vms --pool Fast > /dev/null && for i in $(seq 1 60); do docker inspect sleeper-sleeper-1 > /dev/null 2>&1 && break; sleep 1; done; name=$(docker inspect -f "{{.Config.Image}}" sleeper-sleeper-1); docker save "$name" > /root/image.tar; paritas docker enable --on pool:Fast | grep -q started && docker load < /root/image.tar > /dev/null && docker run -d --restart unless-stopped --name pooled -v /mnt/user/vms:/m --entrypoint /usr/bin/bash "$name" -c "while :; do sleep 1; done" > /dev/null; rm /root/image.tar; test "$(open)" = 3 && beats && cd /mnt/user && for i in 1 2 3; do head -c 20M /dev/urandom > secret/a$i; head -c 20M /dev/urandom > vms/a$i; done; echo "plain words in a file" | tee secret/words > vms/words; sync; sha256sum secret/* vms/* > /boot/config/locked.sums; sync'
was=$(unclean)
shutdown
check "nothing of it can be read on the disks" eval 'for d in 1 2 3 4; do if LC_ALL=C grep -qaF "plain words in a file" $work/locked$d.img; then echo "disk $d"; false; break; fi; done'
boot
served || fail "the server does not answer while it is locked"
check "after a start the server waits, and nothing runs" on '. /boot/config/locked.sh; waits && sleep 5 && test "$(open)" = 0 && ! mountpoint -q /mnt/disk1 && ! mountpoint -q /mnt/user/media && ! systemctl is-active -q docker.service && paritas notify list | grep -q "waits for its passphrase" && ! paritas disks 2> /dev/null | grep -q "$(d 3) "'
check "the page can be logged in to, and a wrong passphrase is refused" eval 'weblogin; csrf=$(sed -n "s/.*\"csrf\":\"\([^\"]*\)\".*/\1/p" $work/login.json); says "{\"act\":{\"unlock\":{\"secret\":\"not the one it is\"}}}" neither'
check "with the right one everything comes up" eval 'says "{\"act\":{\"unlock\":{\"secret\":\"correct horse battery staple\"}}}" unlocked && on ". /boot/config/locked.sh; back && right && beats && test \$(open) = 3"'
check "the array was stopped cleanly before" eval 'now=$(unclean); echo "$was before, $now after"; [ "$now" = "$was" ]'
check "the array stops, which locks the disks, and starts again" on '. /boot/config/locked.sh; paritas stop > /dev/null && test "$(open)" = 0 && paritas start > /dev/null; waits && echo "correct horse battery staple" | paritas unlock --stdin && back && right && beats'
echo "== the power is cut with encrypted disks"
power_cut 2 'for i in $(seq 1 50); do head -c 5M /dev/urandom > /mnt/user/secret/w$i; head -c 5M /dev/urandom > /mnt/user/vms/w$i; done' || true
check "the server waits after it, and its files are right" eval "on '. /boot/config/locked.sh; waits' && on '. /boot/config/locked.sh; echo \"$key\" | paritas unlock --stdin && back && right && beats'"
check "the server is killed: everything goes on without the passphrase" on '. /boot/config/locked.sh; kill -9 $(systemctl show -P MainPID paritas); systemctl reset-failed paritas; sleep 5; for i in $(seq 1 60); do timeout 5 paritas encryption > /tmp/enc 2> /dev/null && break; sleep 1; done; cat /tmp/enc; ! grep -q waits /tmp/enc && back && right && beats && test "$(open)" = 3'
was=$(unclean)
shutdown
boot
served || fail "the server does not answer"
check "it can be shut down while it waits" eval "on '. /boot/config/locked.sh; waits' && shutdown && boot && on '. /boot/config/locked.sh; waits && echo \"correct horse battery staple\" | paritas unlock --stdin && back && right' && now=\$(unclean) && echo \"\$was before, \$now after\" && [ \"\$now\" = \"\$was\" ]"
shutdown
}

# Wi-Fi, with radios that the kernel makes up: an access point in a network of its own, and the server joins it.
part_wifi() {
echo "== Wi-Fi"
if [ -z "${HOSTAPD:-}" ]; then echo "skipped: HOSTAPD names no hostapd"; return 0; fi
boot
mounted || fail "the array is not served"
weblogin; csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
check "without an adapter nothing is offered" eval "web /api/wifi -b $work/cookies | grep -q '\"adapters\":\[\]' && ! webpost /api/wifi '{\"act\":\"scan\"}' | grep -q networks"
on 'cat > /boot/config/hostapd && chmod +x /boot/config/hostapd' < "$HOSTAPD"
on 'cat > /boot/config/wifi.sh' <<'END'
# The access point is in a namespace of its own, as another machine would be.
point() { # name, password
  modprobe mac80211_hwsim radios=2; for i in $(seq 1 20); do [ -e /sys/class/net/wlan1 ] && break; sleep 0.5; done
  ip netns add point 2> /dev/null; iw phy "$(cat /sys/class/net/wlan1/phy80211/name)" set netns name point
  printf 'interface=wlan1\ndriver=nl80211\nssid=%s\ncountry_code=DE\nhw_mode=g\nchannel=6\nwpa=2\nwpa_key_mgmt=WPA-PSK SAE\nrsn_pairwise=CCMP\nieee80211w=1\nwpa_passphrase=%s\n' "$1" "$2" > /tmp/point.conf
  ip netns exec point ip address add 10.99.0.1/24 dev wlan1; ip netns exec point ip link set wlan1 up
  install -m 755 /boot/config/hostapd /tmp/hostapd; systemd-run -q --unit=point ip netns exec point /tmp/hostapd /tmp/point.conf
  systemd-run -q --unit=leases ip netns exec point python3 /boot/config/leases.py; sleep 3
}
inside() { for i in $(seq 1 ${1:-60}); do paritas wifi | grep -q "wlan0 .*in $2.*10\.99\.0\.50" && return 0; sleep 1; done; paritas wifi; ip address show wlan0; journalctl -b --no-pager -o cat -u paritas-wifi@wlan0 -u point -u leases | tail -25; networkctl status wlan0 --no-pager | tail; return 1; }
END
on 'cat > /boot/config/leases.py' < os/test/wifi/leases.py
check "an adapter that is plugged in hears a network" on '. /boot/config/wifi.sh; point "Test Net" "the right one"; for i in $(seq 1 10); do paritas wifi scan > /tmp/scan 2>&1; grep -q "Test Net$" /tmp/scan && break; sleep 2; done; cat /tmp/scan; grep -q "%  Test Net$" /tmp/scan'
check "a wrong password is said, and nothing is kept" on 'echo "not the one it is" | timeout 60 paritas wifi join "Test Net" --country de --stdin > /tmp/out 2>&1; cat /tmp/out; grep -q "Test Net was not joined: the password is not right" /tmp/out && ! ls /boot/config/paritas | grep -q wifi && ! systemctl is-active -q paritas-wifi@wlan0'
joins='{"act":{"join":{"country":"DE","ssid":"Test Net","password":"the right one"}}}'
check "it is joined on the page, with an address" eval "webpost /api/wifi '$joins' | tee $work/wifi.json; grep -q 'joined Test Net: the address is 10.99.0.50' $work/wifi.json && on '. /boot/config/wifi.sh; inside 10 \"Test Net\"'"
check "the cable is used where there is one" on 'ip route get 192.0.2.1 | grep -q "dev enp" && ip route show default | grep wlan0'
check "its password is in no answer and no log" eval "! web /api/wifi -b $work/cookies | grep -q 'the right' && on '! journalctl -b --no-pager | grep -v hostapd | grep -q \"the right one\" && ! ps -eo args | grep -v grep | grep -q \"the right one\" && test \"\$(stat -c %a /run/paritas/wifi.conf)\" = 600'"
check "another that cannot be joined leaves it in this one" on '. /boot/config/wifi.sh; echo "whatever it is" | timeout 90 paritas wifi join "Not There" --stdin > /tmp/out 2>&1; cat /tmp/out; grep -q "goes back to Test Net" /tmp/out && inside 40 "Test Net"'
check "the access point is off for a while, and it joins again" on '. /boot/config/wifi.sh; systemctl stop point; sleep 12; paritas wifi | grep -q "in no network" || exit 1; systemctl reset-failed point 2> /dev/null; systemd-run -q --unit=point2 ip netns exec point /tmp/hostapd /tmp/point.conf; inside 90 "Test Net"'
shutdown
boot
mounted || fail "the array is not served"
check "after a restart it joins as soon as the adapter is there, without the server" on '. /boot/config/wifi.sh; systemctl stop paritas-web; point "Test Net" "the right one"; for i in $(seq 1 60); do ip -4 address show wlan0 | grep -q 10.99.0.50 && break; sleep 1; done; inside 5 "Test Net"'
check "left, its password is gone" on 'paritas wifi forget > /dev/null && ! ls /boot/config/paritas | grep -q "^wifi" && ! test -e /run/paritas/wifi.conf && ! systemctl is-active -q paritas-wifi@wlan0 && paritas wifi | grep -q "in no network"; r=$?; rm -f /boot/config/hostapd /boot/config/wifi.sh /boot/config/leases.py; exit $r'
shutdown
}

# A new server without a cable opens a Wi-Fi network of its own, in which a phone tells it of the one to join.
part_hotspot() {
echo "== a new server without a cable"
if [ -z "${HOSTAPD:-}" ]; then echo "skipped: HOSTAPD names no hostapd"; return 0; fi
boot
mounted || fail "the array is not served"
check "a server that is set up opens none" on 'systemctl show -P ConditionResult paritas-hotspot | grep -qx no && ! systemctl is-active -q paritas-hotspot'
on 'cat > /boot/config/hostapd && chmod +x /boot/config/hostapd' < "$HOSTAPD"
on 'cat > /boot/config/leases.py' < os/test/wifi/leases.py
on 'cat > /boot/config/phone.py' < os/test/wifi/phone.py
on 'cat > /boot/config/hotspot.sh' < os/test/wifi/hotspot.sh
hot() { on ". /boot/config/hotspot.sh; $1"; }
check "it opens the network PARITAS, gives a phone an address, and heard the home's network before" hot opens
check "a phone is led to its page, whatever it looks for" hot captive
check "nothing else of the server is reached there, and no code is shown" hot closed
check "with a wrong password it comes back, and says so" hot wrong
check "with the right one it comes back, with its new address and the code for the setup" hot joins
check "then it is in the home's network for good, and can be set up there" hot stays
on 'mv /run/was-password /etc/paritas/web-password; rm -f /etc/paritas/web-password.code /etc/paritas/wifi.json /boot/config/hostapd /boot/config/*.py /boot/config/hotspot.sh; sync'
shutdown
}

# What is left mounted in a disk, which nobody uses any more, keeps neither the array nor the machine on.
part_stops() {
boot
mounted || fail "the array is not served"
echo "== something is left mounted in a disk"
# Docker gives up on a container if it does not hear that it ended: containerd is held for that time.
# The container's filesystem stays mounted then, on Docker's disk, without a process or a scope.
on 'cat > /root/give-up.sh' <<'END'
for i in $(seq 1 90); do docker inspect -f "{{.State.Running}}" sleeper-sleeper-1 2> /dev/null | grep -q true && break; sleep 1; done
d=$(pidof containerd); p=$(docker inspect -f "{{.State.Pid}}" sleeper-sleeper-1); [ "$p" -gt 1 ] || exit 1
kill -STOP $d; kill -9 $p
systemd-run -q --collect --property=DefaultDependencies=no --property=IgnoreOnIsolate=yes sh -c "for i in \$(seq 1 240); do [ \"\$(systemctl show -P ActiveState docker)\" = inactive ] && break; sleep 0.5; done; kill -CONT $d"
for i in $(seq 1 20); do systemctl list-units --plain --no-legend "docker-*.scope" | grep -q . || break; sleep 0.5; done
findmnt -rno TARGET | grep "^/mnt/disk1/.paritas/docker/"
END
check "a container that Docker gives up on does not keep the array from stopping" on 'bash /root/give-up.sh || exit 1; a=$(date +%s); timeout 120 paritas stop | grep -q "^stopped"; r=$?; echo "stopped after $(($(date +%s) - a)) s"; journalctl -b -u docker -o cat --no-pager | grep -q "Force shutdown daemon" || { echo "Docker did not give up: this shows nothing"; r=1; }; mountpoint -q /mnt/disk1 && r=1
  [ $r = 0 ] || journalctl -b -u paritas -o cat --no-pager | grep "not stopping" | cut -c1-300; exit $r'
check "started again, Docker and the container run" on 'paritas start > /dev/null; for i in $(seq 1 60); do docker inspect -f "{{.State.Running}}" sleeper-sleeper-1 2> /dev/null | grep -q true && exit 0; sleep 2; done; paritas docker show; docker ps -a; exit 1'
# systemd starts nothing that comes after a unit it is stopping, as Docker does: the server must not wait for it.
check "a stop that a program in a disk holds up does not start Docker meanwhile" on 'systemd-run -q --unit=holder --working-directory=/mnt/disk1 sleep 1000; sleep 1; systemctl stop --no-block paritas; sleep 45; systemctl show -P ActiveState paritas docker | xargs; journalctl -b -u paritas -o cat --no-pager | grep "^not stopping" | tail -1 | cut -c1-200; test "$(systemctl show -P ActiveState paritas)" = deactivating && ! systemctl list-jobs --no-legend | grep docker && ! systemctl is-active docker.socket docker.service'
check "and ends soon after that program, cleanly" on 'n=$(paritas notify list | grep -c "not stopped cleanly"); systemctl stop holder; a=$(date +%s); for i in $(seq 1 420); do case $(systemctl show -P ActiveState paritas) in inactive | failed) break ;; esac; sleep 1; done; t=$(($(date +%s) - a)); echo "after $t s, result: $(systemctl show -P Result paritas)"; r=$(systemctl show -P Result paritas); systemctl reset-failed paritas; systemctl start paritas; for i in $(seq 1 60); do docker inspect -f "{{.State.Running}}" sleeper-sleeper-1 2> /dev/null | grep -q true && break; sleep 2; done; test $t -le 30 && test $r = success && test $i -lt 60 && test "$(paritas notify list | grep -c "not stopped cleanly")" = $n'
was=$(unclean)
check "nor the machine from turning off" eval "on 'bash /root/give-up.sh' && goes_off 90"
[ -z "$qemu" ] || shutdown
boot
mounted || fail "the array is not served after Docker gave up at a shutdown"
check "with the array stopped cleanly" eval 'now=$(unclean); echo "$was before, $now after"; [ "$now" = "$was" ] && said_before "Force shutdown daemon"'
# Not Docker's, and nobody knows whose: it is not taken away while the server goes on.
on 'mkdir /mnt/disk1/mine; mount -t tmpfs mine /mnt/disk1/mine; echo here > /mnt/disk1/mine/file'
check "what someone mounted in a disk is named as the array is asked to stop, and left alone" on 'timeout 40 paritas stop > /tmp/stop 2>&1; journalctl -b -u paritas -o cat --no-pager | grep "^not stopping" | tail -1 > /tmp/why; cat /tmp/stop /tmp/why; ! grep -q "^stopped" /tmp/stop && grep -q "something is mounted in it: /mnt/disk1/mine" /tmp/why && test "$(cat /mnt/disk1/mine/file)" = here && for i in $(seq 1 30); do mountpoint -q /mnt/user/media && exit; sleep 1; done; false'
on 'for i in $(seq 1 60); do docker inspect -f "{{.State.Running}}" sleeper-sleeper-1 2> /dev/null | grep -q true && break; sleep 1; done; mountpoint /mnt/disk1/mine'
was=$(unclean)
check "as the machine is turned off, it is released" goes_off 120
boot
mounted || fail "the array is not served after a shutdown with something mounted in a disk"
check "which is said, and the array was stopped cleanly" eval 'now=$(unclean); echo "$was before, $now after"; [ "$now" = "$was" ] && said_before "the system goes down: releasing /mnt/disk1/mine" | grep . && on "rmdir /mnt/disk1/mine"'
shutdown
}

# Virtual machines.
part_machines() {
boot
weblogin
csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
mounted || fail "the array is not served"
echo "== virtual machines"
check "they are off at first" on 'paritas vm list | grep -q "^machines   off" && ! paritas vm create probe 2> /dev/null'
check "turned on, on disk 1" on 'paritas vm enable --on disk1 | grep -q "are on" && paritas vm list | grep -q "^disks on   disk 1"'
check "one is made from the web page" eval "webpost /api/vms/save '{\"new\":true,\"spec\":{\"name\":\"probe\",\"cpus\":1,\"memory_mib\":128,\"disk_gib\":8,\"uefi\":false,\"nics\":[{\"network\":\"private\"}],\"autostart\":true}}' > $work/made.json; grep -q 'is made' $work/made.json || { cat $work/made.json; false; }"
check "its disk takes no space yet" on 'f=/mnt/disk1/vms/probe/disk.qcow2; qemu-img info $f | grep -q "virtual size: 8 GiB" && test $(du -k $f | cut -f1) -lt 2048'
check "it starts, in a unit of its own" on 'paritas vm start probe && systemctl is-active -q paritas-vm-probe.service && ! systemctl status paritas.service | grep -q qemu-system'
check "with next to nothing of the system" on 'p=$(systemctl show -P MainPID paritas-vm-probe.service) && grep -q "^CapEff:.*0000000000000002$" /proc/$p/status && ! nsenter -t $p -m sh -c "touch /etc/probe" 2> /dev/null'
# Its BIOS finds nothing on the disk and starts from the network: that is
# enough of a guest to ask for an address.
check "it gets an address on the private network, which the server knows" on 'for i in $(seq 1 90); do paritas vm list | grep -qE "^probe: running.* at 192\.168\.122\.[0-9]+" && exit 0; sleep 2; done; paritas vm list; ip neigh; networkctl status pvm0 --no-pager; exit 1'
check "the private network's traffic is let through beside Docker" on 'iptables -S FORWARD | grep -q -- "-i pvm0 -j ACCEPT"'
check "the server's own network is as it was" on 'paritas system show | grep -q enp0s3 && ! paritas system show | grep -q pvm && networkctl is-online 2> /dev/null; ip -4 route show default | grep -q enp0s3'
screen=$(webpost /api/vms/screen '{"name":"probe"}' | sed -n 's/.*"id":"\([0-9a-f]*\)".*/\1/p')
web "/api/console/output?id=$screen&from=0" -b $work/cookies --max-time 3 > $work/screen.bin || true
check "its screen opens on the web page" eval "head -c 11 $work/screen.bin | grep -q 'RFB 003.008'"
check "it is paused and goes on" on 'paritas vm pause probe && paritas vm list | grep -q "^probe: paused" && paritas vm resume probe && paritas vm list | grep -q "^probe: running"'
check "it cannot be changed or removed while it runs" on '! paritas vm set probe --cpus 1 2> /dev/null && ! paritas vm remove probe 2> /dev/null'
check "its power is cut" on 'paritas vm force-off probe && ! systemctl is-active -q paritas-vm-probe.service && ! ip -br link | grep -q "^pvmt"'
# A serial adapter in the test machine's last USB port, given to a machine:
# QEMU holds its node open then, and the server's own driver lets go of it.
has='ls -l /proc/$(systemctl show -P MainPID paritas-vm-probe.service)/fd 2> /dev/null | grep -o "/dev/bus/usb/[0-9/]*"'
driver='for d in /sys/bus/usb/devices/*; do [ "$(cat $d/serial 2> /dev/null)" = ZIG1 ] && basename "$(readlink -f $d/*:1.0/driver)"; done'
check "USB devices to give are listed, no disks or hubs among them" on 'paritas vm usb > /tmp/usb && grep -q "^0403:6001 .*serial ZIG1" /tmp/usb && ! grep -qiE "disk|hub|PARITASSTICK" /tmp/usb || { cat /tmp/usb; false; }'
check "the server has a driver for one" on "for i in \$(seq 1 10); do test \"\$($driver)\" = ftdi_sio && exit 0; sleep 1; done; $driver; exit 1"
check "it is given to a machine" on "paritas vm set probe --usb ZIG1 > /dev/null && paritas vm start probe && for i in \$(seq 1 20); do $has > /tmp/held && test \"\$($driver)\" != ftdi_sio && exit 0; sleep 1; done; $driver; journalctl -u paritas-vm-probe -n 20 --no-pager; exit 1"
check "and nothing else on USB" on 'systemctl show -p DeviceAllow paritas-vm-probe.service | grep -o "/dev/bus/usb/[0-9/]*" | sort -u > /tmp/allow; cmp /tmp/allow /tmp/held || { cat /tmp/allow /tmp/held; false; }'
monitor "device_del adapter"
check "pulled out, the machine goes on without it" on 'for i in $(seq 1 20); do journalctl -u paritas -b | grep -q "probe lost its USB device" && break; sleep 1; done; journalctl -u paritas -b | grep -q "probe lost its USB device" && paritas vm list | grep -q "^probe: running"'
monitor "device_add usb-serial,id=adapter,bus=xhci.0,port=8,chardev=adapter,serial=ZIG1,always-plugged=on"
check "plugged in again, it has it again, by its new node" on "for i in \$(seq 1 30); do $has > /tmp/now && ! cmp -s /tmp/now /tmp/held && exit 0; sleep 1; done; cat /tmp/held /tmp/now; journalctl -u paritas -n 20 --no-pager; exit 1"
check "the server has it back once the machine is off" on "paritas vm force-off probe > /dev/null && for i in \$(seq 1 20); do test \"\$($driver)\" = ftdi_sio && exit 0; sleep 1; done; $driver; exit 1"
check "it is taken from it" on 'paritas vm set probe --usb none > /dev/null && ! grep -q ZIG1 /boot/config/paritas/vms/probe.json'
check "one goes on the local network, with a link of its own" on 'paritas vm create onlan --bios --disk 1 --memory 64 --cpus 1 > /dev/null && paritas vm start onlan && ip -br link | grep -q "^pvml.*@enp0s" && paritas vm force-off onlan && paritas vm remove onlan --delete-disk && ! test -e /mnt/disk1/vms/onlan'
check "one has several network cards: on a VLAN, a trunk, and private" on 'paritas vm create cards --bios --disk 1 --memory 64 --cpus 1 --network lan,vlan=30 --network lan,trunk,model=intel --network private > /dev/null && paritas vm start cards && ip -d link show enp0s3.30 | grep -q "vlan protocol 802.1Q id 30" && [ $(ip -br link | grep -cE "^pvml.*@enp0s3(\.30)?@?") = 2 ] && ip -br link | grep -q "^pvml.*@enp0s3.30" && ip -br link | grep -q "^pvmt.*2 " && ip -d link show enp0s3 | grep -q PROMISC && paritas vm list | grep -A3 "^cards" | grep -q "now through enp0s3.30"'
check "and its links go with it" on 'paritas vm force-off cards && paritas vm remove cards --delete-disk > /dev/null; ip -br link; ! ip -br link | grep -q "^pvml"'
check "one with Secure Boot and a TPM starts, the TPM kept with its disk" on 'paritas vm create sec --secure --disk 1 --memory 256 --cpus 1 --network none > /dev/null && paritas vm start sec && pgrep -f "^/usr/bin/swtpm socket --tpm2" > /dev/null; for i in $(seq 1 20); do test -s /mnt/disk1/vms/sec/tpm/tpm2-00.permall && break; sleep 1; done; ls -la /mnt/disk1/vms/sec /mnt/disk1/vms/sec/tpm; test -s /mnt/disk1/vms/sec/tpm/tpm2-00.permall && test -s /mnt/disk1/vms/sec/uefi-vars-secure.fd || { journalctl -u paritas-vm-sec -n 20 --no-pager; false; }'
check "the TPM ends with it, and is there again" on 'paritas vm force-off sec > /dev/null; for i in $(seq 1 10); do pgrep -f "^/usr/bin/swtpm" > /dev/null || break; sleep 1; done; ! pgrep -f "^/usr/bin/swtpm" && paritas vm start sec > /dev/null && pgrep -f "^/usr/bin/swtpm" > /dev/null && paritas vm force-off sec > /dev/null && paritas vm remove sec --delete-disk > /dev/null && ! test -e /mnt/disk1/vms/sec'
check "one with UEFI starts too" on 'paritas vm create uefi --disk 1 --memory 128 --cpus 1 --network none > /dev/null && paritas vm start uefi && paritas vm force-off uefi && paritas vm remove uefi --delete-disk > /dev/null'
# The disc for Windows is 837 MiB, and the test has no internet: a small
# file in its place.
on 'd=/mnt/disk1/vms/.guest-tools; mkdir -p $d && head -c 1M /dev/zero > $d/virtio-win-0.1.302.iso; paritas vm create win --os windows --disk 1 --memory 128 --cpus 1 --network none' > /dev/null
check "the guest tools' disc goes in a running Windows machine's CD drive" on '! paritas vm tools win 2> /dev/null && paritas vm start win && paritas vm tools win && paritas vm list | grep -A3 "^win: running" | grep -q "disc is in its CD drive"'
check "and out again" on 'paritas vm tools win --eject && ! paritas vm list | grep -q "disc is in its CD drive"; r=$?; paritas vm force-off win > /dev/null; paritas vm remove win --delete-disk > /dev/null; rm -r /mnt/disk1/vms/.guest-tools; exit $r'
check "for Linux, the commands are given" on 'paritas vm tools probe | grep -q "apt-get install -y qemu-guest-agent"'
spare='s=$(paritas vm pci | sed -n "s/^\(0000:[0-9a-f:.]*\)  .*(1b36:000d)$/\1/p" | while read -r x; do paritas vm pci | grep -A3 "^$x" | sed 1d | sed "/^0000/,\$d" | grep -q "stays with" || echo "$x"; done)'
check "PCI devices to give are listed: not the disks' controller, nor the only way onto the network" on "$spare; test \$(echo \"\$s\" | grep -c 0000) = 1 && paritas vm pci | grep -q 'disks are behind it' && paritas vm pci | grep -q 'only way onto the network' || { paritas vm pci; ip -br address; false; }"
check "the array's disks cannot be given by hand" on 'x=$(paritas vm pci | grep -B3 "disks are behind it" | grep -o "^0000:[0-9a-f:.]*" | head -1); ! paritas vm set probe --pci "$x" 2> /dev/null'
check "a PCI device is given to a machine" on "$spare; paritas vm set probe --pci \$s > /dev/null && paritas vm start probe && basename \$(readlink /sys/bus/pci/devices/\$s/driver) | grep -q vfio-pci && paritas vm list | grep -q '^probe: running'"
check "in a sandbox that opens that one alone" on 'a=$(systemctl show -P DeviceAllow paritas-vm-probe.service); test "$(echo "$a" | grep -oE "/dev/vfio/[0-9]+" | sort -u | wc -l)" = 1 && test "$(echo "$a" | grep -oE "/dev/vfio/[^ ;]+" | sort -u | wc -l)" = 2 || { echo "$a"; false; }'
check "and the server has it back once the machine is off" on "$spare; paritas vm force-off probe; for i in \$(seq 1 20); do basename \$(readlink /sys/bus/pci/devices/\$s/driver) | grep -q xhci && break; sleep 1; done; basename \$(readlink /sys/bus/pci/devices/\$s/driver) | grep -q xhci && paritas vm set probe --pci none > /dev/null"
check "a disc image outside the shares is refused" on '! paritas vm set probe --iso /etc/shadow 2> /dev/null'

check "a file Compose refuses is not taken" eval "! echo 'services: [' | on 'paritas compose set broken -' 2> /dev/null && on '! test -e /etc/paritas/compose/broken'"
on 'printf "services:\n  a:\n    image: paritas-test:1\n    command: /usr/bin/sleep 9999\n    stop_signal: KILL\n    ports: [\"53:53/udp\"]\n    volumes: [\"/mnt/user/papers/in/new:/in\"]\n" | paritas compose set papers - > /dev/null'
idle='for i in $(seq 1 60); do paritas compose list | grep "^papers" | grep -q "under way" || break; sleep 1; done'
check "a project that names a share there is none of is not started, which it says" on "$idle; paritas compose list | grep -A1 '^papers: 0 of 0' | grep -q 'there is no share papers' && ! test -e /mnt/user/papers || { paritas compose list; ls /mnt/user; false; }"
check "with the share it is, also on port 53" on "paritas share create papers > /dev/null && paritas compose up papers > /dev/null && $idle; paritas compose list | grep -q '^papers: 1 of 1' && docker port papers-a-1 | grep -q ':53$' || { paritas compose list; ss -lnup; false; }"
check "its folder is for all who may use the share" on 'test "$(stat -c "%a %u %G" /mnt/user/papers/in/new)" = "2775 0 users" || { stat /mnt/user/papers/in/new; false; }'
on 'printf "services:\n  b:\n    image: paritas-test:1\n    command: /usr/bin/sleep 9999\n    ports: [\"443:443\"]\n" | paritas compose set taken - > /dev/null; for i in $(seq 1 60); do paritas compose list | grep "^taken" | grep -q "under way" || break; sleep 1; done'
check "a port that is taken is told of in plain words" on 'paritas compose list | grep -q "port 443 is used already, by Paritas.s own web page" || { paritas compose list; false; }'
on 'paritas compose remove papers; paritas compose remove taken; paritas share remove papers --delete-files' > /dev/null 2>&1
check "names are looked up without a port 53 of the server's own" on 'grep -q "^hosts:.*files.*resolve" /etc/nsswitch.conf && ! ss -lnutp | grep systemd-resolve | grep -q ":53 " && ! grep -q "127\.0\.0\.5" /etc/resolv.conf && test "$(getent hosts $(hostname) | wc -l)" -ge 1'
check "Docker's links are not listed as wired interfaces" on '! paritas system show | grep -qE "^ *(docker0|veth)"'
# The stop and the start of its unit must not wait for each other.
check "a stop while a machine starts does not hang" on 'hung=0; most=0; for w in 0 0.03 0.06 0.1 0.15 0.2 0.3 0.5; do for i in $(seq 1 60); do paritas vm list 2> /dev/null | grep -q "^probe: running" && break; sleep 1; done; paritas vm force-off probe > /dev/null 2>&1; sleep 1
    a=$(date +%s); paritas vm start probe > /dev/null 2>&1 & sleep $w; systemctl stop --no-block paritas; for i in $(seq 1 420); do case $(systemctl show -P ActiveState paritas) in inactive | failed) break ;; esac; [ $i != 15 ] || { pgrep -ax systemd-run && { hung=$((hung + 1)); pkill -x systemd-run; }; systemctl kill -s KILL paritas-vm-probe 2> /dev/null; }; sleep 1; done; wait
    t=$(($(date +%s) - a)); echo "after $t s"; [ $t -le $most ] || most=$t; systemctl reset-failed paritas; systemctl start paritas; done; echo "$hung of 8 hung, $most s at most"
  for i in $(seq 1 60); do paritas vm list 2> /dev/null | grep -q "^probe: running" && paritas compose list 2> /dev/null | grep -q "1 of 1 container(s) running" && break; sleep 2; done; paritas vm force-off probe > /dev/null; test $hung = 0 && test $most -le 80'
check "a machine runs as the array stops" on 'paritas vm start probe && paritas vm list | grep -q "^probe: running"'
check "what it takes is told" on 'for i in $(seq 1 10); do paritas vm list | grep -qE "^  uses [0-9.]+% of the processor, [0-9.]+ [KMG]iB" && exit; sleep 1; done; paritas vm list; false'
check "stopping the array stops Docker first" on 'paritas stop | grep -q stopped && ! systemctl is-active -q docker.service && ! mountpoint -q /mnt/disk1'
check "and the machine, cut off as it ignored its power button, which is told" on '! systemctl is-active -q paritas-vm-probe.service && paritas notify list | grep -q "probe was cut off"'
check "starting it starts Docker and the project again" on 'paritas start > /dev/null; for i in $(seq 1 60); do paritas compose list 2> /dev/null | grep -q "1 of 1 container(s) running" && exit 0; sleep 2; done; exit 1'
check "and the machine set to start with it" on 'for i in $(seq 1 30); do paritas vm list | grep -q "^probe: running" && exit; sleep 2; done; exit 1'
shutdown
boot
mounted || fail "the array is not served after a shutdown with a machine running"
check "at a shutdown the server ends the machine, and nothing before it" on 'n=$(paritas notify list | grep -c "probe was cut off"); echo "$n times"; test $n -ge 2 && ! paritas notify list | grep -B3 -A3 "probe was cut off" | grep -q "not stopped cleanly"; r=$?; for i in $(seq 1 30); do paritas vm list | grep -q "^probe: running" && break; sleep 2; done; exit $r'
check "with a machine running and the server killed, it goes off too" killed_off 90
boot
mounted || fail "the array is not served after its server was killed at a shutdown"
on 'for i in $(seq 1 30); do paritas vm list | grep -q "^probe: running" && break; sleep 2; done; paritas compose list | head -2'
check "it is removed" on 'paritas vm force-off probe && paritas vm remove probe --delete-disk > /dev/null && paritas vm disable > /dev/null'
# A stick written from the image file has a partition of the image's
# size, too small for Docker's image: refused, and Docker stays where it
# was. One written by paritas-usb (usb-tool-test.sh) fills an 8 GB stick:
# Docker moves there.
if [ "$(on 'df -B1 --output=avail /boot | tail -1')" -lt $((5 << 30)) ]; then
  check "Docker's data is not moved to a boot USB stick too small" on '! paritas docker enable --on usb 2> /tmp/usb.err && grep -q "stays where it was" /tmp/usb.err && ! test -e /boot/docker.img && systemctl is-active -q docker.service && paritas docker show | grep -q "^data on    disk 1"'
else
  check "Docker's data moves to the boot USB stick, in an image of its own" on 'paritas docker enable --on usb | grep -q started && test -f /boot/docker.img && mountpoint -q /run/paritas/docker && docker info --format "{{.DockerRootDir}}" | grep -qx /run/paritas/docker/docker && paritas docker show | grep -q "^data on    the boot stick"'
fi
check "auto puts it on a data disk, and keeps it" on 'paritas docker enable --on auto | grep -q started && d=$(paritas docker show | sed -n "s/^data on    auto: disk \([0-9]\).*/\1/p") && test -n "$d" && grep -q "\"chosen\": $((d - 1))" /boot/config/paritas/docker.json && grep -q "/mnt/disk$d/.paritas/docker" /etc/docker/daemon.json'
check "and back on disk 1, its project running" on 'paritas docker enable --on disk1 | grep -q started && for i in $(seq 1 60); do paritas compose list 2> /dev/null | grep -q "1 of 1 container(s) running" && exit 0; sleep 2; done; exit 1'
check "the project and Docker's settings are on the stick" on 'test -s /boot/config/paritas/compose/sleeper/compose.yaml && grep -q "\"enabled\": true" /boot/config/paritas/docker.json'

shutdown
}

# A second copy of what matters, a safer way in, and what is kept of the
# machine itself.
# Every included stack, run for real: only with STACKS, what stacks.mjs writes, as it takes an
# hour, the internet and 30 GB of room; STACKS_ONLY names some. What it says is read by someone.
part_stacks() {
echo "== the included stacks"
truncate -s 26G $work/big.img
more+=(-device virtio-scsi-pci,id=bigs,addr=0x12 -drive if=none,id=big,format=raw,discard=unmap,file=$work/big.img
  -device scsi-hd,bus=bigs.0,drive=big,serial=BIG)
boot
served || fail "the array is not served"
on 'paritas docker show | head -5; paritas cache show | head -5; paritas cache remove --force'
check "a large cache, with Docker's data on it" on 'paritas cache set /dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_BIG --erase && paritas docker enable --on cache && for i in $(seq 1 60); do docker info -f "{{.DockerRootDir}}" 2> /dev/null | grep -q ^/mnt/cache && exit 0; sleep 2; done; paritas docker show; exit 1'
on 'cat > /root/stacks.json' < "$STACKS"
on 'cat > /root/stacks.py' < "$(dirname "$0")/stacks.py"
on "python3 /root/stacks.py /root/stacks.json ${STACKS_ONLY:-}" | tee $work/stacks.txt
check "every included stack was run" grep -q '^DONE' $work/stacks.txt
shutdown
}

part_copies() {
echo "== kernel options, and the machine's identity"
# Two disks for a cache that mirrors itself: on a controller that lets them be
# pulled out, out of the way of the network interfaces' places.
for d in A B; do truncate -s 3G $work/mirror$d.img; done
mirrored() { # A or B
  # Not a -drive: that is forgotten once its disk is pulled out.
  more+=(-blockdev "driver=raw,node-name=mir$1,discard=unmap,file.driver=file,file.filename=$work/mirror$1.img"
    -device "scsi-hd,id=mirror$1,bus=mirrors.0,drive=mir$1,serial=MIR$1")
}
more=(-device virtio-scsi-pci,id=mirrors,addr=0x12)
mirrored A; mirrored B
boot
mounted || fail "the array is not served"
weblogin || fail "log in to the web page"
csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
check "the machine has the same ID at each start, from the stick" on 'grep -qx "$(cat /etc/machine-id)" /boot/config/state/machine-id && grep -q "systemd.machine_id=$(cat /etc/machine-id)" /proc/cmdline'
machine=$(on 'cat /etc/machine-id')
check "options Paritas starts by are refused" on '! paritas system set --kernel-options "init=/bin/sh" 2> /tmp/err && grep -q "Paritas starts by it" /tmp/err'
check "kernel options are kept for the next start" on 'paritas system set --kernel-options "usb-storage.quirks=152d:0578:u  usbcore.autosuspend=-1" > /dev/null && paritas system show | grep "^kernel" | grep -q "from the next start on" && ! grep -q 152d /proc/cmdline && grep -aq "^paritas_options_try=1" /boot/EFI/paritas/grubenv'
shutdown
boot
mounted || fail "the array is not served"
check "the system starts with them, as they were written" on 'grep -q " usb-storage.quirks=152d:0578:u usbcore.autosuspend=-1" /proc/cmdline && grep -q 152d:0578:u /sys/module/usb_storage/parameters/quirks'
check "and with the ID it had" on "grep -qx $machine /etc/machine-id"
check "and they keep their place" on 'paritas system show | grep "^kernel" | grep -q "in use" && ! grep -aq "^paritas_options_try" /boot/EFI/paritas/grubenv'
shutdown
# As if the system had not come up with them the last time.
mcopy -n -i $work/stick.img@@1M ::/EFI/paritas/grubenv $work/grubenv
python3 - $work/grubenv <<'END'
import sys
p = sys.argv[1]
t = open(p, "rb").read().rstrip(b"#") + b"paritas_options_try=2\n"
open(p, "wb").write(t.ljust(1024, b"#"))
END
mcopy -o -i $work/stick.img@@1M $work/grubenv ::/EFI/paritas/grubenv
boot
mounted || fail "the array is not served"
check "options the system did not come up with are left out" on '! grep -q 152d /proc/cmdline && paritas system show | grep "^kernel" | grep -q "left out"'
check "which is told" on 'paritas notify list | grep -q "kernel options were left out"'
check "and they go" on 'paritas system set --kernel-options none > /dev/null && ! paritas system show | grep -q "^kernel" && ! grep -aq "^paritas_options" /boot/EFI/paritas/grubenv && ! test -e /boot/config/kernel-options'
weblogin || fail "log in to the web page"
csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)

echo "== users, and a disk with data nobody knows"
check "users' numbers are above those of others" on 'test "$(id -u tuser)" -ge 3000'
check "a removed user's number is not given again" on 'for u in gone next; do echo "user pass" | paritas user add $u --stdin > /dev/null; id -u $u; [ $u = next ] || paritas user remove $u > /dev/null; done > /tmp/ids; test "$(sed -n 2p /tmp/ids)" -gt "$(sed -n 1p /tmp/ids)" && grep -qx "$(sed -n 2p /tmp/ids)" /boot/config/users/numbers && paritas user remove next > /dev/null || { cat /tmp/ids; false; }'
check "an array disk without a filesystem is empty" on 'paritas status | grep -E "^ *disk 3 .*no filesystem"'
check "one with other data is not" on 'head -c 64K /dev/urandom | dd of=/dev/ublkb2 bs=64K conv=fsync status=none && paritas stop > /dev/null && paritas start > /dev/null; for i in $(seq 1 60); do paritas status | grep -qE "^ *disk 3 .*data that is not known" && exit 0; sleep 2; done; paritas status; exit 1'
check "and is formatted only if that is asked for" on '! paritas format disk3 --yes 2> /tmp/err && grep -q "not empty" /tmp/err && paritas format disk3 --yes --erase > /dev/null && findmnt -no FSTYPE /mnt/disk3 | grep -q xfs || { cat /tmp/err; false; }'
mounted || fail "the array is not served"

echo "== a scheduled check in its hours"
cat > $work/hours << 'END'
f=/var/lib/paritas/parity-checks.json
h() { date -d "$1" +%H:%M; }
checking() { paritas status | grep "^check" | grep -q "% of "; }
wrong() { echo "$1"; paritas status; exit 1; }
# Due for long, with its hours an hour away.
paritas check --every 30 --hours "$(h "+1 hour")-$(h "+2 hours")" > /dev/null
systemctl stop paritas
sed -i 's/"next_due": [0-9a-z]*/"next_due": 5/' $f
systemctl start paritas
for i in $(seq 1 90); do mountpoint -q /mnt/user/media && break; sleep 1; done
sleep 10
checking && wrong "it began outside its hours"
paritas check --hours "$(h "-1 hour")-$(h "+1 hour")" > /dev/null
for i in $(seq 1 100); do checking && break; sleep 0.2; done
checking || wrong "it did not begin in its hours"
paritas check --hours "$(h "+1 hour")-$(h "+2 hours")" > /dev/null
sleep 3
paritas status | grep "^check" | grep -q "waiting: for its hours" || wrong "it does not wait"
paritas check --resume | grep -q "goes on now" || wrong "it does not go on"
sleep 1
paritas status | grep "^check" | grep -q waiting && wrong "it waits still"
exit 0
END
sshed 'cat > /run/hours' < $work/hours
# Slowed, or it would be through before it could be paused.
for d in 1 2 3 4; do monitor "block_set_io_throttle d$d 0 0 30000000 0 0 0"; done
check "a check that is due begins in its hours, pauses after them, and goes on if told to" on 'bash /run/hours'
for d in 1 2 3 4; do monitor "block_set_io_throttle d$d 0 0 0 0 0 0"; done
check "it is one of the schedule, and finds nothing wrong" on 'for i in $(seq 1 240); do paritas status | grep -q "^check  *last finished just now: 0 mismatched" && break; sleep 1; done; paritas status | grep "^check  *last finished just now: 0 mismatched" && paritas notify list | grep -q "A scheduled parity check started" && paritas check --hours any > /dev/null'
mounted || fail "the array is not served"

echo "== erasing"
# Disk 6 is in no array, and nothing of the test needs what is on it. Its name
# is one the kernel may give to another disk: always from its serial number.
spare='d6=$(readlink -f "$(ls /dev/disk/by-id/usb-QEMU_QEMU_HARDDISK_*-7-0:0 | grep -v part | head -1)"); '
check "a disk that is not in the array gets a partition and a filesystem" on "$spare"'test -b $d6 && dd if=/dev/zero of=$d6 bs=1M count=4 conv=fsync status=none && printf "label: gpt\n,64M\n,\n" | sfdisk -q $d6 && udevadm settle && p=$(lsblk -lnpo NAME $d6 | sed -n 2p) && mkfs.ext4 -q -F $p && blkid -p $p | grep -q ext4 && echo $p > /run/part6'
check "mounted, it is not erased" on "$spare"'mkdir -p /run/mnt6 && mount $(cat /run/part6) /run/mnt6 && ! paritas erase $d6 --confirm $d6 2> /tmp/err && grep -q "in use: mounted at /run/mnt6" /tmp/err && umount /run/mnt6 || { cat /tmp/err; umount /run/mnt6; false; }'
check "nor without its name, nor with another" on "$spare"'! paritas erase $d6 < /dev/null 2> /tmp/err && grep -q -- "--confirm" /tmp/err && ! paritas erase $d6 --confirm /dev/sdzz 2> /tmp/err && grep -q "to confirm" /tmp/err && blkid -p $(cat /run/part6) | grep -q ext4'
check "it is blank after it is erased, and its old filesystem does not come back" on "$spare"'paritas erase $d6 --confirm $d6 | grep -q "blank now" && ! blkid -p $d6 && test $(lsblk -lno NAME $d6 | wc -l) = 1 && printf "label: gpt\n,64M\n,\n" | sfdisk -q $d6 && udevadm settle && ! blkid -p $(cat /run/part6) | grep -q ext4 && paritas erase $d6 --confirm $d6 > /dev/null; ! paritas erase $d6 --confirm $d6 2> /tmp/err && grep -q "blank already" /tmp/err'
check "a disk of the array, the cache and the stick are not erased" on 'c=$(findmnt -no SOURCE /mnt/cache | head -1); for d in $(paritas status | sed -n "s/^ *\(disk [0-9]\|parity P\) .*\(\/dev\/sd[a-z]*\).*/\2/p") ${c:+$(lsblk -npo PKNAME $c)} $(lsblk -npo PKNAME $(findmnt -no SOURCE /boot)); do ! paritas erase $d --confirm $d > /tmp/err 2>&1 || { echo "erased $d"; exit 1; }; cat /tmp/err; done; ! paritas erase P --confirm P 2> /dev/null; for d in $(paritas status | sed -n "s/^ *\(disk [0-9]\|parity P\) .*\(\/dev\/sd[a-z]*\).*/\2/p"); do paritas scan | grep -q "^$d.* array " || exit 1; done'
check "a data disk's filesystem in use by a program is not" on 'echo keep > /mnt/disk3/held; sleep 60 < /mnt/disk3/held & p=$!; ! paritas erase disk3 --confirm disk3 2> /tmp/err; r=$?; kill $p; grep -q "in use by" /tmp/err && test $r = 0 && findmnt -no FSTYPE /mnt/disk3 | grep -q xfs && test "$(cat /mnt/disk3/held)" = keep || { cat /tmp/err; false; }'
check "it is erased, and formatted anew" on 'paritas erase disk3 --confirm disk3 | grep -q "format it anew" && ! mountpoint -q /mnt/disk3 && paritas status | grep -E "^ *disk 3 .*no filesystem" && paritas format disk3 --yes --filesystem ext4 > /dev/null && findmnt -no FSTYPE /mnt/disk3 | grep -q ext4 && ! test -e /mnt/disk3/held && paritas erase disk3 --confirm disk3 > /dev/null && paritas format disk3 --yes > /dev/null && findmnt -no FSTYPE /mnt/disk3 | grep -q xfs'
check "and parity agrees with it" on 'paritas check > /dev/null; for i in $(seq 1 240); do paritas status | grep -q "^check  *last finished just now: 0 mismatched" && exit 0; sleep 1; done; paritas status; exit 1'
mounted || fail "the array is not served"

echo "== two-step login, and the Console off"
post2 /api/two-step/new '{}' > $work/two.json
secret=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["secret"])' $work/two.json)
check "two-step login is turned on with an app's code" eval "post2 /api/two-step/on '{\"password\":\"web test pass\",\"secret\":\"$secret\",\"code\":\"$(code $secret)\"}' > $work/codes.json && grep -q '\"codes\"' $work/codes.json || { cat $work/codes.json; date; on date; false; }"
try() { web /api/login -c $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d "{\"password\":\"web test pass\"${1:+,\"code\":\"$1\"}}" > $work/login.json; }
check "the password alone is not enough then" eval "try; grep -q code_needed $work/login.json && ! grep -q csrf $work/login.json"
check "with the next code it is" eval "try $(code $secret 1); grep -q csrf $work/login.json || { cat $work/login.json; false; }"
recovery=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["codes"][0])' $work/codes.json)
check "a recovery code logs in once" eval "try $recovery; grep -q csrf $work/login.json && try $recovery; ! grep -q csrf $work/login.json"
check "it is kept on the stick, without the codes" on "test -s /boot/config/paritas/web-password.two-step && ! grep -q '$recovery' /boot/config/paritas/web-password.two-step"
check "the server's own console turns it off" on 'paritas web-password --two-step-off | grep -q "is off"'
sleep 61
weblogin || fail "log in to the web page"
csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
check "the Console is turned off" eval "webpost /api/console/switch '{\"off\":true}' | grep -q 'is off' && webpost /api/console/open '{\"cols\":80,\"rows\":24}' | grep -q 'turned off'"
check "and on again with the password only" eval "! webpost /api/console/switch '{\"off\":false,\"password\":\"x\"}' | grep -q 'is on' && webpost /api/console/switch '{\"off\":false,\"password\":\"web test pass\"}' | grep -q 'is on' && webpost /api/console/open '{\"cols\":80,\"rows\":24}' | grep -q '\"id\"'"

echo "== transfers on a schedule"
on 'useradd -m -d /srv/xfer -s /bin/bash xfer && echo "xfer:x fer pass" | chpasswd
  ssh-keygen -q -t ed25519 -N "" -f /run/xfer-key && $(command -v sshd) -f /dev/null -h /run/xfer-key -p 2222 -o ListenAddress=127.0.0.1 -o PidFile=/run/xfer.pid -o PasswordAuthentication=yes -o KbdInteractiveAuthentication=no -o UsePAM=no -o Subsystem="sftp internal-sftp"
  mkdir -p "/mnt/user/media/to copy/deep" && echo one > "/mnt/user/media/to copy/a.txt" && echo two > "/mnt/user/media/to copy/deep/b.txt"'
webpost /api/transfers/identify '{"host":"127.0.0.1","port":2222}' > $work/hostkeys.json
keys=$(python3 -c 'import json, sys; print(json.dumps(json.load(open(sys.argv[1]))["host_keys"]["keys"]))' $work/hostkeys.json)
remote='"remote":{"protocol":"sftp","host":"127.0.0.1","port":2222,"user":"xfer","host_keys":'$keys'}'
at=$(on 'date -d "+2 minutes" +%H:%M')
check "one is scheduled, its password kept and not shown" eval "webpost /api/transfers/plan '{\"name\":\"Copies\",\"at\":\"$at\",\"transfer\":{$remote,\"password\":\"x fer pass\",\"direction\":\"put\",\"remote_path\":\"/srv/xfer/copies\",\"place\":\"share/media\",\"path\":\"to copy\",\"all\":true,\"existing\":\"newer\"}}' | grep -q 'is done every day' && on 'grep -q \"x fer pass\" /boot/config/paritas/transfer-plans.json' && web /api/transfers -b $work/cookies > $work/plans.json && grep -q '\"password_kept\":true' $work/plans.json && ! grep -q 'x fer' $work/plans.json"
check "it is done at its time" on 'for i in $(seq 1 100); do paritas transfers show | grep -q "^  done .*: 2 files copied" && break; sleep 2; done; paritas transfers show; grep -qx one /srv/xfer/copies/a.txt && grep -qx two /srv/xfer/copies/deep/b.txt && paritas transfers show | grep -q "next in 1 day"'
check "done again, only what is new is copied" on 'echo three > "/mnt/user/media/to copy/c.txt"; paritas transfers run Copies > /dev/null; for i in $(seq 1 30); do paritas transfers show | grep -q ": 1 file copied" && break; sleep 1; done; grep -qx three /srv/xfer/copies/c.txt'
check "the server's settings are sent the same way" eval "webpost /api/transfers/plan '{\"name\":\"Settings\",\"what\":\"settings\",\"at\":\"04:00\",\"days\":[0,3],\"transfer\":{$remote,\"password\":\"x fer pass\",\"direction\":\"put\",\"remote_path\":\"/srv/xfer/settings\",\"place\":\"\"}}' | grep -q 'every Monday and Thursday at 04:00' && on 'paritas mirror key > /dev/null 2>&1; ls /boot/config/paritas/mirror-key.json > /dev/null && paritas transfers run Settings > /dev/null; f=/srv/xfer/settings/paritas-settings-\$(date +%A | tr A-Z a-z).tar; for i in \$(seq 1 30); do test -s \$f && break; sleep 1; done; sleep 1; tar -tf \$f | grep -qx config/paritas/shares.json && ! tar -tf \$f | grep mirror-key && ! ls -d /run/paritas/transfer-* 2> /dev/null'"
on 'kill $(cat /run/xfer.pid)'
check "one that fails is told of, with why" on 'paritas transfers run Copies > /dev/null; for i in $(seq 1 60); do paritas notify list | grep -q "The transfer Copies failed" && break; sleep 1; done; paritas transfers show | grep "FAILED .*refuses connections" && paritas notify list | grep -q "The transfer Copies failed"'
check "and they are removed" on 'paritas transfers remove Copies > /dev/null && paritas transfers remove Settings > /dev/null && ! grep -q "x fer pass" /boot/config/paritas/transfer-plans.json; userdel -rf xfer 2> /dev/null; rm -r /run/xfer-key*; paritas transfers show | grep -q "none on a schedule"'

echo "== Time Machine"
check "a public share is not for Time Machine" on '! paritas share set macs --smb public --time-machine on 2> /tmp/err && grep -q "secure or private" /tmp/err'
check "a private one is, up to a size" on 'paritas share set macs --smb private --smb-write tuser --time-machine 5 > /dev/null && testparm -s 2> /dev/null > /tmp/conf && sed -n "/^\[macs\]/,/^\[/p" /tmp/conf > /tmp/macs && grep -qi "fruit:time machine = yes" /tmp/macs && grep -qi "fruit:time machine max size = 5G" /tmp/macs && ! grep -q "fruit" <(sed "/^\[macs\]/,/^$/d" /tmp/conf) || { cat /tmp/conf; false; }'
check "its user writes to it" smbclient -p $smb_port -U 'tuser%user pass' //127.0.0.1/macs -c 'put /etc/hostname a.txt; get a.txt /dev/null'
check "Macs are told of it" on 'for i in $(seq 1 20); do journalctl -b -u avahi-daemon | grep -q "paritas-time-machine.service) successfully established" && exit 0; sleep 1; done; cat /etc/avahi/services/paritas-time-machine.service; journalctl -b -u avahi-daemon | tail; exit 1'
check "until it is not" on 'paritas share set macs --time-machine off > /dev/null && ! test -e /etc/avahi/services/paritas-time-machine.service && ! grep -q fruit /etc/samba/paritas-shares.conf'

echo "== a cache on two disks"
mira=/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_MIRA mirb=/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_MIRB
on 'paritas share set media --cache no > /dev/null; paritas cache mover start > /dev/null; sleep 5; paritas cache remove --force' > /dev/null || fail "remove the cache there was"
check "it is made on both" on "test -b $mira || ls /dev/disk/by-id; paritas cache set $mira --mirror $mirb > /dev/null && findmnt -no FSTYPE /mnt/cache | grep -qx btrfs && btrfs filesystem df /mnt/cache | grep -q '^Data, RAID1' && test \$(paritas cache show | grep -c 'has everything') = 2 || { paritas cache show; false; }"
not_offered() {
  web /api/disks -b $work/cookies > $work/disks.json
  grep -q '"path"' $work/disks.json || { cat $work/disks.json; return 1; }
  local d
  for d in $mira $mirb; do
    ! grep -q "\"$(on "readlink -f $d")\"" $work/disks.json || { cat $work/disks.json; return 1; }
  done
}
check "neither is offered for something else" not_offered
check "a share writes to it" on 'paritas share set media --cache only > /dev/null && head -c 200M /dev/urandom > /mnt/user/media/mirrored.bin && cd /mnt/user/media && sha256sum mirrored.bin > /boot/config/mirrored.sum && sync'
monitor "device_del mirrorB"
check "one is pulled out: the cache goes on, and it is told" on 'for i in $(seq 1 60); do paritas notify list | grep -q "The cache is on one disk only" && break; sleep 1; done; paritas notify list | grep -q "The cache is on one disk only" && paritas cache show | grep "^mirror" | grep -q "does not have everything" && head -c 100M /dev/urandom > /mnt/user/media/alone.bin && cd /mnt/user/media && sha256sum alone.bin >> /boot/config/mirrored.sum && sync'
check "and which half is behind is on the stick" on 'grep -q "\"stale\"" /boot/config/paritas/shares.json'
shutdown
# The half that missed the last files, alone: it must not be used.
kept=("${more[@]}")
more=(-device virtio-scsi-pci,id=mirrors,addr=0x12); mirrored B
boot
served || fail "the array is not served"
check "the half that is behind is not used alone" on 'for i in $(seq 1 40); do paritas cache show 2> /dev/null | grep -q "missed the last changes" && exit 0; sleep 2; done; paritas cache show; exit 1'
check "nor touched" on '! mountpoint -q /mnt/cache && test "$(blkid -o value -s TYPE '"$mirb"'-part1)" = btrfs'
shutdown
more=("${kept[@]}")
boot
served || fail "the array is not served"
check "with both back, the one behind is filled again" on 'for i in $(seq 1 90); do test $(paritas cache show 2> /dev/null | grep -c "has everything") = 2 && ! paritas cache show | grep -qE "copying|putting" && exit 0; sleep 2; done; paritas cache show; journalctl -u paritas -b | grep -i mirror; exit 1'
check "all of it is on both" on '! btrfs filesystem df /mnt/cache | grep -v GlobalReserve | grep -q single && btrfs scrub start -B /mnt/cache | grep -q "no errors found" && cd /mnt/user/media && sha256sum -c --quiet /boot/config/mirrored.sum && ! grep -q "\"stale\"" /boot/config/paritas/shares.json'
check "which is told" on 'paritas notify list | grep -q "The cache is mirrored"'
monitor "device_del mirrorA"
check "then the other may go" on 'for i in $(seq 1 60); do paritas cache show | grep "^mirror" | grep -q "does not have everything" && break; sleep 1; done; echo 3 > /proc/sys/vm/drop_caches; cd /mnt/user/media && sha256sum -c --quiet /boot/config/mirrored.sum'
monitor "device_add scsi-hd,id=mirrorA,bus=mirrors.0,drive=mirA,serial=MIRA"
check "and, plugged in again, is filled while all runs" on 'for i in $(seq 1 90); do test $(paritas cache show 2> /dev/null | grep -c "has everything") = 2 && ! paritas cache show | grep -qE "copying|putting" && break; sleep 2; done; paritas cache show; test $(paritas cache show | grep -c "has everything") = 2 && cd /mnt/user/media && sha256sum -c --quiet /boot/config/mirrored.sum'
check "its files go to the array, and it is no cache any more" on 'paritas share set media --cache no > /dev/null; paritas cache mover start > /dev/null; for i in $(seq 1 90); do paritas cache remove > /dev/null 2>&1 && break; sleep 1; done; ! paritas cache show | grep -q "^cache" && cd /mnt/user/media && sha256sum -c --quiet /boot/config/mirrored.sum'
check "a Btrfs cache on one disk is mirrored later" on 'paritas cache set '"$mira"' --filesystem btrfs --erase > /dev/null && btrfs filesystem df /mnt/cache | grep -q "^Data, single" && ! paritas cache mirror '"$mirb"' 2> /dev/null && paritas cache mirror '"$mirb"' --erase > /dev/null; for i in $(seq 1 60); do test $(paritas cache show | grep -c "has everything") = 2 && ! paritas cache show | grep -qE "copying|putting" && break; sleep 1; done; btrfs filesystem df /mnt/cache | grep -q "^Data, RAID1" && ! btrfs filesystem df /mnt/cache | grep -v GlobalReserve | grep -q single || { paritas cache show; btrfs filesystem df /mnt/cache; false; }'

check "Docker's data goes on the cache, its projects' folders too" on 'paritas docker enable --on cache | grep -q started && docker info --format "{{.DockerRootDir}}" | grep -qx /mnt/cache/.paritas/docker && test -d /mnt/cache/appdata && paritas docker show | grep -q "^data on    the cache"'
check "whose share stays there, and the mover leaves them" on 'echo kept > /mnt/cache/appdata/kept.txt; for i in $(seq 1 15); do test -e /mnt/user/appdata/kept.txt && break; sleep 1; done; test -e /mnt/user/appdata/kept.txt && paritas cache show | grep -q "^shares.*appdata (only)" && paritas cache mover start > /dev/null; sleep 8; test -e /mnt/cache/appdata/kept.txt && ! ls /mnt/disk*/appdata/kept.txt 2> /dev/null'
check "the cache is not given up meanwhile" on '! paritas cache remove --force 2> /tmp/err && grep -q "Docker keeps its data on the cache" /tmp/err && mountpoint -q /mnt/cache'
check "and Docker goes back to a disk" on 'paritas docker enable --on disk1 | grep -q started && docker info --format "{{.DockerRootDir}}" | grep -qx /mnt/disk1/.paritas/docker && rm /mnt/cache/appdata/kept.txt'

echo "== a machine from an image"
on 'cd /mnt/user/media && head -c 40M /dev/urandom > /tmp/a.img && truncate -s 100M /tmp/a.img && qemu-img convert -f raw -O vmdk /tmp/a.img "Old Server.vmdk" && qemu-img create -q -f qcow2 -b /etc/shadow -F raw evil.qcow2 && cp evil.qcow2 evil.img; paritas vm enable --on disk1 > /dev/null'
check "an image that names another file of the server is refused" on '! paritas vm create evil --image /mnt/user/media/evil.qcow2 --network none 2> /tmp/err && grep -q "needs other files" /tmp/err && ! test -e /mnt/disk1/vms/evil || { cat /tmp/err; false; }'
check "also under a name that hides what it is" on 'paritas vm create evil --image /mnt/user/media/evil.img --disk 1 --memory 64 --cpus 1 --network none > /dev/null; for i in $(seq 1 30); do test -f /mnt/disk1/vms/evil/disk.qcow2 && break; sleep 1; done; ! qemu-img info /mnt/disk1/vms/evil/disk.qcow2 | grep -q "backing file"; r=$?; paritas vm remove evil --delete-disk > /dev/null; exit $r'
check "one outside the shares is refused" on '! paritas vm create evil --image /etc/x.img 2> /dev/null'
check "a machine's disk is copied from an image" on 'paritas vm create old --image "/mnt/user/media/Old Server.vmdk" --disk 2 --memory 64 --cpus 1 --bios --network none | grep -q "being copied" && for i in $(seq 1 60); do test -f /mnt/disk1/vms/old/disk.qcow2 && break; sleep 1; done; qemu-img compare -f raw -F qcow2 /tmp/a.img /mnt/disk1/vms/old/disk.qcow2 | grep -q identical && qemu-img info /mnt/disk1/vms/old/disk.qcow2 | grep -q "virtual size: 2 GiB" && test -f "/mnt/user/media/Old Server.vmdk" || { paritas vm list; ls -la /mnt/disk1/vms/old; journalctl -b | grep vm-copy | tail; false; }'
check "and starts" on 'for i in $(seq 1 20); do paritas vm start old > /dev/null 2>&1 && break; sleep 1; done; paritas vm list | grep -q "^old: running" && paritas vm force-off old > /dev/null; paritas vm remove old --delete-disk > /dev/null; paritas vm disable > /dev/null; rm -f /mnt/user/media/evil.* "/mnt/user/media/Old Server.vmdk"'

if [ -n "${PEBBLE:-}" ]; then
  echo "== a certificate gotten"
  # An authority of the test's own, which believes that the domain is ours,
  # and a DNS provider that only writes down what it is asked.
  dns_port=$((18099 + n))
  python3 - $dns_port $work/dns.log <<'END' &
import http.server, sys
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"])).decode()
        open(sys.argv[2], "a").write(f"{self.path} {self.headers.get('Authorization')} {body}\n")
        self.send_response(200); self.end_headers()
    def log_message(self, *a): pass
http.server.HTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
END
  others+=($!)
  openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj /CN=localhost -addext subjectAltName=DNS:localhost -keyout $work/pebble.key -out $work/pebble.pem 2> /dev/null
  on 'mkdir -p /run/pebble'
  # Programs do not run from /run, and /usr is read-only with packages in it.
  on 'mkdir -p /opt && cat > /opt/pebble && chmod +x /opt/pebble' < "$PEBBLE"
  for f in $work/pebble.key $work/pebble.pem; do on "cat > /run/pebble/$(basename $f)" < "$f"; done
  on 'cat /run/pebble/pebble.pem >> /etc/ssl/certs/ca-certificates.crt
    echo "{\"pebble\":{\"listenAddress\":\"127.0.0.1:14000\",\"managementListenAddress\":\"127.0.0.1:15000\",\"certificate\":\"/run/pebble/pebble.pem\",\"privateKey\":\"/run/pebble/pebble.key\",\"httpPort\":5002,\"tlsPort\":5001,\"ocspResponderURL\":\"\",\"externalAccountBindingRequired\":false}}" > /run/pebble/config.json
    systemd-run -q --unit=pebble --setenv=PEBBLE_VA_ALWAYS_VALID=1 --setenv=PEBBLE_WFE_NONCEREJECT=0 /opt/pebble -config /run/pebble/config.json
    mkdir -p /run/systemd/system/paritas.service.d && printf "[Service]\nEnvironment=PARITAS_ACME_SERVER=https://localhost:14000/dir\n" > /run/systemd/system/paritas.service.d/acme.conf && systemctl daemon-reload && systemctl restart paritas'
  served || fail "the array is not served"
  # The web server went with it, maybe.
  for i in $(seq 1 20); do weblogin && break; sleep 2; done
  csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
  check "a name that is not on the internet is refused" eval "webpost /api/acme '{\"domain\":\"nas.local\",\"provider\":\"httpreq\"}' | grep -q 'a domain that you own'"
  webpost /api/acme "{\"domain\":\"nas.example.com\",\"provider\":\"httpreq\",\"access\":{\"HTTPREQ_ENDPOINT\":\"http://10.0.2.2:$dns_port\",\"HTTPREQ_USERNAME\":\"me\",\"HTTPREQ_PASSWORD\":\"dns secret\"}}" > $work/acme.json
  check "a certificate is gotten, and served at once" eval "for i in \$(seq 1 90); do openssl s_client -connect 127.0.0.1:$https_port -servername nas.example.com < /dev/null 2> /dev/null | openssl x509 -noout -issuer -ext subjectAltName > $work/served.txt 2> /dev/null || true; grep -q nas.example.com $work/served.txt && grep -qi pebble $work/served.txt && break; sleep 2; done; grep -q nas.example.com $work/served.txt && grep -qi pebble $work/served.txt || { cat $work/acme.json $work/served.txt; web /api/acme -b $work/cookies; on 'journalctl -b -u paritas-acme -u pebble --no-pager | tail -40'; false; }"
  check "by a record at the DNS provider, taken away after" eval "grep -q '^/present.*_acme-challenge.nas.example.com' $work/dns.log && grep -q '^/cleanup' $work/dns.log"
  check "the access is on the stick, and shown to nobody" eval "on 'grep -q \"dns secret\" /boot/config/paritas/acme.json && ! ls /run/paritas | grep -q acme && ! journalctl -b | grep -q \"dns secret\"' && ! web /api/acme -b $work/cookies | grep -q 'dns secret'"
  check "the key is in one place" on '! test -e /var/lib/paritas/acme/certificates && test -s /var/lib/paritas/web-own.pem'
  check "taken away, it does not come back by itself" eval "webpost /api/certificate/remove '{}' | grep -q done && on '! test -e /boot/config/paritas/acme.json && ! test -e /var/lib/paritas/web-own.pem'"
fi

echo "== the diagnostics report, and the cache's unused space"
check "the report leaves out folders' names, and words of one's own" on 'mkdir -p "/mnt/user/media/Tante Erna"; logger -p user.warning "copying Tante Erna for smithpc"; sleep 1; paritas system diagnostics --hide smith > /tmp/report; grep -q "copying \[folder-[0-9]*\] for \[hidden\]pc" /tmp/report && ! grep -qi "erna\|smith" /tmp/report || { grep -n copying /tmp/report; false; }'
check "no device is said to be without a driver" on 'for i in $(seq 1 30); do test "$(cut -d. -f1 /proc/uptime)" -gt 90 && break; sleep 3; done; ! paritas notify list | grep -q "no driver"'
check "the cache's disks are told what is unused" on 'for i in $(seq 1 110); do paritas cache show | grep -q "^trim .* unused, told to the disk" && exit 0; sleep 3; done; paritas cache show; journalctl -u paritas -b | grep -i trim; cat /sys/block/sd*/queue/discard_max_bytes; exit 1'
shutdown
}

# A server of an earlier release (BOOT_TEST_OLD), updated to this image and
# back.
part_older() {
echo "== from $(basename "$BOOT_TEST_OLD")"
# The last that knows of one array only gets a second one to see.
case $BOOT_TEST_OLD in *-0.9.11.* | *-0.9.12.*)
  more=(-device virtio-scsi-pci,id=more,addr=0x12)
  for d in 1 2; do truncate -s 700M $work/more$d.img; more+=(-drive if=none,id=m$d,format=raw,file=$work/more$d.img -device scsi-hd,bus=more.0,scsi-id=$d,drive=m$d,serial=MORE$d); done ;;
esac
boot
on 'echo "web test pass" | paritas web-password --stdin > /dev/null'
weblogin || fail "log in to the web page"
csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
by=/dev/disk/by-id/usb-QEMU_QEMU_HARDDISK_DISK
# Not at once: at first the server still looks for an array.
for i in $(seq 1 30); do
  webpost /api/create "{\"parity\":[\"${by}1-0:0\"],\"data\":[\"${by}2-0:0\",\"${by}3-0:0\"]}" > $work/created.json || true
  grep -q "is starting" $work/created.json || break
  sleep 2
done
served || { cat $work/created.json; fail "make an array with it"; }
check "a server of the earlier release is set up" on 'set -e; for d in 1 2; do paritas format disk$d --yes > /dev/null; done; paritas share set media --smb public > /dev/null;
  echo "user pass" | paritas user add tuser --stdin > /dev/null; paritas share set papers --smb private --smb-write tuser > /dev/null; paritas system set --hostname tower --timezone Europe/London > /dev/null; paritas check --every 60 > /dev/null
  mkdir -p /mnt/disk2/media/deep/er; for n in $(seq 1 60); do head -c 300K /dev/urandom > /mnt/disk$((n % 2 + 1))/media/$n.bin; done; head -c 20M /dev/urandom > /mnt/disk2/media/deep/er/big.bin; echo secret > /mnt/user/papers/a.txt
  cd /mnt/user/media; find . -type f | sort | xargs sha256sum > /boot/config/before.sum; sync'
check "its parity is built" on 'for i in $(seq 1 120); do paritas status | grep -q "^health .*survive 1 more" && exit 0; sleep 2; done; paritas status; exit 1'
was=$(on 'sed -n "s/^PARITAS_VERSION=//p" /etc/paritas-release')
# As a power cut left it up to 0.9.9, after the last backup to the array: nothing is beside it there.
if [ "$was" = 0.9.9 ]; then
  check "it has a cache, with a file that is only there" on 'paritas cache set '"${by}5-0:0"' --erase > /dev/null && paritas share set quick --cache only > /dev/null; for i in $(seq 1 20); do mountpoint -q /mnt/user/quick && break; sleep 1; done; echo quick > /mnt/user/quick/only.txt && test -f /mnt/cache/quick/only.txt && sync'
  check "its list of shares is lost in a power cut" on 'paritas system backup > /dev/null; : > /boot/config/paritas/shares.json && ! test -e /boot/config/paritas/shares.json.tmp && sync'
fi
on 'cat > /root/release.zip' < "$zip"
# A test build is signed with a key of its own, which a release does not know.
check "$was installs this version" on 'paritas system update install --file /root/release.zip --allow-unsigned > /tmp/out 2>&1; grep -q "is on the stick" /tmp/out || { cat /tmp/out; false; }'
shutdown
boot
mounted || fail "the array is not served after the update"
as_before() {
  on 'cd /mnt/user/media && sha256sum -c --quiet /boot/config/before.sum && test "$(cat /mnt/user/papers/a.txt)" = secret' \
    && on 'test "$(hostname)" = tower && test "$(readlink /etc/localtime)" = /usr/share/zoneinfo/Europe/London && id tuser > /dev/null' \
    && smbclient -p $smb_port -U 'tuser%user pass' //127.0.0.1/papers -c 'get a.txt /dev/null' 2> /dev/null \
    && weblogin
}
new=$(on 'sed -n "s/^PARITAS_VERSION=//p" /etc/paritas-release')
check "it starts this version" on "test \"\$(sed -n 's/^PARITAS_VERSION=//p' /etc/paritas-release)\" != $was && paritas notify list | grep -q 'was updated to'"
check "with its files, shares, user, name and passwords" as_before
[ "$was" != 0.9.9 ] || check "its shares were taken from the backup on the array, which is told" on 'paritas notify list | grep -A3 "A setting was lost, and is back" | grep -q "shares.json" && paritas share list | grep -A3 "^media" | grep -q "SMB public"'
[ "$was" != 0.9.9 ] || check "and the cache with them, with its file in its share" on 'for i in $(seq 1 20); do mountpoint -q /mnt/user/quick && break; sleep 1; done; mountpoint -q /mnt/cache && test "$(cat /mnt/user/quick/only.txt)" = quick && test -f /mnt/cache/quick/only.txt || { paritas cache show; paritas share list; journalctl -b -u paritas --no-pager | tail -30 | cut -c1-200; false; }'
vlan='i=$(ip -o -4 route show default | sed -n "s/.* dev \([^ ]*\).*/\1/p" | head -1); '
[ "$was" != 0.9.9 ] || check "a VLAN is set" on "$vlan"'paritas system set --vlan $i.20=198.51.100.7/24 > /dev/null; sleep 5; paritas system confirm-network > /dev/null; ls /boot/config/network; ls /boot/config/network | grep -q "\.tmp$" && ip -4 -o address show dev $i.20 | grep -q 198.51.100.7/24'
check "and its settings" on 'paritas status | grep -q "next in [56][0-9] day" || { paritas status | grep ^check; false; }'
check "parity agrees with the data" on 'paritas check > /dev/null; for i in $(seq 1 120); do paritas status | grep -q "^check  *last finished .*: 0 mismatched" && exit 0; sleep 1; done; paritas status; exit 1'
check "written to with this version" on 'echo new > /mnt/user/media/new.txt && cd /mnt/user/media && sha256sum new.txt >> /boot/config/before.sum && paritas share set later --smb public > /dev/null && sync'
check "back to $was" on 'paritas system update rollback > /dev/null'
shutdown
boot
mounted || fail "the array is not served by $was again"
check "it starts $was, with what was written since" eval "on 'grep -qx PARITAS_VERSION=$was /etc/paritas-release && test -d /mnt/user/later' && as_before"
check "and parity still agrees" on 'paritas check > /dev/null; for i in $(seq 1 120); do paritas status | grep -q "^check  *last finished .*: 0 mismatched" && exit 0; sleep 1; done; paritas status; exit 1'
if [ "$was" = 0.9.9 ]; then
  # It knows nothing of the copies beside the files, and leaves them as they are.
  settled='for n in $(seq 1 20); do networkctl --no-pager status $i.20 2> /dev/null | grep -q "State: routable\|State: degraded\|(configured)" && break; sleep 1; done; ip -4 -o address show dev $i.20 | grep -q 198.51.100.7/24 && ip -4 -o address show dev $i | grep -q 10.0.2.15 && ! ls /etc/systemd/network | grep "\.tmp" && ! paritas system show | grep -i "waits to be confirmed\|not confirmed"'
  check "its network settles, with the VLAN, and copies lying about" on "$vlan$settled || { networkctl --no-pager; ls /etc/systemd/network /boot/config/network; paritas system show; false; }"
  check "settings are changed there" on 'paritas share set inold --smb public > /dev/null && paritas share set media --allocation fill-up > /dev/null && paritas system set --hostname oldtower > /dev/null && echo "old test pass" | paritas web-password --stdin > /dev/null && sync'
  # 0.9.9 does this itself, and leaves the renamed folders without their contents on the stick for up
  # to half a minute: a power cut then loses both systems. What 0.9.10 and later do is in part `torn`.
  check "and forward again" on 'paritas system update rollback > /dev/null && sync'
  # As in a power cut: the repair is made, and the older copies are there.
  on '(sleep 1; echo b > /proc/sysrq-trigger) > /dev/null 2>&1 < /dev/null &' || true
  sleep 8
  mounted || fail "the array is not served by the new one again"
  check "it is the new one, with what was changed last, and not the older copies" on 'grep -qx PARITAS_VERSION='"$new"' /etc/paritas-release && paritas share list | grep -q "^inold" && paritas share list | grep -A3 "^media" | grep -q fill-up && test "$(hostname)" = oldtower && test "$(cat /mnt/user/quick/only.txt)" = quick || { cat /etc/paritas-release; hostname; paritas share list; journalctl -b -u paritas-flash; false; }'
  check "also the password" eval "web /api/login -c $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d '{\"password\":\"old test pass\"}' | grep -q csrf"
  check "and its network settles" on "$vlan$settled || { networkctl --no-pager; ls /etc/systemd/network /boot/config/network; paritas system show; false; }"
fi
if [ "$was" = 0.9.11 ] || [ "$was" = 0.9.12 ]; then
  back() { on 'paritas system update rollback > /dev/null; sync'; shutdown; boot; }
  back
  mounted || fail "the array is not served by the new one again"
  check "forward again, all is there" eval "on 'grep -qx PARITAS_VERSION=$new /etc/paritas-release' && as_before"
  check "a second array is made, with a share, and a share of another computer" on 'd() { readlink -f /dev/disk/by-id/*MORE$1; }; paritas create --parity $(d 1) --data $(d 2) > /dev/null && paritas array rename "Array 2" Fast > /dev/null; for i in $(seq 1 60); do test -b /dev/ublkb2 && break; sleep 1; done
    paritas format disk3 --yes > /dev/null && paritas share set quickly --array Fast --smb public > /dev/null; for i in $(seq 1 30); do mountpoint -q /mnt/user/quickly && break; sleep 1; done; echo fast > /mnt/user/quickly/a; test -f /mnt/disk3/quickly/a && paritas remote-share set far --from //127.0.0.1/media > /dev/null && sync'
  # Gone back to as the files of a share are being moved into the first array, in the middle of that.
  on 'paritas share set wander --array Fast > /dev/null; for i in $(seq 1 30); do mountpoint -q /mnt/user/wander && break; sleep 1; done; for i in $(seq 1 60); do head -c 7M /dev/urandom > /mnt/user/wander/$i; done; cd /mnt/user/wander; sha256sum * > /boot/config/wander.sums; paritas share set wander --array Main > /dev/null; paritas share gather wander > /dev/null; paritas system update rollback > /dev/null; sync'
  power_cut 1 'paritas empty start' || true
  on 'grep PARITAS_VERSION /etc/paritas-release; tr -d " \n" < /boot/config/state/emptying.json | cut -c1-160; echo'
  echo "--- what $was says to two arrays"
  on 'for i in $(seq 1 30); do paritas status 2>&1 | grep -q "^problem\|served by\|last error" && break; sleep 2; done; paritas status 2>&1 | head -12; journalctl -b -u paritas -o cat --no-pager | grep -v mergerfs | tail -8; paritas notify list | head -4'
  weblogin; web /api/status -b $work/cookies | cut -c1-400; echo
  check "$was starts none of two arrays, says so, and changes nothing" on 'paritas status 2>&1 | grep -q "2 arrays found" && ! ls /dev/ublkb? 2> /dev/null && ! mountpoint -q /mnt/remotes/far'
  held=("${more[@]}"); shutdown; more=(); boot
  check "without the second one it serves the first, with every file" eval "mounted && as_before"
  check "of a move that was begun by the other version it does nothing" on 'n=$(ls /mnt/disk[12]/wander | grep -c "^[0-9]*$"); sleep 45; m=$(ls /mnt/disk[12]/wander | grep -c "^[0-9]*$"); echo "$n files of it there, $m later"; paritas empty show 2>&1 | head -4; test $n = $m && ls /mnt/disk1/media > /dev/null && echo x > /mnt/user/media/x && rm /mnt/user/media/x && cd /mnt/user/wander && sha256sum -c /boot/config/wander.sums 2> /dev/null | grep -c "OK$" && ! sha256sum -c /boot/config/wander.sums 2> /dev/null | grep "FAILED$" && ! journalctl -b -u paritas -o cat --no-pager | grep -i "panick"'
  echo "--- the shares, as it sees them"; on 'paritas share list'
  on 'paritas share set inold --smb public > /dev/null; sync'
  shutdown; more=("${held[@]}"); boot
  back
  check "forward again, both arrays are served, with what was changed meanwhile" on 'for i in $(seq 1 90); do mountpoint -q /mnt/disk3 && mountpoint -q /mnt/user/quickly && mountpoint -q /mnt/user/media && break; sleep 1; done; paritas array; test "$(cat /mnt/disk3/quickly/a)$(cat /mnt/user/quickly/a)" = fastfast && paritas share list | grep -q "^inold" && cd /mnt/user/media && sha256sum -c --quiet /boot/config/before.sum'
  check "the move goes on, or is taken up again, with every file" on 'paritas empty show | head -4; for i in $(seq 1 120); do paritas empty show | grep -q "no disk is being emptied" && break; sleep 1; done; ls -d /mnt/disk?/wander | xargs; cd /mnt/user/wander && sha256sum -c --quiet /boot/config/wander.sums || exit 1; if ls /mnt/disk3/wander/* > /dev/null 2>&1; then paritas share gather wander && paritas empty start; for i in $(seq 1 120); do paritas empty show | grep -q "no disk is being emptied" && break; sleep 1; done; fi; ! ls /mnt/disk3/wander/* 2> /dev/null && sha256sum -c --quiet /boot/config/wander.sums'
  # Saved anew by a version that knows of one array only, it has lost which one it is of.
  check "a share that $was saved anew is the first array's, and shows what it has in the other" on 'echo later > /mnt/user/quickly/b; paritas share list | grep -A5 "^quickly"; ls /mnt/disk[12]/quickly/b && test "$(ls /mnt/user/quickly | xargs)" = "a b" && paritas share set quickly --array Fast > /dev/null && echo again > /mnt/user/quickly/c && test -f /mnt/disk3/quickly/c'
  check "and the share of the other computer is there again" on 'for i in $(seq 1 60); do mountpoint -q /mnt/remotes/far && exit; sleep 1; done; paritas remote-share; false'
fi
shutdown
}

if [ -n "$part" ]; then
  "part_$part"
  [ $failed = 0 ] || { echo "$failed failed"; exit 1; }
  exit 0
fi

echo "== first boot"
boot
check "it is Paritas" on 'grep -q PARITAS_VERSION /etc/paritas-release'
check "root's shell is zsh, set up" eval "sshed 'zsh -lic \"echo v=\\\$ZSH_VERSION h=\\\$HISTSIZE; whence -w compdef\"; echo sh=\$ZSH_VERSION' > $work/zsh.txt 2>&1; grep -q 'v=5.*h=10000' $work/zsh.txt && grep -q '^sh=5' $work/zsh.txt && grep -q 'compdef: function' $work/zsh.txt || { cat $work/zsh.txt; false; }"
check "and of accounts made later" on 'useradd -m probe && getent passwd probe | grep -q ":/usr/bin/zsh$" && userdel -r probe 2> /dev/null'
check "the initrd has no graphics drivers, which load from the image instead" on '! lsinitramfs /boot/paritas/initrd.img | grep -qE "/(i915|nouveau|radeon|amdgpu)\.ko|firmware/(nvidia|amdgpu|i915|radeon)/" && modinfo -n i915 amdgpu nouveau > /dev/null'
check "the image leaves out what the system does not use" on 'for p in /usr/bin/ctr /usr/bin/containerd-shim-runc-v1 /usr/lib/grub /usr/share/grub /usr/bin/grub-editenv; do test ! -e $p || exit 1; done; test -x /usr/bin/containerd-shim-runc-v2 && test -x /usr/sbin/mkfs.xfs'
check "timers that would wake the disks or write to memory are masked" on 'for u in xfs_scrub_all.timer e2scrub_all.timer dpkg-db-backup.timer apt-daily.timer grub-common.service; do test "$(systemctl is-enabled $u 2> /dev/null)" = masked || exit 1; done'
check "the stick is mounted at /boot" on 'findmnt -no FSTYPE /boot | grep -q vfat'
check "the system runs from RAM" on 'findmnt -no FSTYPE / | grep -q overlay'
check "the stick's partition grew to fill the stick at the first start" on 'p=$(findmnt -no SOURCE /boot); d=/dev/$(lsblk -dno PKNAME $p); test $(( $(blockdev --getsize64 $d) - $(blockdev --getsize64 $p) )) -lt $(( 4 * 1048576 )) && test $(df -m --output=size /boot | tail -1) -gt 2048 && journalctl -b -u paritas-flash | grep -q "now fills it" && sfdisk --verify $d > /dev/null 2>&1'
check "with its files whole, and its label kept" on 'cd /boot && sha256sum --quiet -c paritas/SHA256SUMS && blkid -o value -s LABEL $(findmnt -no SOURCE /boot) | grep -qx PARITAS && test -s config/ssh/authorized_keys'
# Every stick written from the image has the image's volume ID at first; one
# written by paritas-usb has its own already, and keeps it.
if [ "$volume_id" = 50415249 ]; then
  check "and a volume ID of its own" on 'id=$(blkid -c /dev/null -po value -s UUID $(findmnt -no SOURCE /boot)); test -n "$id" && test "$id" != 5041-5249 && journalctl -b -u paritas-flash | grep -q "volume ID of its own: $id"'
else
  check "and the volume ID it was written with" on "id=\$(blkid -c /dev/null -po value -s UUID \$(findmnt -no SOURCE /boot)); test \"\$(echo \$id | tr -d - | tr A-Z a-z)\" = $(echo "$volume_id" | tr A-Z a-z)"
fi
for unit in paritas-flash paritas paritas-web ssh smbd systemd-networkd; do
  # Services may still be starting when SSH answers (slow without KVM).
  check "$unit is running" on "for i in \$(seq 1 30); do systemctl is-active -q $unit && exit 0; systemctl is-failed -q $unit && exit 1; sleep 2; done; exit 1"
done
check "without a login the web page shows nothing" eval "web /api/status | grep -q 'log in first'"
# A port with a link but no DHCP server (as cabled straight to a PC) gets an
# IPv4 link-local address; the one with DHCP does not keep one.
lone=$(on "ip -o link | awk -F': ' '/52:54:00:12:34:02/ {print \$2}'")
dhcp=$(on "ip -o link | awk -F': ' '/52:54:00:12:34:01/ {print \$2}'")
check "a port without DHCP gets an IPv4 link-local address" \
  on "for i in \$(seq 1 30); do ip -4 -o addr show $lone | grep -q 'inet 169\.254\.' && exit 0; sleep 2; done; exit 1"
check "the port with DHCP has no link-local address" on "! ip -4 -o addr show $dhcp | grep -q 'inet 169\.254\.'"
check "the console shows where the page is" on 'grep -q "https://\\\\4/" /etc/issue'
check "nothing failed at boot" on '! systemctl --failed --no-legend | grep -q .'
check "waiting for the network took under 30 seconds" \
  on 'test "$(systemctl show -p ActiveEnterTimestampMonotonic --value systemd-networkd-wait-online)" -lt "$(( $(systemctl show -p InactiveExitTimestampMonotonic --value systemd-networkd-wait-online) + 30000000 ))"'
check "smartd does not run" on '! systemctl is-active -q smartmontools'
check "only the system is copied to RAM, and the stick is writable" on 'test "$(ls /run/live/medium)" = filesystem.squashfs && findmnt -no OPTIONS /boot | grep -q "^rw,"'
check "a working serial port gets a login prompt" on 'systemctl is-active -q serial-getty@ttyS0'
check "the clock is not behind the release" on 'test "$(date +%s)" -ge "$(stat -c %Y /boot/paritas/version)"'
check "plain HTTP is sent to HTTPS" eval "curl -s -o /dev/null -w '%{http_code} %{redirect_url}' -H 'Host: paritas.lan' http://127.0.0.1:$http_port/ | grep -qx '308 https://paritas.lan/'"
check "the page asks for the first password" eval "web /api/session | grep -q '\"password_set\":false'"
# Set up from the web page, as an administrator would: the first password,
# then the array.
check "the setup code is on the stick" on 'for i in $(seq 1 20); do test -s /boot/config/paritas/web-password.code && break; sleep 1; done; test $(wc -m < /boot/config/paritas/web-password.code) = 10'
setup_code=$(on 'cat /boot/config/paritas/web-password.code')
on_screen() { for i in $(seq 1 20); do grep -q "^ *$setup_code" $work/serial.log && return 0; sleep 1; done; return 1; }
check "and on the server's own screen" on_screen
check "the first password is not chosen without it" eval "web /api/setup -H 'Content-Type: application/json' -d '{\"password\":\"web test pass\",\"code\":\"ABCD-EFGH\"}' | grep -q 'not the code' && web /api/session | grep -q '\"password_set\":false'"
check "the first web password is chosen on the page" eval "web /api/setup -H 'Content-Type: application/json' -d '{\"password\":\"web test pass\",\"code\":\"$setup_code\"}' | grep -q '\"logged_in\":true'"
check "then the code is gone, from the stick and the screen" on 'test ! -e /boot/config/paritas/web-password.code && for i in $(seq 1 20); do test ! -e /etc/issue.d/paritas-setup.issue && exit 0; sleep 1; done; exit 1'
check "and only once" eval "web /api/setup -H 'Content-Type: application/json' -d '{\"password\":\"other pass 2\",\"code\":\"$setup_code\"}' | grep -q 'already set'"
check "log in to the web page" eval "web /api/login -c $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d '{\"password\":\"web test pass\"}' > $work/login.json && grep -q csrf $work/login.json"
csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
check "no array yet: the web page says so" eval "web /api/status -b $work/cookies | grep -q '\"running\":false'"
console=$(webpost /api/console/open '{"cols":100,"rows":30}' | sed -n 's/.*"id":"\([0-9a-f]*\)".*/\1/p')
check "the web page's Console opens" test -n "$console"
webpost /api/console/input "{\"id\":\"$console\",\"data\":\"echo z=\$ZSH_VERSION u=\$(id -u); stty size; cat /proc/self/cgroup; tty\\r\"}" > /dev/null
sleep 3
web "/api/console/output?id=$console&from=0" -b $work/cookies --max-time 3 > $work/console.txt || true
check "with root's zsh, asking for no password" eval "tr -d '\r' < $work/console.txt | grep -q '^z=5.* u=0' && ! grep -q 'choose one now' $work/console.txt || { cat -v $work/console.txt; false; }"
check "on a terminal of the size asked for" eval "tr -d '\r' < $work/console.txt | grep -q '^30 100' && grep -q '^/dev/pts/' $work/console.txt"
check "apart from paritas.service" eval "grep -q '/run-.*\.scope' $work/console.txt && ! grep -q 'paritas.service' $work/console.txt"
check "another login cannot use it" eval "web '/api/console/output?id=$console' | grep -q 'log in first'"
check "closed, its shell ends" eval "webpost /api/console/close '{\"id\":\"$console\"}' | grep -q done && on 'for i in \$(seq 1 10); do systemctl list-units --plain --no-legend \"run-*.scope\" | grep -q \"web console\" || exit 0; sleep 1; done; exit 1'"
check "the Network page has the interface's router" eval "web /api/system -b $work/cookies | grep -q '\"gateway\":\"10.0.2.2\"'"
d1=$(disk DISK1) d2=$(disk DISK2) d3=$(disk DISK3) stick=$(on 'findmnt -no SOURCE /boot | sed "s/[0-9]*$//"')
d2dev=$(on "readlink -f $d2")
check "the web page lists the unassigned disks" eval "web /api/disks -b $work/cookies | grep -q '\"path\":\"$d2dev\"'"
check "the boot stick is not offered among the disks" eval "web /api/disks -b $work/cookies > $work/disks.json && ! grep -q '\"path\":\"$stick\"' $work/disks.json && ! grep -q 'the boot stick' $work/disks.json"
check "Settings › Boot Disk shows it, with its model and connection" eval "web /api/stick -b $work/cookies | grep -q '\"disk\":\"$stick\".*\"transport\":\"usb\"'"
# An external disk on USB Attached SCSI: the uas driver, as most USB 3
# enclosures use.
# (Found through the driver: udev gives a USB disk its USB device's serial,
# not the one QEMU sets on the SCSI disk.)
uasdev=/dev/$(on 'ls /sys/bus/usb/drivers/uas/*:*/host*/target*/*/block/ 2> /dev/null | head -1')
check "a USB disk on uas (USB Attached SCSI) is found" \
  on "test -b '$uasdev' && lsblk -dno TRAN $uasdev | grep -qx usb"
check "and offered as an unassigned disk" eval "web /api/disks -b $work/cookies | grep -q '\"path\":\"$uasdev\"'"
# Hardware pages and the diagnostics report.
check "the Hardware page lists the USB disk's uas driver" eval "web /api/hardware -b $work/cookies | grep -q '\"drivers\":\[\"uas\"\]'"
check "and the PCI devices with their drivers" eval "web /api/hardware -b $work/cookies | grep -q '\"driver\":\"xhci_hcd\"'"
check "the kernel log is read" eval "web /api/hardware/kernel-log -b $work/cookies | grep -q 'Linux version'"
check "the diagnostics report is made" eval "web /api/diagnostics -b $work/cookies > $work/diag.txt && grep -q '^## Kernel warnings and errors' $work/diag.txt && grep -q '^## Services' $work/diag.txt"
check "without serial numbers, MAC or IP addresses" eval "! grep -nE 'DISK[1-6]|PARITASSTICK|52:54:00:12:34|10\.0\.2\.' $work/diag.txt"
check "paritas system diagnostics writes it too" on 'paritas system diagnostics --to /tmp/diag.txt > /dev/null && grep -q "^## PCI devices" /tmp/diag.txt && ! grep -qE "DISK[1-6]|PARITASSTICK" /tmp/diag.txt'
check "it refuses to make an array with the boot stick" eval "webpost /api/create '{\"parity\":[\"$stick\"],\"data\":[\"$d2\"]}' > $work/stick-create.json; grep -q 'in use: it is the boot stick' $work/stick-create.json || { echo \"stick=[$stick]\"; cat $work/stick-create.json; false; }"
check "create the array from the web page" eval "webpost /api/create '{\"parity\":[\"$d1\"],\"data\":[\"$d2\",\"$d3\"]}' | grep -q 'created and starting'"
check "it starts by itself" on 'for i in $(seq 1 60); do paritas status 2>/dev/null | grep -q "served by process" && exit 0; sleep 2; done; exit 1'
check "one on disks that are in use is refused" eval "webpost /api/create '{\"parity\":[\"$d1\"],\"data\":[\"$d2\"]}' | grep -q 'is not an unassigned disk'"
check "format disk 1" on 'paritas format disk1 --yes > /dev/null && findmnt -no FSTYPE /mnt/disk1 | grep -q xfs'
check "make a share" on 'paritas share set media --smb public > /dev/null && echo kept > /mnt/user/media/file.txt'
# Damaged at the end, below the array (see "silent damage").
on 'head -c 64K /dev/zero | tr "\0" S > /mnt/user/media/silent.bin'
check "what a share holds is counted" on 'head -c 3M /dev/urandom > /mnt/user/media/three.bin; sync; paritas share size media > /tmp/size; grep -Eq "^media .* 2 file" /tmp/size && grep -Eq "^  disk 1 +3\.0 MiB" /tmp/size || { cat /tmp/size; false; }; rm /mnt/user/media/three.bin'
check "how the array starts is chosen, and kept on the stick" on 'paritas startup --wait 90 --if-disks-missing hold | grep -q "90 s" && grep -q "\"wait_seconds\": 90" /boot/config/state/web-ui.json || { paritas startup; find /boot/config -name web-ui.json; false; }'
check "add a user" on 'echo "user pass" | paritas user add tuser --stdin > /dev/null && test "$(id -u tuser)" = 3000'
check "the settings are on the stick" on 'test -s /boot/config/paritas/shares.json && test -s /boot/config/paritas/web-password && grep -q ^tuser: /boot/config/users/passwd'
check "a user signs in over SMB" smbclient -p $smb_port -U 'tuser%user pass' //127.0.0.1/media -c 'get file.txt /dev/null'
check "Samba has no default home or printer shares" on '! testparm -s 2> /dev/null | grep -q "^\[\(homes\|printers\|print.\)\]"'
check "Samba reads its settings as they are meant" on '! testparm -s 2>&1 | grep -q "found in service section" && testparm -s 2> /dev/null | grep -q "server string = Paritas" && ! testparm -s 2> /dev/null | grep -qi "homes\|printers\]"'
check "a guest is shown the share and no nobody" eval "smbclient -N -p $smb_port -L //127.0.0.1 -g 2> /dev/null | grep -q '^Disk|media|' && ! smbclient -N -p $smb_port -L //127.0.0.1 -g 2> /dev/null | grep -qi '|nobody|'"
check "a user has no share of their own by default" eval "! smbclient -p $smb_port -U 'tuser%user pass' -L //127.0.0.1 -g 2> /dev/null | grep -q '^Disk|tuser|'"
check "giving each user a share of their own" on 'paritas user shares --in media > /dev/null && test -d /mnt/user/media/tuser && test "$(stat -c %U:%a /mnt/user/media/tuser)" = tuser:700'
check "the user can write to it" smbclient -p $smb_port -U 'tuser%user pass' //127.0.0.1/tuser -c 'put /etc/hostname mine.txt'
check "one with a name that is not known is refused, not made a guest" eval "! smbclient -p $smb_port -U 'somebody%x' //127.0.0.1/media -c ls > $work/smb.txt 2>&1 && grep -q LOGON_FAILURE $work/smb.txt"
check "it is listed to them, not to a guest" eval "smbclient -p $smb_port -U 'tuser%user pass' -L //127.0.0.1 -g 2> /dev/null | grep -q '^Disk|tuser|' && ! smbclient -N -p $smb_port -L //127.0.0.1 -g 2> /dev/null | grep -q '|tuser|'"
# People with a login of their own: the web server says what each may ask for,
# and their files are worked on with their own rights, as over SMB.
who() { web /api/login -c "$work/$1.cookies" -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d "{\"name\":\"$1\",\"password\":\"$2\"}" > "$work/$1.login" && grep -q csrf "$work/$1.login"; }
get_as() { web "$2" -b "$work/$1.cookies" "${@:3}"; }
ask_as() { web "$2" -b "$work/$1.cookies" -H 'Origin: https://localhost' -H 'Content-Type: application/json' -H "X-Paritas-CSRF: $(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' "$work/$1.login")" -d "$3"; }
send_as() { web "/api/files/upload?$2" -b "$work/$1.cookies" -H 'Origin: https://localhost' -H 'Content-Type: application/octet-stream' -H "X-Paritas-CSRF: $(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' "$work/$1.login")" --data-binary "@$3"; }
# How the latest job of someone ended.
job_of() { for i in $(seq 1 30); do get_as "$1" /api/files/jobs > "$work/$1.jobs"; grep -q '"state":"running"' "$work/$1.jobs" || break; sleep 1; done; python3 -c 'import json, sys; j = json.load(open(sys.argv[1]))["jobs"]; print(j[0]["kind"], j[0]["state"], j[0].get("message")) if j else print("none")' "$work/$1.jobs"; }
check "users get logins to the web page" on 'echo "user pass" | paritas user add other --stdin > /dev/null && echo "user pass" | paritas user add looker --stdin > /dev/null && for u in tuser:user other:user looker:viewer; do echo "web of ${u%:*}" | paritas user web ${u%:*} --role ${u#*:} --stdin > /dev/null || exit 1; done; paritas user web | grep -q "looker.*viewer"'
check "kept on the stick, for root alone" on 'test "$(stat -c %a /etc/paritas/web-users.json)" = 600 && test -s /boot/config/paritas/web-users.json && ! grep -q "web of" /boot/config/paritas/web-users.json'
check "each logs in with their own password" eval "who tuser 'web of tuser' && who other 'web of other' && who looker 'web of looker' && ! who tuser 'user pass' && ! who tuser 'web test pass' && who tuser 'web of tuser'"
check "a viewer sees how the server is, and changes nothing" eval "get_as looker /api/status | grep -q '\"running\":true' && ask_as looker /api/stop '{}' | grep -q 'may not do this' && get_as looker '/api/files/roots' | grep -q 'may not' && ask_as looker /api/console/open '{\"cols\":80,\"rows\":24}' | grep -q 'may not'"
check "a user has their folder and the shares, and no more" eval "get_as tuser /api/files/roots > $work/roots.json && grep -q 'own/media/tuser' $work/roots.json && grep -q 'share/media' $work/roots.json && ! grep -q 'disk/1\|own/media/other' $work/roots.json && get_as tuser /api/status | grep -q 'may not' && get_as tuser '/api/files/list?place=disk%2F1&path=' | grep -q 'no such share'"
check "their folder has what they put there over SMB" eval "get_as tuser '/api/files/list?place=own%2Fmedia%2Ftuser&path=' | grep -q mine.txt"
head -c 300K /dev/urandom > $work/theirs.bin
check "a file they send is theirs" eval "send_as tuser 'place=own%2Fmedia%2Ftuser&path=&name=in/own.bin' $work/theirs.bin | grep -q own.bin && send_as tuser 'place=share%2Fmedia&path=&name=theirs/one.bin' $work/theirs.bin | grep -q one.bin && on 'cd /mnt/user/media; test \"\$(stat -c %U:%G:%a tuser/in/own.bin theirs theirs/one.bin | tr \"\n\" \" \")\" = \"tuser:users:600 tuser:users:2775 tuser:users:664 \" || { stat -c \"%n %U:%G:%a\" tuser/in/own.bin theirs theirs/one.bin; false; }'"
check "and comes back whole" eval "get_as tuser '/api/files/download?place=own%2Fmedia%2Ftuser&path=in%2Fown.bin' -o $work/back.bin && cmp $work/theirs.bin $work/back.bin && get_as other '/api/files/download?place=share%2Fmedia&path=theirs%2Fone.bin' -o $work/back.bin && cmp $work/theirs.bin $work/back.bin"
on 'cd /mnt/user/media; echo "for root" > rootonly.txt; chmod 600 rootonly.txt; echo "for tuser" > tuser/note.txt; chown tuser:users tuser/note.txt; chmod 600 tuser/note.txt'
check "what is not theirs to read is not read, by any way" eval "for q in 'list?place=share%2Fmedia&path=tuser' 'download?place=share%2Fmedia&path=tuser%2Fnote.txt' 'download?place=share%2Fmedia&path=rootonly.txt' 'list?place=own%2Fmedia%2Ftuser&path=' 'zip?place=share%2Fmedia&item=tuser%2Fnote.txt'; do get_as other \"/api/files/\$q\" > $work/refused.txt || true; grep -q error $work/refused.txt || { echo \"\$q\"; cat $work/refused.txt; exit 1; }; done; get_as other '/api/files/zip?place=share%2Fmedia&item=tuser&item=rootonly.txt' -o $work/refused.zip || true; ! grep -aq 'for tuser\|for root' $work/refused.zip"
check "nor copied, moved or deleted" eval "for what in copy:tuser move:tuser delete:tuser copy:rootonly.txt; do k=\${what%:*} i=\${what#*:}; ask_as other /api/files/op \"{\\\"op\\\":{\\\"kind\\\":\\\"\$k\\\",\\\"place\\\":\\\"share/media\\\",\\\"items\\\":[\\\"\$i\\\"],\\\"to_place\\\":\\\"own/media/other\\\",\\\"to_path\\\":\\\"\\\"}}\" > /dev/null; job_of other >> $work/kept.txt; done; ! grep -q \" done\" $work/kept.txt && on 'cd /mnt/user/media; ! grep -rq \"for tuser\|for root\" other && test -f tuser/note.txt && test \"\$(stat -c %U:%a tuser)\" = tuser:700' || { cat $work/kept.txt; on 'ls -laR /mnt/user/media/other /mnt/user/media/tuser'; false; }"
check "what they delete is put back, still theirs" eval "ask_as tuser /api/files/op '{\"op\":{\"kind\":\"delete\",\"place\":\"own/media/tuser\",\"items\":[\"in\"]}}' | grep -q job; job_of tuser | grep '^delete done' && on 'test ! -e /mnt/user/media/tuser/in' && ask_as tuser /api/files/undo \"{\\\"id\\\":\$(grep -o '\"id\":[0-9]*' $work/tuser.jobs | head -1 | cut -d: -f2)}\" | grep -q job && job_of tuser | grep '^undo done' && on 'test \"\$(stat -c %U:%a /mnt/user/media/tuser/in/own.bin)\" = tuser:600' || { cat $work/tuser.jobs; false; }"
check "another cannot undo it for them" eval "ask_as other /api/files/undo \"{\\\"id\\\":\$(grep -o '\"id\":[0-9]*' $work/tuser.jobs | head -1 | cut -d: -f2)}\" | grep -q 'no such job'"
check "from their folder to a share, and its name back" eval "ask_as tuser /api/files/op '{\"op\":{\"kind\":\"move\",\"place\":\"own/media/tuser\",\"items\":[\"in/own.bin\"],\"to_place\":\"share/media\",\"to_path\":\"theirs\"}}' | grep -q job; job_of tuser | grep '^move done' && ask_as tuser /api/files/rename '{\"place\":\"share/media\",\"path\":\"theirs/own.bin\",\"name\":\"new.bin\"}' | grep -q renamed && job_of tuser | grep '^rename' && on 'test -f /mnt/user/media/theirs/new.bin' && ask_as tuser /api/files/undo \"{\\\"id\\\":\$(grep -o '\"id\":[0-9]*' $work/tuser.jobs | head -1 | cut -d: -f2)}\" | grep -q job && job_of tuser | grep '^undo done' && on 'test -f /mnt/user/media/theirs/own.bin'"
check "the server itself is root for files again" eval "web '/api/files/download?place=share%2Fmedia&path=rootonly.txt' -b $work/cookies | grep -qx 'for root'"
check "a login taken away ends at once" eval "on 'paritas user web other --off > /dev/null' && get_as other /api/files/roots | grep -q 'log in first' && ! who other 'web of other'"
check "so does that of a user removed" eval "on 'paritas user remove looker > /dev/null && paritas user remove other > /dev/null && ! grep -q looker /etc/paritas/web-users.json' && get_as looker /api/status | grep -q 'log in first'"
on 'cd /mnt/user/media; rm -rf rootonly.txt theirs other looker tuser/in tuser/note.txt'
check "and turning it off" on 'paritas user shares --off > /dev/null && ! grep -q "^\[tuser\]" /etc/samba/paritas-shares.conf && test -f /mnt/user/media/tuser/mine.txt'
# The file browser, through the web server in its sandbox: the server
# opens the files and hands them over.
check "the web page browses the share" eval "web '/api/files/list?place=share%2Fmedia&path=' -b $work/cookies | grep -q '\"name\":\"file.txt\"'"
head -c 3M /dev/urandom > $work/up.bin
check "a file is uploaded from the web page" eval "web '/api/files/upload?place=share%2Fmedia&path=up&name=up.bin' -b $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/octet-stream' -H \"X-Paritas-CSRF: $csrf\" --data-binary @$work/up.bin | grep -q '\"name\":\"up.bin\"'"
check "and downloaded whole" eval "web '/api/files/download?place=share%2Fmedia&path=up%2Fup.bin' -b $work/cookies -o $work/down.bin && cmp -s $work/up.bin $work/down.bin"
check "a copy runs on the server" eval "webpost /api/files/op '{\"op\":{\"kind\":\"copy\",\"place\":\"share/media\",\"items\":[\"up/up.bin\"],\"to_path\":\"\"}}' | grep -q job"
check "and is whole" on "for i in \$(seq 1 20); do test -f /mnt/user/media/up.bin && cmp -s /mnt/user/media/up.bin /mnt/user/media/up/up.bin && exit 0; sleep 1; done; exit 1"
check "nothing is read outside the place" eval "web '/api/files/download?place=share%2Fmedia&path=..%2F..%2Fetc%2Fshadow' -b $work/cookies | grep -q error"
check "delete them from the web page" eval "webpost /api/files/op '{\"op\":{\"kind\":\"delete\",\"place\":\"share/media\",\"items\":[\"up\",\"up.bin\"]}}' | grep -q job && on 'for i in \$(seq 1 20); do test ! -e /mnt/user/media/up && test ! -e /mnt/user/media/up.bin && exit 0; sleep 1; done; exit 1'"

# Add the fourth disk from the web page, once parity is computed.
check "parity is computed" on 'for i in $(seq 1 120); do paritas status | grep -q "can survive 1 more" && exit 0; sleep 5; done; exit 1'
d4=$(disk DISK4)
check "stop the array from the web page" eval "webpost /api/stop '{}' | grep -q done"
# Closing a disk written to makes udev look at it again, which can make its
# partitions anew; Paritas's udev rule then makes them read-only again.
check "a stopped array's data disk is read-only outside Paritas" on "udevadm settle && test \"\$(blockdev --getro ${d2dev}2)\" = 1 && test \"\$(blockdev --getro ${d2dev})\" = 0 && mkdir -p /tmp/m && { ! mount ${d2dev}2 /tmp/m 2> /dev/null || { o=\$(findmnt -no OPTIONS /tmp/m | cut -d, -f1); umount /tmp/m; test \"\$o\" = ro; }; }"
# Refused by what the disks say: the array is not started for it, so their
# superblocks stay as they are.
check "a disk too small is refused without opening the array" on 'for i in $(seq 1 30); do paritas status 2>&1 | grep -q "with the array stopped" && break; sleep 1; done; gens() { paritas scan | grep -o " gen [0-9]*"; }; before=$(gens); truncate -s 12M /run/tiny.img; l=$(losetup -f --show /run/tiny.img); ! paritas add $l --erase 2> /tmp/err; r=$?; losetup -d $l; cat /tmp/err; after=$(gens); grep -q "too small" /tmp/err && test $r = 0 && test -n "$before" && test "$after" = "$before" || { echo "$r; before:" $before "; after:" $after; paritas scan; false; }'
check "start it again" eval "webpost /api/start '{}' > /dev/null; served && on 'for i in \$(seq 1 30); do mountpoint -q /mnt/user/media && exit 0; sleep 1; done; exit 1'"
check "add the fourth disk from the web page, the array in use" eval "on 'p=\$(systemctl show -P MainPID paritas); echo \$p > /tmp/pid; (while [ ! -e /tmp/enough ]; do cat /mnt/user/media/file.txt || echo gone >> /tmp/gone; sleep .1; done > /dev/null 2>&1 &)'; webpost /api/add '{\"disk\":\"$d4\"}' | grep -q 'added as disk 3'"
check "with the new disk, and nobody noticed" on 'touch /tmp/enough; paritas status | grep -q "disk 3 " && test -b /dev/ublkb2 && test ! -e /tmp/gone && test "$(cat /mnt/user/media/file.txt)" = kept && paritas status | grep -q "served by process"'
check "the new disk is folded into parity" on 'for i in $(seq 1 120); do paritas status | grep -q "disk 3 .*active" && exit 0; sleep 5; done; exit 1'

echo "== Docker"
check "Docker is off at first, not started at boot" on '! systemctl is-active -q docker.service && paritas docker show | grep -q "^docker     off"'
check "turn it on, its data on disk 1" on 'paritas docker enable --disk disk1 | grep -q started && systemctl is-active -q docker.service && test -d /mnt/disk1/.paritas/docker && grep -q /mnt/disk1/.paritas/docker /etc/docker/daemon.json'
# An image from the system's own programs: the test has no internet.
check "make a small image" on 'r=/tmp/img && rm -rf $r && mkdir $r && for f in /usr/bin/bash /usr/bin/sleep /usr/bin/cat; do cp --parents $f $r && for l in $(ldd $f | grep -o "/[^ ]*"); do cp --parents -L $l $r; done; done && ln -s bash $r/usr/bin/sh && tar -C $r -c . | docker import - paritas-test:1 > /dev/null'
cat > $work/compose.yaml <<'EOF'
services:
  sleeper:
    image: paritas-test:1
    command: ["/usr/bin/bash", "-c", "echo started > /data/hello; /usr/bin/cat /data/hello; exec /usr/bin/sleep infinity"]
    volumes:
      - ./data:/data
    restart: unless-stopped
EOF
check "add a Compose project" eval "on 'paritas compose set sleeper -' < $work/compose.yaml | grep -q 'bringing it up'"
check "it comes up, its relative paths in appdata on Docker's disk" on 'for i in $(seq 1 60); do paritas compose list | grep -q "1 of 1 container(s) running" && test "$(cat /mnt/disk1/appdata/sleeper/data/hello 2> /dev/null)" = started && exit 0; sleep 1; done; exit 1'
check "its logs are read" on 'paritas compose logs sleeper | grep -q started'
check "the web page shows it" eval "web /api/docker -b $work/cookies | grep -q '\"service\":\"sleeper\"'"
check "the Containers page lists its container, with its stack and mount" eval "web /api/docker/objects -b $work/cookies | grep -o '{[^{}]*\"name\":\"sleeper-sleeper-1\"[^{}]*}' > $work/sleeper.json && grep -q '\"stack\":\"sleeper\"' $work/sleeper.json && grep -q '\"mounts\":\[\"/mnt/disk1/appdata/sleeper/data\"\]' $work/sleeper.json"
check "with the running container's address on its network" eval "web /api/docker/objects -b $work/cookies | grep -qE '\"attached\":\[\{\"address\":\"172\.[0-9.]+\",\"name\":\"sleeper-sleeper-1\"'"
check "a container's page shows its details" eval "web '/api/docker/container?name=sleeper-sleeper-1' -b $work/cookies | grep -q '\"destination\":\"/data\"'"
check "and its log" eval "web '/api/docker/container/logs?name=sleeper-sleeper-1&lines=10' -b $work/cookies | grep -q started"
check "a container is stopped from the web page" eval "webpost /api/docker/container/action '{\"name\":\"sleeper-sleeper-1\",\"action\":\"stop\"}' | grep -q stopped && on 'docker inspect -f {{.State.Status}} sleeper-sleeper-1 | grep -qx exited'"
check "and started again" eval "webpost /api/docker/container/action '{\"name\":\"sleeper-sleeper-1\",\"action\":\"start\"}' | grep -q started && on 'docker inspect -f {{.State.Status}} sleeper-sleeper-1 | grep -qx running'"
check "a name that is an option is refused" eval "webpost /api/docker/container/action '{\"name\":\"--all\",\"action\":\"stop\"}' | grep -q 'not a name'"
check "a network is made from the web page, with its subnet" eval "webpost /api/docker/network '{\"name\":\"testnet\",\"subnet\":\"192.0.2.0/24\"}' | grep -q made && on 'docker network inspect -f \"{{range .IPAM.Config}}{{.Subnet}}{{end}}\" testnet | grep -qx 192.0.2.0/24'"
check "and removed" eval "webpost /api/docker/network/remove '{\"name\":\"testnet\"}' | grep -q removed && on '! docker network inspect testnet > /dev/null 2>&1'"
check "one is made on a VLAN, whose interface Docker makes" eval "webpost /api/docker/network '{\"name\":\"tagged\",\"driver\":\"macvlan\",\"parent\":\"enp0s3\",\"vlan\":44,\"subnet\":\"198.51.100.0/24\"}' | grep -q made && on 'ip -d link show enp0s3.44 | grep -q \"vlan protocol 802.1Q id 44\"'"
check "and goes with it" eval "webpost /api/docker/network/remove '{\"name\":\"tagged\"}' | grep -q removed && on '! ip link show enp0s3.44 > /dev/null 2>&1'"
check "Docker's own networks stay" eval "webpost /api/docker/network/remove '{\"name\":\"bridge\"}' | grep -q 'it stays'"
check "a volume is made and removed from the web page" eval "webpost /api/docker/volume '{\"name\":\"testvol\"}' | grep -q made && on 'docker volume inspect testvol > /dev/null' && webpost /api/docker/volume/remove '{\"name\":\"testvol\"}' | grep -q removed && on '! docker volume inspect testvol > /dev/null 2>&1'"
# Images: one in use, one without a name (as an update leaves), one unused.
check "make images nothing uses" on 'mkdir -p /tmp/two && for i in 1 2; do head -c 2M /dev/urandom > /tmp/two/data; tar -C /tmp/two -c . | docker import - paritas-old:1 > /dev/null || exit 1; done; test $(docker image ls -q --filter dangling=true | wc -l) = 1'
check "the Images page lists them, with who uses them" eval "web /api/docker/images -b $work/cookies > $work/images.json && grep -o '{[^{}]*\"tags\":\[\"paritas-test:1\"\][^{}]*}' $work/images.json | grep -q '\"containers\":\[\"sleeper-sleeper-1\"\]' && grep -qE '\"unused_bytes\":[1-9]' $work/images.json || { head -c 1500 $work/images.json; false; }"
check "one in use is not removed" eval "id=\$(grep -o '{[^{}]*paritas-test:1[^{}]*}' $work/images.json | sed -n 's/.*\"id\":\"\([0-9a-f]*\)\".*/\1/p'); test -n \"\$id\" && webpost /api/docker/image/remove \"{\\\"id\\\":\\\"\$id\\\"}\" | grep -q 'is used by sleeper-sleeper-1'"
check "what updates leave is cleaned up, and nothing else" on 'paritas docker prune | grep -q "given back" && test $(docker image ls -q --filter dangling=true | wc -l) = 0 && docker image inspect paritas-old:1 > /dev/null'
check "every unused one is, when asked" on '! paritas docker prune --all < /dev/null 2> /dev/null && paritas docker prune --all --yes | grep -q "given back" && ! docker image inspect paritas-old:1 > /dev/null 2>&1 && docker image inspect paritas-test:1 > /dev/null && paritas docker images | grep -q "^paritas-test:1: .*used by sleeper-sleeper-1"'
inside=$(webpost /api/console/open '{"cols":100,"rows":30,"container":"sleeper-sleeper-1"}' | sed -n 's/.*"id":"\([0-9a-f]*\)".*/\1/p')
webpost /api/console/input "{\"id\":\"$inside\",\"data\":\"/usr/bin/cat /data/hello; echo b=\$BASH_VERSION; /usr/bin/sleep 777\\r\"}" > /dev/null
sleep 4
web "/api/console/output?id=$inside&from=0" -b $work/cookies --max-time 3 > $work/inside.txt || true
check "a container has a console" eval "tr -d '\r' < $work/inside.txt | grep -q '^started' && grep -q 'b=5' $work/inside.txt || { cat -v $work/inside.txt; false; }"
check "what it takes is told" eval "web /api/usage -b $work/cookies | grep -qE '\"containers\":\{\"[0-9a-f]{12}\":\{(\"cpu\":[0-9]+,)?\"memory\":[1-9]'"
check "and what the server was doing: processor, memory, network and disks" eval "web '/api/history?range=hour' -b $work/cookies > $work/history.json; grep -qE '\"now\":\{\"cpu\":[0-9]+,\"memory\":[0-9]+,\"read\":[0-9]+,\"received\":[0-9]+,\"sent\":[0-9]+,\"written\":[0-9]+\}' $work/history.json || { head -c 400 $work/history.json; false; }"
check "with its programs in the container" on 'p=$(pgrep -f "^/usr/bin/sleep 777") && grep -q docker /proc/$p/cgroup'
webpost /api/console/close "{\"id\":\"$inside\"}" > /dev/null
check "closing it ends them, and the container goes on" on 'for i in $(seq 1 20); do pgrep -f "^/usr/bin/sleep 777" > /dev/null || break; sleep 1; done; ! pgrep -f "^/usr/bin/sleep 777" && ! grep -lz "^PARITAS_CONSOLE=[0-9a-f-]*$" /proc/[0-9]*/environ 2> /dev/null | grep -q . && docker inspect -f {{.State.Status}} sleeper-sleeper-1 | grep -qx running'
check "a container that does not run has none" eval "webpost /api/console/open '{\"cols\":80,\"rows\":24,\"container\":\"nobody\"}' | grep -q error"

# Newer images: a registry here, which the server reaches as its own.
python3 "$(dirname "$0")/registry.py" > $work/registry.port &
others+=($!)
for i in $(seq 1 20); do [ -s $work/registry.port ] && break; sleep 0.3; done
ssh -q -N -i $work/key -p $ssh_port -o UserKnownHostsFile=$work/known_hosts -o BatchMode=yes \
  -R 127.0.0.1:5000:127.0.0.1:$(cat $work/registry.port) root@127.0.0.1 &
others+=($!)
check "an image is pushed to a registry" on 'docker tag paritas-test:1 127.0.0.1:5000/app:1; for i in $(seq 1 20); do docker push -q 127.0.0.1:5000/app:1 > /tmp/push 2>&1 && exit 0; sleep 1; done; cat /tmp/push; exit 1'
cat > $work/app.yaml <<'EOF'
services:
  app:
    image: 127.0.0.1:5000/app:1
    command: ["/usr/bin/bash", "-c", "echo \"it says $${GREETING}\"; exec /usr/bin/sleep infinity"]
    environment:
      GREETING: ${GREETING}
EOF
on 'cat > /tmp/app.yaml; echo "GREETING=not for the page" > /tmp/app.env' < $work/app.yaml
check "a project has its variables beside its Compose file" on 'paritas compose set app /tmp/app.yaml --env /tmp/app.env > /dev/null; for i in $(seq 1 60); do paritas compose logs app 2> /dev/null | grep -q "it says not for the page" && break; sleep 1; done; paritas compose logs app | grep -q "it says not for the page" && test "$(ls -A /boot/config/paritas/compose/app | sort | xargs)" = ".env .env.tmp compose.yaml compose.yaml.tmp" && ! paritas compose show app | grep -q "not for" || { ls -A /boot/config/paritas/compose/app; paritas compose list; false; }'
named() { web /api/docker -b $work/cookies > $work/docker.json; grep -q '"variables":\["GREETING"\]' $work/docker.json && ! grep -q 'not for the page' $work/docker.json && web '/api/docker/env?name=app' -b $work/cookies | grep -q 'not for the page'; }
check "the web page names them, and gives them only when asked" named
# One that wants a login, with a certificate no public authority signed.
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj "/CN=Registry Authority" -keyout $work/reg-ca.key -out $work/reg-ca.pem 2> /dev/null
openssl req -newkey rsa:2048 -nodes -subj /CN=10.0.2.2 -keyout $work/reg.key -out $work/reg.csr 2> /dev/null
openssl x509 -req -in $work/reg.csr -CA $work/reg-ca.pem -CAkey $work/reg-ca.key -CAcreateserial -days 30 -extfile <(echo subjectAltName=IP:10.0.2.2) -out $work/reg.pem 2> /dev/null
python3 "$(dirname "$0")/registry.py" puller "a secret" $work/reg.pem $work/reg.key > $work/private.port 2> /dev/null &
others+=($!)
for i in $(seq 1 50); do [ -s $work/private.port ] && break; sleep 0.1; done
private=10.0.2.2:$(cat $work/private.port)
on 'cat > /tmp/reg-ca.pem' < $work/reg-ca.pem
check "a registry with an unknown certificate is not taken, which is told" on 'echo "a secret" | paritas docker registry set '$private' --user puller --stdin 2> /tmp/err; grep -q "give the authority.s certificate" /tmp/err && paritas docker registry list | grep -q "^none" || { cat /tmp/err; false; }'
check "nor one with a wrong password" on 'echo wrong | paritas docker registry set '$private' --user puller --stdin --ca /tmp/reg-ca.pem 2> /tmp/err; grep -q "does not take that user and password" /tmp/err && ! test -e /etc/docker/certs.d/'$private' || { cat /tmp/err; false; }'
check "with both right it is, and no container stops for it" on 'a=$(docker ps -q | sort); echo "a secret" | paritas docker registry set '$private' --user puller --stdin --ca /tmp/reg-ca.pem | grep -q "logged in as puller" && test "$a" = "$(docker ps -q | sort)" && paritas docker registry list | grep -q "^'$private': logged in as puller"'
check "a project gets its image from there" on 'docker tag paritas-test:1 '$private'/hidden:1 && docker push -q '$private'/hidden:1 > /tmp/push 2>&1 && docker rmi '$private'/hidden:1 > /dev/null && printf "services:\n  a:\n    image: '$private'/hidden:1\n    command: /usr/bin/sleep 9999\n    stop_signal: KILL\n" | paritas compose set hidden - > /dev/null; for i in $(seq 1 60); do paritas compose list | grep -q "^hidden: 1 of 1" && exit 0; sleep 1; done; cat /tmp/push; paritas compose list; exit 1'
check "which is looked up for newer ones" on 'paritas docker updates > /tmp/updates 2>&1; ! grep -q "could not be looked up" /tmp/updates || { cat /tmp/updates; false; }'
check "the password is shown nowhere" eval "web /api/docker -b $work/cookies > $work/docker.json; grep -q '\"user\":\"puller\"' $work/docker.json && ! grep -q 'a secret' $work/docker.json && on '! paritas docker show | grep -q \"a secret\" && ! journalctl -b | grep -q \"a secret\"'"
on 'paritas compose remove hidden > /dev/null; docker rmi '$private'/hidden:1 > /dev/null'
check "there is no newer image yet" on 'paritas docker updates > /tmp/updates 2>&1; grep -q "^no newer images$" /tmp/updates || { cat /tmp/updates; false; }'
check "a newer one is pushed" on 'c=$(docker create paritas-test:1 /usr/bin/bash) && docker commit -m newer $c 127.0.0.1:5000/app:1 > /dev/null && docker rm $c > /dev/null && docker push -q 127.0.0.1:5000/app:1 > /dev/null'
check "it is found, while the container is of the old one" on 'paritas docker updates > /tmp/updates 2>&1; paritas compose list > /tmp/list; grep -q "^1 image has a newer one" /tmp/updates && grep -q "^  127.0.0.1:5000/app:1$" /tmp/updates && grep -q "^app: .*newer images are there" /tmp/list && ! grep -q "^sleeper: .*newer" /tmp/list || { cat /tmp/updates /tmp/list; false; }'
check "the server tells of it by itself, once" on 'for i in $(seq 1 90); do paritas notify list | grep -q "A container has a newer image" && break; sleep 1; done; test $(paritas notify list | grep -c "A container has a newer image") = 1'
check "an update uses it, and then it is not newer any more" on 'paritas compose update app > /dev/null; for i in $(seq 1 60); do paritas compose list | grep -q "^app: 1 of 1 container(s) running$" && exit 0; sleep 1; done; paritas compose list; exit 1'
check "the project goes, with its variables" on 'paritas compose remove app > /dev/null; docker image rm -f 127.0.0.1:5000/app:1 > /dev/null; paritas docker prune > /dev/null; ! test -e /boot/config/paritas/compose/app'

echo "== packages"
check "iperf3 is offered, and not in the image" on 'paritas package list | grep -q "^iperf3 .*not installed" && ! command -v iperf3 > /dev/null'
check "it is installed, without a download" on 'paritas package install iperf3 | grep -q "is installed" && iperf3 --version | grep -q "^iperf 3"'
check "it works" on 'iperf3 -s -1 -D && sleep 1 && iperf3 -c 127.0.0.1 -t 1 | grep -q receiver'
check "the rest of the system still does" on 'paritas status > /dev/null && docker info > /dev/null && test -x /usr/local/sbin/paritas && systemctl is-active -q smbd paritas-web'
check "the web page shows it installed" eval "web /api/packages -b $work/cookies | grep -q '\"installed\":true.*\"name\":\"iperf3\"'"
check "it is removed, and back again" on 'paritas package remove iperf3 > /dev/null && ! test -e /usr/bin/iperf3 && paritas package install iperf3 > /dev/null && test -x /usr/bin/iperf3'
check "the other tools install, side by side" on 'for p in ncdu tmux ddrescue testdisk fio nvme-cli; do paritas package install $p > /dev/null || exit 1; done'
check "ncdu counts a folder" on 'ncdu -o - /etc/paritas | grep -q shares.json'
check "tmux keeps a command running" on 'export TERM=xterm-256color; tmux new -d -s kept "sleep 60" && tmux ls | grep -q "^kept:" && tmux kill-server'
check "ddrescue copies" on 'ddrescue -q /usr/bin/ncdu /run/rescued && cmp /usr/bin/ncdu /run/rescued && rm /run/rescued'
check "TestDisk lists the disks, and PhotoRec is there" on 'cd /run && testdisk /list | grep -q "^Disk /dev/sd" && command -v photorec > /dev/null; r=$?; rm -f /run/testdisk.log; exit $r'
check "fio measures a share" on 'mkdir -p /mnt/user/media/fio && fio --name=test --directory=/mnt/user/media/fio --rw=read --size=16M --unlink=1 | grep -q "READ: bw=" && rmdir /mnt/user/media/fio'
# There is no NVMe drive here for it to list, which it calls an error.
check "nvme runs" on 'nvme version | grep -q "^nvme version"'
check "and they are removed, leaving nothing" on 'for p in ncdu tmux ddrescue testdisk fio nvme-cli; do paritas package remove $p > /dev/null || exit 1; done; for c in ncdu tmux ddrescue testdisk fio nvme; do ! command -v $c > /dev/null || exit 1; done; iperf3 --version > /dev/null'
check "a package there is not is refused" on '! paritas package install nmap 2> /dev/null'
check "what is installed is on the stick" on 'grep -q iperf3 /boot/config/paritas/packages.json'

echo "== remote access"
check "Tailscale is offered, off, and not in the image" on 'paritas package list | grep -q "^tailscale .*not installed" && paritas tailscale show | grep -q "^tailscale  off" && ! command -v tailscaled > /dev/null'
check "a network that is none is refused" on '! paritas tailscale on --route 10.0.0.1 2> /dev/null && ! systemctl is-active -q paritas-tailscale'
if [ -n "${HEADSCALE:-}" ]; then
  # A network of our own: its server, and another device in it, both here.
  ts=$work/ts
  mkdir -p $ts
  unsquashfs -q -d $ts/x "${img%.img}/paritas/packages/tailscale.raw" > /dev/null
  cat > $ts/derp.yaml << 'YAML'
regions:
  900:
    regionid: 900
    regioncode: none
    regionname: none
    nodes: [{name: 900a, regionid: 900, hostname: 127.0.0.1, stunport: -1, derpport: 9}]
YAML
  cat > $ts/config.yaml << YAML
server_url: http://10.0.2.2:$hs_port
listen_addr: 127.0.0.1:$hs_port
metrics_listen_addr: 127.0.0.1:0
grpc_listen_addr: 127.0.0.1:0
noise: {private_key_path: $ts/noise.key}
prefixes: {v4: 100.64.0.0/10, v6: "fd7a:115c:a1e0::/48", allocation: sequential}
derp: {server: {enabled: false}, urls: [], paths: [$ts/derp.yaml], auto_update_enabled: false}
database: {type: sqlite, sqlite: {path: $ts/db.sqlite}}
dns: {magic_dns: true, base_domain: test.example, override_local_dns: false, nameservers: {global: []}}
unix_socket: $ts/hs.sock
unix_socket_permission: "0700"
policy: {mode: file, path: ""}
disable_check_updates: true
YAML
  hs() { "$HEADSCALE" -c $ts/config.yaml "$@"; }
  "$HEADSCALE" -c $ts/config.yaml serve > $ts/hs.log 2>&1 &
  others+=($!)
  for i in $(seq 1 20); do hs users list > /dev/null 2>&1 && break; sleep 1; done
  hs users create test > /dev/null
  user=$(hs users list -o json | python3 -c 'import json, sys; print(json.load(sys.stdin)[0]["id"])')
  hskey=$(hs preauthkeys create -u $user --reusable | tail -1)
  $ts/x/usr/sbin/tailscaled --tun=userspace-networking --state=$ts/away.state --statedir=$ts/away --socket=$ts/away.sock \
    --socks5-server=127.0.0.1:$socks_port --encrypt-state=false --no-logs-no-support > $ts/away.log 2>&1 &
  others+=($!)
  away() { $ts/x/usr/bin/tailscale --socket=$ts/away.sock "$@"; }
  sleep 2
  away up --login-server=http://127.0.0.1:$hs_port --auth-key=$hskey --hostname=away --timeout=30s
  # The server's page, as the device that is away sees it. There is no relay
  # here, and QEMU's network lets nobody in who was not called first: so the
  # server calls.
  from_away() { for i in $(seq 1 30); do on 'tailscale ping -c 1 --timeout 2s away' > /dev/null 2>&1 || true; curl -sk --max-time 5 --socks5-hostname 127.0.0.1:$socks_port "https://$1/api/session" | grep -q password_set && return 0; sleep 1; done; return 1; }
  check "it is turned on, and asks for a login" on "paritas tailscale on --server http://10.0.2.2:$hs_port --route 192.168.99.0/24 > /tmp/ts && grep -q '^log in at http://10.0.2.2:$hs_port/' /tmp/ts && systemctl is-active -q paritas-tailscale && test -x /usr/sbin/tailscaled || { cat /tmp/ts; false; }"
  check "a wrong key is refused, and not repeated" on 'echo tskey-auth-wrong | paritas tailscale login --key > /tmp/ts 2>&1 && exit 1; ! grep -q tskey-auth-wrong /tmp/ts && ! journalctl -b | grep -q tskey-auth-wrong'
  check "it is logged in with a key" on "echo $hskey | paritas tailscale login --key | grep -q 'in your network' && paritas tailscale show | grep -q '^tailscale  on' && ! ls /run/paritas | grep -q key"
  ts_ip=$(on "tailscale ip -4")
  check "the web page says so" eval "web /api/tailscale -b $work/cookies | grep -q '\"state\":\"on\".*'"
  check "a device that is away reaches the web page over it" from_away "$ts_ip"
  check "a network it shares waits to be approved, and then does not" eval "on 'paritas tailscale show | grep -q \"^to approve 192.168.99.0/24\"' && node=\$(hs nodes list -o json | python3 -c 'import json, sys; print([n[\"id\"] for n in json.load(sys.stdin) if n[\"given_name\"] != \"away\"][0])') && hs nodes approve-routes -i \$node -r 192.168.99.0/24 > /dev/null && for i in \$(seq 1 15); do on 'paritas tailscale show | grep -q \"^to approve\"' || break; sleep 1; done; on '! paritas tailscale show | grep -q \"^to approve\"'"
  check "its identity is kept on the stick" on 'for i in $(seq 1 15); do test -s /boot/config/paritas/tailscale-state.json && break; sleep 1; done; grep -q _machinekey /boot/config/paritas/tailscale-state.json'
  check "its package stays while it is on" on '! paritas package remove tailscale 2> /dev/null'
  check "a change of the network leaves it be" on 'networkctl reload && systemctl restart systemd-networkd && sleep 5 && ip rule | grep -q "lookup 52"'
  check "and it is still reached" from_away "$ts_ip"
fi

echo "== file transfer"
# The other computer is this one too: an SSH server beside its own, that
# takes passwords, for a user made for it; and its own Samba.
on 'useradd -m -d /srv/xfer -s /bin/bash xfer && echo "xfer:x fer pass" | chpasswd && mkdir -p /srv/xfer/new/sub && head -c 20M /dev/urandom > /srv/xfer/new/big.bin && echo hi > "/srv/xfer/new/sub/a [b].txt" && echo no > /srv/xfer/new/other.txt && chown -R xfer: /srv/xfer
  ssh-keygen -q -t ed25519 -N "" -f /run/xfer-key && $(command -v sshd) -f /dev/null -h /run/xfer-key -p 2222 -o ListenAddress=127.0.0.1 -o PidFile=/run/xfer.pid -o PasswordAuthentication=yes -o KbdInteractiveAuthentication=no -o UsePAM=no -o Subsystem="sftp internal-sftp"'
transfer() { webpost /api/transfers/start "$1"; }
# Passes on what it reads, and shows it in the log too.
shown() { local all; all=$(cat); echo "  $all" >&2; echo "$all"; }
# Waits for the newest transfer to end, and prints how it did.
transferred() { on 'true'; for i in $(seq 1 60); do web /api/files/jobs -b $work/cookies > $work/jobs.json; python3 -c 'import json, sys
j = [x for x in json.load(open(sys.argv[1]))["jobs"] if x["kind"] == "transfer"][0]
print(j["state"], "|", j.get("message"))
sys.exit(j["state"] == "running")' $work/jobs.json > $work/ended && { cat $work/ended; return 0; }; sleep 1; done; return 1; }
webpost /api/transfers/identify '{"host":"127.0.0.1","port":2222}' > $work/hostkeys.json
check "a computer shows its fingerprint, as SSH prints it" eval "grep -qF \"\$(on 'ssh-keygen -lf /run/xfer-key.pub' | awk '{print \$2}')\" $work/hostkeys.json"
keys=$(python3 -c 'import json, sys; print(json.dumps(json.load(open(sys.argv[1]))["host_keys"]["keys"]))' $work/hostkeys.json)
remote='"protocol":"sftp","host":"127.0.0.1","port":2222,"user":"xfer","host_keys":'$keys
check "its folder is listed over SFTP" eval "webpost /api/transfers/list '{\"remote\":{$remote},\"password\":\"x fer pass\",\"path\":\"new\"}' | grep -q '\"name\":\"big.bin\"'"
check "a wrong password is said" eval "webpost /api/transfers/list '{\"remote\":{$remote},\"password\":\"wrong\",\"path\":\"\"}' | grep -q 'password was refused'"
# Its own SSH server's key: a real one, of another computer.
other=${remote/"$keys"/"[\"$(on 'cut -d" " -f1,2 /etc/ssh/ssh_host_ed25519_key.pub')\"]"}
check "another host key is refused" eval "test '$other' != '$remote' && grep -q 'ssh-ed25519 AAAA' <<< '$other' && webpost /api/transfers/list '{\"remote\":{$other},\"password\":\"x fer pass\",\"path\":\"\"}' | grep -q 'not the one confirmed'"
on 'mkdir -p /mnt/user/media/in /etc/paritas-trap && ln -sfn /etc/paritas-trap /mnt/user/media/in/sub'
transfer "{\"remote\":{$remote},\"password\":\"x fer pass\",\"direction\":\"get\",\"remote_path\":\"new\",\"place\":\"share/media\",\"path\":\"in\",\"names\":[\"sub\"]}" > /dev/null
transferred > $work/trap || true
check "a link in the folder leads the files nowhere" on 'test -z "$(ls -A /etc/paritas-trap)" && rm /mnt/user/media/in/sub && rmdir /etc/paritas-trap'
check "files are copied here over SFTP: those chosen, and no others" eval "transfer '{\"remote\":{$remote},\"password\":\"x fer pass\",\"direction\":\"get\",\"remote_path\":\"new\",\"place\":\"share/media\",\"path\":\"in\",\"names\":[\"big.bin\",\"sub\"]}' | grep -q job && transferred | shown | grep -q '^done | 2 files copied' && on 'cmp /srv/xfer/new/big.bin /mnt/user/media/in/big.bin && test -f \"/mnt/user/media/in/sub/a [b].txt\" && ! test -e /mnt/user/media/in/other.txt'"
check "they belong as the share's files do" on 'test "$(stat -c %u:%g /mnt/user/media/in/big.bin "/mnt/user/media/in/sub/a [b].txt" | sort -u)" = "$(stat -c %u:%g /mnt/user/media/in)"'
check "copied again, those there stay" eval "on 'echo mine > /mnt/user/media/in/big.bin' && transfer '{\"remote\":{$remote},\"password\":\"x fer pass\",\"direction\":\"get\",\"remote_path\":\"new\",\"place\":\"share/media\",\"path\":\"in\",\"names\":[\"big.bin\"]}' > /dev/null && transferred | grep -q 'there already' && on 'grep -q mine /mnt/user/media/in/big.bin'"
scp=${remote/sftp/scp}
check "a file is copied there over SCP, with a password" eval "transfer '{\"remote\":{$scp},\"password\":\"x fer pass\",\"direction\":\"put\",\"existing\":\"replace\",\"remote_path\":\"/srv/xfer\",\"place\":\"share/media\",\"path\":\"in\",\"names\":[\"sub\"]}' > /dev/null && transferred | shown | grep -q '^done' && on 'test -f \"/srv/xfer/sub/a [b].txt\"'"
webpost /api/transfers/key '{}' > /dev/null
web /api/transfers -b $work/cookies | python3 -c 'import json, sys; print(json.load(sys.stdin)["transfers"]["key"])' | on 'mkdir -p /srv/xfer/.ssh && cat > /srv/xfer/.ssh/authorized_keys && chown -R xfer: /srv/xfer/.ssh && chmod -R go= /srv/xfer/.ssh'
check "and copied here over SCP, with this server's own key" eval "transfer '{\"remote\":{$scp},\"direction\":\"get\",\"existing\":\"replace\",\"remote_path\":\"/srv/xfer/new\",\"place\":\"share/media\",\"path\":\"in\",\"names\":[\"other.txt\"]}' > /dev/null && transferred | shown | grep -q '^done' && on 'grep -q no /mnt/user/media/in/other.txt && test \"\$(stat -c %u:%g /mnt/user/media/in/other.txt)\" = \"\$(stat -c %u:%g /mnt/user/media/in)\"'"
smb='"protocol":"smb","host":"127.0.0.1","user":"tuser"'
check "a file is copied over Samba" eval "transfer '{\"remote\":{$smb},\"password\":\"user pass\",\"direction\":\"get\",\"remote_path\":\"media/in\",\"place\":\"share/media\",\"path\":\"\",\"names\":[\"other.txt\"]}' > /dev/null && transferred | shown | grep -q '^done | 1 file copied' && on 'grep -q no /mnt/user/media/other.txt'"
# This server's Samba takes no guest who gives a name; most others do.
on 'mkdir -p /run/xsmb/pub && echo hi > /run/xsmb/pub/open.txt && chmod -R a+rX /run/xsmb && printf "[global]\nmap to guest = Bad User\nsmb ports = 4455\ninterfaces = lo\nbind interfaces only = yes\nprivate dir = /run/xsmb\nlock directory = /run/xsmb\nstate directory = /run/xsmb\ncache directory = /run/xsmb\npid directory = /run/xsmb\nncalrpc dir = /run/xsmb/rpc\n[pub]\npath = /run/xsmb/pub\nguest ok = yes\n" > /run/xsmb/smb.conf && systemd-run -q --unit=xsmb "$(command -v smbd)" -F --no-process-group -s /run/xsmb/smb.conf; sleep 2'
check "a guest is let in where guests are" eval "webpost /api/transfers/list '{\"remote\":{\"protocol\":\"smb\",\"host\":\"127.0.0.1\",\"port\":4455},\"path\":\"pub\"}' | shown | grep -q open.txt"
check "and told where they are not" eval "webpost /api/transfers/list '{\"remote\":{\"protocol\":\"smb\",\"host\":\"127.0.0.1\"},\"path\":\"\"}' | shown | grep -q 'lets no guests in'"
check "a connection is kept without its password" eval "webpost /api/transfers/save '{\"name\":\"Old NAS\",$smb,\"path\":\"media\"}' | grep -q 'is kept' && on 'grep -q \"Old NAS\" /boot/config/paritas/transfers.json && ! grep -rqs \"user pass\" /boot/config/paritas /run/paritas'"
check "nothing of the transfers is left behind" on 'sleep 2; ! ls /run/paritas | grep -q transfer- && ! mount | grep -q /run/paritas/transfer && ! systemctl list-units --all | grep -q paritas-transfer && ! journalctl -b | grep -qE "x fer pass|user pass"'
on 'systemctl stop xsmb; rm -r /run/xsmb; kill $(cat /run/xfer.pid); userdel -rf xfer 2> /dev/null; rm -r /run/xfer-key* /mnt/user/media/in /mnt/user/media/other.txt'

echo "== Cache"
d5dev=$(on "readlink -f $(disk DISK5)")
check "a disk of the array is refused as the cache" eval "webpost /api/cache '{\"disk\":\"$d2dev\",\"erase\":true}' | grep -q error"
check "make the cache from the web page" eval "webpost /api/cache '{\"disk\":\"$d5dev\"}' | tee $work/cache.json | grep -q 'is the cache (xfs)' || { cat $work/cache.json; false; }"
check "it is mounted on /mnt/cache" on 'findmnt -no FSTYPE /mnt/cache | grep -qx xfs'
check "the web page shows it" eval "web /api/status -b $work/cookies | grep -q '\"mount_point\":\"/mnt/cache\"'"
check "a share writes to it first" on 'paritas share set media --cache yes > /dev/null && head -c 5M /dev/urandom > /mnt/user/media/cached.bin && cd /mnt/user/media && sha256sum cached.bin > cached.sum && test -f /mnt/cache/media/cached.bin && ! ls /mnt/disk*/media/cached.bin 2> /dev/null'
check "and it is not yet protected by parity" on 'sleep 16; paritas cache show | grep -q "^waiting "'
check "the cache's settings are on the stick" on 'grep -q "\"cache\": \"yes\"" /boot/config/paritas/shares.json && grep -q "\"uuid\"" /boot/config/paritas/shares.json'

# System settings: from the web page (root's password), and from the
# shell (the rest). QEMU's network gives 10.0.2.15; set it as a fixed
# address, so SSH keeps working.
check "the web page shows the system's settings" eval "web /api/system -b $work/cookies | grep -q '\"managed\":true'"
check "root has no password yet" on 'paritas system show | grep -q "no password"'
# A console login (a terminal, a login shell, not over SSH) asks for one
# first; one over SSH, which took a key, does not.
console='env -u SSH_CONNECTION -u SSH_CLIENT -u SSH_TTY script -qec'
check "an SSH login is not asked for a root password" on "script -qec 'bash -l -c \"echo SHELL-REACHED\"' /dev/null < /dev/null | grep -q SHELL-REACHED"
check "a console login gets no shell without choosing a root password" on "printf 'one pass 1\ntwo pass 2\n%.0s' 1 2 3 | $console 'bash -l -c \"echo SHELL-REACHED\"' /dev/null | { ! grep -q SHELL-REACHED; } && paritas system show | grep -q 'no password'"
check "and one chosen there gives the shell, and is kept" on "printf 'console pass 0\nconsole pass 0\n' | $console 'bash -l -c \"echo SHELL-REACHED\"' /dev/null | grep -q SHELL-REACHED && paritas system show | grep -q 'password set' && test -s /boot/config/users/root"
check "no HSTS with the self-signed certificate" eval "! web / -D - -o /dev/null | grep -qi strict-transport-security"
check "set root's password from the web page" eval "webpost /api/system/root-password '{\"password\":\"console pass 1\"}' | grep -q done"
iface=$(on 'paritas system show' | awk '/10\.0\.2\.15/ {print $1}')
[ -n "$iface" ] || fail "find the network interface"
check "set host name, time zone and a fixed address" on "paritas system set --hostname tower --timezone Europe/London --address 10.0.2.15/24 --interface $iface --gateway 10.0.2.2 --dns 10.0.2.3 > /dev/null"
sleep 5
check "SSH still answers" on true
check "a network change waits to be confirmed, off the stick" on 'paritas system show | grep -q "confirm" && grep -q 10.0.2.15 /etc/systemd/network/10-paritas.network && ! test -e /boot/config/network/10-paritas.network'
check "confirm it" on 'paritas system confirm-network | grep -q kept && grep -q 10.0.2.15 /boot/config/network/10-paritas.network'
# Undoing it reapplies the network, which drops SSH connections: each
# look is a connection of its own.
check "a change not confirmed is put in effect" on 'paritas system set --address 10.0.2.15/24 --interface '"$iface"' --gateway 10.0.2.2 --dns 10.0.2.4 > /dev/null && grep -q 10.0.2.4 /etc/systemd/network/10-paritas.network'
for i in $(seq 1 40); do
  sleep 5
  on 'grep -q 10.0.2.3 /etc/systemd/network/10-paritas.network' 2> /dev/null && break
done
check "and is undone by itself, with a notification" on 'grep -q 10.0.2.3 /etc/systemd/network/10-paritas.network && paritas notify list | grep -q "network change was undone"'
on 'paritas system set --address 10.0.2.15/24 --interface '"$iface"' --gateway 10.0.2.2 --dns 10.0.2.4 > /dev/null && { setsid paritas system revert-network > /tmp/revert.out 2>&1 < /dev/null & }'
sleep 10
check "and one undone at once" on 'grep -q "went back" /tmp/revert.out && grep -q 10.0.2.3 /etc/systemd/network/10-paritas.network'
check "the settings' format is stamped" on 'grep -q "\"format\": 1" /boot/config/format.json'
check "a VLAN with an address waits to be confirmed as well" on 'paritas system set --vlan '"$iface"'.20=198.51.100.7/24 --vlan '"$iface"'.21 > /dev/null; sleep 5; ip -4 -o address show dev '"$iface"'.20 | grep -q 198.51.100.7/24 && ip -d link show '"$iface"'.21 | grep -q "id 21" && ! ls /boot/config/network | grep -q 12-paritas && paritas system confirm-network > /dev/null && ls /boot/config/network | grep -v "\.tmp$" | grep -c "12-paritas-" | grep -q 4 && ip -4 -o address show dev '"$iface"' | grep -q 10.0.2.15'
check "add an SSH key" on 'cp /root/.ssh/authorized_keys /tmp/keys && echo "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExtraKeyForTheBootTest0000 extra@test" >> /tmp/keys && paritas system set --ssh-keys /tmp/keys > /dev/null'
check "the system settings are on the stick" on 'grep -q tower /boot/config/hostname && grep -q Europe/London /boot/config/timezone && grep -q 10.0.2.15 /boot/config/network/10-paritas.network && test -s /boot/config/users/root && grep -q extra@test /boot/config/ssh/authorized_keys'
check "a bad setting is refused" eval "! on 'paritas system set --hostname \"no good\"' 2> /dev/null"
shutdown

echo "== second boot"
STRICT=yes boot
pass "the SSH host key was kept"
check "so was the volume ID, which it starts by, and the machine's ID" on 'grep -q "paritas.stick=$(findmnt -no UUID /boot) " /proc/cmdline && grep -qx "$(cat /etc/machine-id)" /boot/config/state/machine-id && grep -q "systemd.machine_id=$(cat /etc/machine-id)" /proc/cmdline'
# With both systems and settings on the stick (and Docker's image, on a
# stick written by paritas-usb): still only the system in RAM.
check "only the system is in RAM again, and the stick writable" on 'test "$(ls /run/live/medium)" = filesystem.squashfs && findmnt -no OPTIONS /boot | grep -q "^rw,"'
for i in $(seq 1 60); do on 'paritas status | grep -q "served by process"' && break; sleep 5; done
check "the array started by itself" on 'paritas status | grep -q "served by process"'
check "with its three data disks" on 'paritas status | grep -q "disk 3 .*active"'
check "Docker and its project start by themselves" on 'for i in $(seq 1 60); do paritas compose list 2> /dev/null | grep -q "1 of 1 container(s) running" && exit 0; sleep 2; done; exit 1'
check "the registry's login and certificate are there again" on 'grep -q "'$private'" /root/.docker/config.json && test "$(stat -c %a /root/.docker/config.json)" = 600 && test -s /etc/docker/certs.d/'$private'/ca.crt && docker pull -q '$private'/hidden:1 > /dev/null && paritas docker registry remove '$private' > /dev/null && ! grep -q "'$private'" /root/.docker/config.json && ! test -e /etc/docker/certs.d/'$private''
check "the share and its file are back" on 'sleep 5; test "$(cat /mnt/user/media/file.txt)" = kept'
check "the cache is mounted again, its file in the share" on 'for i in $(seq 1 30); do findmnt -no FSTYPE /mnt/cache | grep -qx xfs && test -f /mnt/user/media/cached.bin && exit 0; sleep 2; done; exit 1'
check "the mover moves it to the array" on 'paritas cache mover start > /dev/null && for i in $(seq 1 60); do ! test -e /mnt/cache/media/cached.bin && ls /mnt/disk*/media/cached.bin > /dev/null 2>&1 && exit 0; sleep 2; done; exit 1'
check "and it reads the same" on 'cd /mnt/user/media && sha256sum -c --quiet cached.sum && paritas cache show | grep -q "last run just now: 2 file(s) moved"'
check "the user is back" on 'id tuser > /dev/null'
check "and signs in over SMB" smbclient -p $smb_port -U 'tuser%user pass' //127.0.0.1/media -c 'get file.txt /dev/null'
check "the web password was kept" eval "web /api/login -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d '{\"password\":\"web test pass\"}' | grep -q csrf"
check "and the login of a user" who tuser 'web of tuser'
check "so was the web certificate" on 'test -s /boot/config/state/web-cert.pem'
check "the host name was kept" on 'test "$(hostname)" = tower'
check "the time zone was kept" on 'test "$(readlink /etc/localtime)" = /usr/share/zoneinfo/Europe/London'
check "the fixed address was kept" on 'ip -o -4 address show | grep 10.0.2.15/24 | grep -vq dynamic'
check "root's password was kept" on 'paritas system show | grep -q "password set"'
check "the first boot's whole log was kept at shutdown" on 'paritas system logs | grep -q "the whole log" && paritas system logs last | grep -q "Started paritas.service"'
check "the SSH keys were kept" on 'grep -q extra@test /root/.ssh/authorized_keys'
# Device names can change between boots: look disk 1's up again. (The
# cache is not an array disk: it is mounted directly.)
d2dev=$(on "readlink -f $d2")
check "at boot, the array disks' partitions are made read-only" on "test \"\$(blockdev --getro ${d2dev}2)\" = 1 && test \"\$(blockdev --getro ${d2dev}1)\" = 1 && udevadm info ${d2dev}2 | grep -q UDISKS_IGNORE=1"
check "early boot mounted no array disk directly" on 'c=$(findmnt -no SOURCE /mnt/cache | sed "s#^/dev/##"); ! journalctl -k -b | grep -E "(XFS|EXT4-fs) \(sd" | grep -v "(${c:-none})"'
check "the VLANs are there after the restart, with their address" on 'ip -4 -o address show dev '"$iface"'.20 | grep -q 198.51.100.7/24 && paritas system show | grep -q "^VLAN 21 .*no address"'
check "back to DHCP, with no VLANs" on 'paritas system set --dhcp --vlan none > /dev/null && sleep 8 && paritas system confirm-network > /dev/null && ! ls /boot/config/network | grep -q paritas && ! ip link show '"$iface"'.20 > /dev/null 2>&1'
check "SSH answers over DHCP" on true
if [ -n "${HEADSCALE:-}" ]; then
  check "Tailscale is back after the restart, as the same device" eval "on 'for i in \$(seq 1 30); do [ \"\$(tailscale ip -4 2> /dev/null)\" = $ts_ip ] && exit 0; sleep 1; done; tailscale status; exit 1' && from_away $ts_ip"
  on 'paritas stop > /dev/null'
  check "and does without the array" from_away "$ts_ip"
  on 'paritas start > /dev/null'
fi
check "a warning is kept on the stick as it comes" on 'logger -p user.warning "boot test: before the crash"; for i in $(seq 1 45); do grep -qs "before the crash" /boot/config/logs/*-warnings.log && exit 0; sleep 1; done; exit 1'
check "write a file, then crash without syncing" on 'echo crashed > /mnt/user/media/crash.txt; echo 1 > /proc/sys/kernel/sysrq; (sleep 1; echo b > /proc/sysrq-trigger) > /dev/null 2>&1 < /dev/null &'
sleep 5
kill $qemu 2> /dev/null || true; qemu=
for i in $(seq 1 30); do pgrep -f "file=$work/stick.img" > /dev/null || break; sleep 1; done

echo "== third boot, after a crash"
boot
for i in $(seq 1 60); do on 'paritas status | grep -q "served by process"' && break; sleep 5; done
check "the array started after the crash" on 'paritas status | grep -q "served by process"'
check "early boot mounted no array disk directly" on 'c=$(findmnt -no SOURCE /mnt/cache | sed "s#^/dev/##"); ! journalctl -k -b | grep -E "(XFS|EXT4-fs) \(sd" | grep -v "(${c:-none})"'
check "the unclean stop was noticed" on 'journalctl -u paritas -b | grep -q "not stopped cleanly"'
# Notified once the catch-up is done, after Docker has started.
check "and notified" on 'for i in $(seq 1 60); do paritas notify list | grep -q "The array was not stopped cleanly" && exit 0; sleep 2; done; exit 1'
check "the earlier file is intact" on 'sleep 3; test "$(cat /mnt/user/media/file.txt)" = kept'
check "the crashed boot's warnings are still there" on 'paritas system logs | grep -q "warnings and errors" && grep -qs "before the crash" /boot/config/logs/*-warnings.log'
check "the dirty regions were resynced" on 'for i in $(seq 1 60); do paritas status | grep -q "dirty      0" && exit 0; sleep 2; done; exit 1'
[ -z "${HEADSCALE:-}" ] || check "Tailscale is back after a crash too" from_away "$ts_ip"
[ -z "${HEADSCALE:-}" ] || check "and is turned off, its identity kept" on 'paritas tailscale off > /dev/null && ! systemctl is-active -q paritas-tailscale && ! ip link show tailscale0 > /dev/null 2>&1 && test -s /boot/config/paritas/tailscale-state.json'
check "the stick was repaired at boot, after the crash" on 'journalctl -b -u paritas-flash | grep -q "repaired the stick"'
check "and is writable: it is watched and not read-only" on 's=$(paritas system stick); echo "$s" | grep -Eq "^stick +/dev/sd[a-z]+1, .* free of" || { echo "$s"; exit 1; }'
check "the server did not complain of it" on '! paritas notify list | grep -q "USB stick is"'
check "format disk 2 too" on 'paritas format disk2 --yes > /dev/null && findmnt -no FSTYPE /mnt/disk2 | grep -q xfs'
echo "== shares: placing files, and the recycle bin"
check "every way of placing files works" on 'for a in most-free fill-up least-used; do for k in yes no; do paritas share set tryout --allocation $a --keep-together $k > /dev/null; mountpoint -q /mnt/user/tryout && echo x > /mnt/user/tryout/x || { echo "$a, kept together: $k"; paritas share list; exit 1; }; umount /mnt/user/tryout; done; done; paritas share set tryout > /dev/null; paritas share remove tryout --delete-files > /dev/null'
on 'paritas share set binned --smb public --recycle 30 > /dev/null; mkdir -p /mnt/disk2/binned/far; for i in 1 2; do echo $i > /mnt/disk2/binned/far/$i.txt; done; chmod -R a+rwX /mnt/disk*/binned; sleep 1'
smb_binned() { smbclient -p $smb_port -N //127.0.0.1/binned -c "$1" > $work/smb.out 2>&1 || true; }
smb_binned 'cd far; del 1.txt'
on 'paritas share set binned --keep-together yes > /dev/null; sleep 1'
smb_binned 'cd far; del 2.txt'
kept_in_bin() { on 'test "$(cat /mnt/user/binned/.recycle/far/1.txt)$(cat /mnt/user/binned/.recycle/far/2.txt)" = 12 && ! ls /mnt/user/binned/far/*.txt 2> /dev/null' || { cat $work/smb.out; on 'find /mnt/disk*/binned; tail -5 /var/log/samba/log.smbd'; false; }; }
check "what is deleted over the network is kept, folders kept together or not" kept_in_bin
check "and put back" on 'paritas share bin binned --restore .recycle/far | grep -q "2 files put back" && test "$(cat /mnt/user/binned/far/2.txt)" = 2'
smb_binned 'cd far; del 2.txt'
check "or emptied" on 'test -f /mnt/user/binned/.recycle/far/2.txt && paritas share bin binned --empty | grep -q "is empty: 1 file" && ! ls -A /mnt/disk*/binned/.recycle 2> /dev/null | grep -q far && paritas share remove binned --delete-files > /dev/null'
check "a share is renamed, with its files on every disk" on 'paritas share set naming --smb public --recycle 7 > /dev/null; echo one > /mnt/disk1/naming/a; mkdir -p /mnt/disk2/naming; echo two > /mnt/disk2/naming/b; paritas share rename naming "New Name" | grep -q "is New Name now" && test "$(cat "/mnt/user/New Name/a" "/mnt/user/New Name/b" | tr -d "\n")" = onetwo && ! ls -d /mnt/disk*/naming /mnt/user/naming 2> /dev/null && paritas share list | grep -A3 "^New Name" | grep -q "SMB public" && ! paritas share rename "New Name" media 2> /dev/null'
check "but not while it is in use" on 'sleep 60 < "/mnt/user/New Name/a" & sleep 1; ! paritas share rename "New Name" other > /tmp/out 2>&1; kill %1; grep -q "in use by sleep" /tmp/out && test -f "/mnt/user/New Name/a" && paritas share list | grep -A3 "^New Name" | grep -q "SMB public" && sleep 1 && paritas share remove "New Name" --delete-files > /dev/null || { cat /tmp/out; paritas share list; false; }'
echo "== snapshots of a share"
on 'paritas share set papers --smb public --cache no --snapshots hourly=24,daily=7 > /dev/null; mkdir -p /mnt/disk1/papers/{now,next} /mnt/disk2/papers/far; echo 1.0 > /mnt/disk1/papers/now/version; echo 1.1 > /mnt/disk1/papers/next/version; touch -d 2024-01-01 /mnt/disk1/papers/n*/version
  echo first > /mnt/user/papers/note.txt; for i in 1 2 3; do head -c 2M /dev/urandom > /mnt/disk2/papers/far/$i; done; chmod -R a+rwX /mnt/disk*/papers; cat > /tmp/snaps << "END"
first() { ls -d /mnt/snapshots/papers/@GMT* 2> /dev/null | head -1; }
last() { ls -d /mnt/snapshots/papers/@GMT* 2> /dev/null | tail -1; }
END
  cd /mnt/user/papers; find . -type f | sort | xargs sha256sum > /root/papers.sum'
check "one is taken by itself, with the files of every disk" on '. /tmp/snaps; for i in $(seq 1 60); do [ -n "$(first)" ] && break; sleep 1; done; paritas share snapshots papers; cd "$(first)" && sha256sum -c --quiet /root/papers.sum && ! touch x 2> /dev/null && ! echo x 2> /dev/null > note.txt && grep -qx first note.txt'
check "one is taken by hand, with what changed, folders that changed places too" on '. /tmp/snaps; sleep 2; cd /mnt/user/papers; echo second > note.txt; mv now old; mv next now; rm far/2; paritas share snapshots papers --take "Before the move" | grep -q "Before the move"; test "$(cat "$(first)"/{note.txt,now/version} | xargs)" = "first 1.0" && test "$(cat "$(last)"/{note.txt,now/version} | xargs)" = "second 1.1" && test -s "$(first)/far/2" && ! test -e "$(last)/far/2"'
previous() { local t; smbclient -p $smb_port -N //127.0.0.1/papers -c 'allinfo note.txt' > $work/smb.out 2>&1; t=$(grep -o '^@GMT-[0-9.-]*' $work/smb.out | tail -1); [ "$(grep -c '^@GMT-' $work/smb.out)" = 2 ] && smbclient -p $smb_port -N //127.0.0.1/papers -c "get $t\\note.txt $work/note.txt" >> $work/smb.out 2>&1 && grep -qx first $work/note.txt || { cat $work/smb.out; false; }; }
check "Windows finds them as previous versions" previous
check "a disk is checked meanwhile, and is back in them" on '. /tmp/snaps; paritas fsck disk2 > /dev/null; for i in $(seq 1 60); do mountpoint -q /mnt/disk2 && break; sleep 1; done; sleep 1; cd "$(first)" && sha256sum -c --quiet /root/papers.sum'
check "one is removed, the others stay" on '. /tmp/snaps; old=$(basename "$(first)"); paritas share snapshots papers --remove 1 > /dev/null && test "$(basename "$(first)")" = "$old" && test "$(basename "$(last)")" = "$old" && for i in $(seq 1 30); do ls -A /mnt/disk1/.snapshots/.gone | grep -q . || exit 0; sleep 1; done; ls -A /mnt/disk1/.snapshots/.gone; exit 1'
check "they have the share's new name, and go with it" on 'paritas share rename papers letters > /dev/null && (cd /mnt/snapshots/letters/@GMT* && sha256sum -c --quiet /root/papers.sum) && ! test -e /mnt/snapshots/papers && paritas share remove letters --delete-files > /dev/null && ! test -e /mnt/snapshots/letters && ! ls -d /mnt/disk*/.snapshots/letters 2> /dev/null'
echo "== a filesystem is checked and repaired"
check "disk 2 is in order" on 'paritas fsck disk2 > /tmp/out && grep -q "is in order" /tmp/out && mountpoint -q /mnt/disk2 || { cat /tmp/out; false; }'
# A part of its bookkeeping is lost, as a bad write leaves it.
on 'echo safe > /mnt/disk2/safe.txt; sync; echo 3 > /proc/sys/vm/drop_caches; d=$(findmnt -no SOURCE /mnt/disk2); b=$(xfs_info /mnt/disk2 | sed -n "s/^data .*bsize=\([0-9]*\).*/\1/p"); a=$(xfs_info /mnt/disk2 | sed -n "s/.*agsize=\([0-9]*\) blks.*/\1/p"); dd if=/dev/zero of=$d bs=$b seek=$((a * 2)) count=1 conv=notrunc oflag=direct 2> /dev/null'
check "damage is found, and left alone" on '! paritas fsck disk2 > /tmp/out 2>&1; grep -q "is damaged. Nothing was changed" /tmp/out && paritas notify list | grep -q "Disk 2: filesystem damaged" || { cat /tmp/out; false; }'
check "and repaired" on 'paritas fsck disk2 --repair > /tmp/out 2>&1 && grep -q "checked and repaired" /tmp/out && mountpoint -q /mnt/disk2 && test "$(cat /mnt/disk2/safe.txt)" = safe && paritas fsck disk2 | grep -q "is in order" || { tail -20 /tmp/out; false; }'
check "and parity agrees with the repair" on 'rm /mnt/disk2/safe.txt; paritas check > /dev/null; for i in $(seq 1 120); do paritas status | grep "^check  *last" && break; sleep 1; done; paritas status | grep "^check  *last" | grep -q ": 0 mismatched byte(s)" || { paritas status; false; }'
check "the time servers can be chosen" on 'paritas system set --time-servers "192.0.2.1, ntp.example.com" > /dev/null && grep -qx "NTP=192.0.2.1 ntp.example.com" /etc/systemd/timesyncd.conf.d/paritas.conf && test $(wc -l < /boot/config/timeservers) = 2 && ! paritas system set --time-servers "a b/c" 2> /dev/null'
# Two minutes ahead, and back. (The login of before the restart does not count any more.)
weblogin || fail "log in to the web page"
csrf=$(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login.json)
clock_set() { webpost /api/system/clock "{\"time\":$(($(date +%s) + $1))}" | grep -q 'clock set to' && on 'd=$(($(date +%s) - $(cat /sys/class/rtc/rtc0/since_epoch))); test $d -ge -2 && test $d -le 2'; }
on 'systemctl stop systemd-timesyncd; rm -f /run/systemd/timesync/synchronized'
check "set by hand, the hardware clock is set too" clock_set 120
check "and back" clock_set 0
check "its settings are backed up to the array" on 'paritas system backup | grep -q "backed up to /mnt/disk1/.paritas/stick-backups/stick-" && tar -tf "$(ls /mnt/disk1/.paritas/stick-backups/stick-*.tar | tail -n 1)" | grep -qx config/paritas/shares.json'
check "only the shares are restored from it, and used at once" on 'cp /boot/config/hostname /tmp/name; paritas share set later --smb public > /dev/null; paritas share set media --allocation fill-up > /dev/null; b=$(ls /mnt/disk1/.paritas/stick-backups/stick-*.tar | tail -n 1); paritas system restore "$b" --only shares --yes > /tmp/out && ! grep -q "restart" /tmp/out && paritas share list | grep -A3 "^media" | grep -q most-free && cmp /boot/config/hostname /tmp/name && ! grep -q "\"later\"" /boot/config/paritas/shares.json && paritas share remove later --delete-files > /dev/null || { cat /tmp/out; paritas share list; false; }'
check "on every data disk" on 'ls /mnt/disk2/.paritas/stick-backups/stick-*.tar > /dev/null && paritas system stick | grep -q "and 1 copy(ies) on other disks"'
check "but not again while they are the same" on 'paritas system backup | grep -q "not changed"'
check "the backups are root's only" on 'test "$(stat -c %a /mnt/disk1/.paritas/stick-backups)" = 700'
echo "== a disk is emptied"
# Files of many kinds on disk 2: small, nested, linked, and a virtual
# machine's disk that is mostly holes.
check "make files on disk 2" on 'set -e; paritas share set moving > /dev/null; d=/mnt/disk2/moving; mkdir -p $d/a/b; for i in $(seq 1 40); do head -c 200K /dev/urandom > $d/a/b/$i; done; chmod 640 $d/a/b/2; ln $d/a/b/1 $d/a/hard; ln -s b/1 $d/a/soft; truncate -s 300M $d/vm.img; head -c 1M /dev/urandom | dd of=$d/vm.img bs=1M seek=100 conv=notrunc status=none; cd $d; find . -type f | sort | xargs sha256sum > /tmp/moving.sum; test $(wc -l < /tmp/moving.sum) = 42'
check "the disk Docker is on is refused, saying so" on '! paritas empty plan disk1 > /tmp/plan1 2>&1 && grep -q "Docker keeps its data on disk 1" /tmp/plan1 && ! paritas empty start 2> /dev/null || { cat /tmp/plan1; false; }'
check "disk 2 is planned, and nothing moved" on 'paritas empty plan disk2 > /tmp/plan2 && grep -q "moving: 43 file(s).* to disk 1" /tmp/plan2 && test -f /mnt/disk2/moving/a/b/1 && ! test -e /mnt/disk1/moving/a/b/1 || { cat /tmp/plan2; false; }'
check "a file in use stays, the others move" on 'setsid sleep 900 < /mnt/disk2/moving/a/b/3 > /dev/null 2>&1 & sleep 1; paritas empty start > /dev/null; for i in $(seq 1 60); do paritas empty show | grep -q "^waiting: files in use" && break; sleep 1; done; test "$(cd /mnt/disk2/moving && find . -type f)" = ./a/b/3 || { paritas empty show; find /mnt/disk2/moving; false; }'
check "every file reads the same through the share" on 'cd /mnt/user/moving && sha256sum -c --quiet /tmp/moving.sum'
check "a new file goes to another disk" on 'echo new > /mnt/user/moving/a/b/new && test -f /mnt/disk1/moving/a/b/new && ! test -e /mnt/disk2/moving/a/b/new'
check "it goes on by itself after a restart" on 'pkill -f "^sleep 900"; systemctl reset-failed paritas; systemctl restart paritas; for i in $(seq 1 90); do paritas empty show 2> /dev/null | grep -q "^Disk 2 is empty" && exit 0; sleep 1; done; paritas empty show; exit 1'
check "nothing is left on disk 2, and it is told" on '! test -e /mnt/disk2/moving && ! test -e /mnt/disk2/.paritas-mover && paritas notify list | grep -q "Disk 2 is empty"'
check "links, modes and holes are as they were" on 'd=/mnt/disk1/moving; cd /mnt/user/moving && sha256sum -c --quiet /tmp/moving.sum && test $(stat -c %i $d/a/b/1) = $(stat -c %i $d/a/hard) && test "$(readlink $d/a/soft)" = b/1 && test $(stat -c %a $d/a/b/2) = 640 && test $(du -k $d/vm.img | cut -f1) -lt 4096 || { ls -lsi $d $d/a; false; }'
check "and parity agrees with every disk" on 'paritas check > /dev/null; for i in $(seq 1 120); do paritas status | grep "^check  *last" && break; sleep 2; done; paritas status | grep "^check  *last" | grep -q ": 0 mismatched byte(s)" || { paritas status; false; }'
check "the disk is used again when asked" on 'paritas empty stop | grep -q "takes new files again" && paritas empty show | grep -q "no disk" && paritas share remove moving --delete-files > /dev/null && ! test -e /mnt/disk1/moving'

check "the web page lists the logs kept" eval "web /api/login -c $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d '{\"password\":\"web test pass\"}' > /dev/null && web /api/logs -b $work/cookies | grep -q 'warnings.log' && web /api/logs/current -b $work/cookies -o $work/current.log && grep -q paritas $work/current.log"
check "the web page gives them to download" eval "web /api/login -c $work/cookies -H 'Origin: https://localhost' -H 'Content-Type: application/json' -d '{\"password\":\"web test pass\"}' > $work/login3.json && web /api/stick/archive -b $work/cookies -o $work/settings.tar && { tar -tf $work/settings.tar | grep -x config/hostname > /dev/null || { cat $work/login3.json; head -c 400 $work/settings.tar; false; }; }"
# The same backup, sent back.
upload_settings() { web /api/stick/upload -b $work/cookies -H 'Origin: https://localhost' -H "X-Paritas-CSRF: $(sed -n 's/.*"csrf":"\([^"]*\)".*/\1/p' $work/login3.json)" -H 'Content-Type: application/x-tar' --data-binary "@$1"; }
upload_settings $work/settings.tar > $work/restored.json || true
check "and takes them back, to restore them" eval "grep -q 'were restored from' $work/restored.json || { cat $work/restored.json; false; }"
check "but nothing that is no backup, and nothing without a login" eval "upload_settings $work/login3.json | grep -q error && web /api/stick/upload -H 'Origin: https://localhost' --data-binary @$work/settings.tar | grep -q 'log in first'"
check "and keeps no copy" on '! ls -A /var/cache/paritas-web | grep -q settings'
check "a server ended by request stays ended" on 'paritas stop --exit > /dev/null && sleep 20 && ! systemctl is-active --quiet paritas && test "$(systemctl show -p NRestarts --value paritas)" = 0'
shutdown

# Some of them only: BOOT_TEST_PARTS="copies disks".
read -ra parts <<< "${BOOT_TEST_PARTS:-missing updates disks machines copies alone crash newstick stops remotes arrays pools locked wifi hotspot cuts torn}"
together=${BOOT_TEST_TOGETHER:-$(awk '/^MemAvailable/ { print ($2 > 16 * 1024 * 1024) ? "yes" : "no" }' /proc/meminfo)}
echo "== the rest: ${parts[*]} (side by side: $together)"
if [ -n "${BOOT_TEST_SAVE:-}" ]; then
  # To run a part again by itself, from here:
  #   BOOT_TEST_BASE=$BOOT_TEST_SAVE BOOT_TEST_PART=disks os/test/boot-test.sh IMAGE
  rm -rf "$BOOT_TEST_SAVE"; mkdir -p "$BOOT_TEST_SAVE"
  cp --sparse=always --reflink=auto $work/{stick.img,disk[1-6].img,vars.fd,key,key.pub} "$BOOT_TEST_SAVE/"
fi
# Beside another run, with ports from BOOT_TEST_PORTS on, the parts have theirs after them.
n=${BOOT_TEST_PORTS:-0}
declare -A runs
# side NAME PART [IMAGE OF AN EARLIER RELEASE]
side() {
  n=$((n + 100))
  BOOT_TEST_PART=$2 BOOT_TEST_OLD=${3:-} BOOT_TEST_BASE=$work BOOT_TEST_PORTS=$n TIMES=${TIMES:+$TIMES.$1} \
    "$0" "$img" > "${TMPDIR:-/var/tmp}/boot-test-$1.log" 2>&1 &
  runs[$1]=$!
  [ "$together" = yes ] || wait ${runs[$1]} || true
}
# So many as fit in memory at a time: each machine has its own, and its disks
# are in memory too if TMPDIR is. A host that runs out kills some of them.
room() {
  local each=$(( (${BOOT_TEST_MEMORY:-3072} + 2048) * 1024 ))
  while [ "$together" = yes ] && [ -n "$(jobs -rp)" ] && [ "$(awk '/^MemAvailable/ { print $2 }' /proc/meminfo)" -lt $((each * 2)) ]; do sleep 5; done
  while [ "$together" = yes ] && [ -n "$(jobs -rp)" ] && [ "$(space)" -lt 8192 ]; do sleep 5; done
}
# The MiB free for one more. Their disks grow as they are written to, and all of
# them stand still when there is no room: each is given 4 GiB from its start.
space() {
  local free=$(df --output=avail -B1M "${TMPDIR:-/var/tmp}" | tail -1) dir used
  for dir in "${TMPDIR:-/var/tmp}"/paritas-boot-test.*; do
    [ "$dir" != "$work" ] || continue
    used=$(du -sm "$dir" 2> /dev/null | cut -f1)
    [ "${used:-0}" -ge 4096 ] || free=$((free - 4096 + ${used:-0}))
  done
  echo $free
}
for p in "${parts[@]}"; do room; side $p $p; sleep 20; done
for old in ${BOOT_TEST_FROM:-}; do
  p=from-$(basename "$old" .img.xz)
  parts+=("$p")
  room
  side "$p" older "$(realpath "$old")"
  sleep 20
done
bad=
for p in "${parts[@]}"; do
  wait ${runs[$p]} || bad="$bad $p"
  echo "=== $p"
  cat "${TMPDIR:-/var/tmp}/boot-test-$p.log"
  rm -f "${TMPDIR:-/var/tmp}/boot-test-$p.log"
done
[ -z "$bad" ] && [ $failed = 0 ] || { echo "failed:$bad ($failed)"; exit 1; }
echo "all passed"
