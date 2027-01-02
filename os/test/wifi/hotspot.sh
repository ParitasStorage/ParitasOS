# Read by the boot test's part hotspot, on the server under test. Of three radios that the kernel makes up, the server has
# one; the home's access point and a phone have the others, each in a namespace of its own, as other machines would be.
home() {
  modprobe mac80211_hwsim radios=3
  for i in $(seq 1 20); do [ -e /sys/class/net/wlan2 ] && break; sleep 0.5; done
  for n in "point wlan1" "phone wlan2"; do
    set -- $n
    ip netns add "$1"; iw phy "$(cat "/sys/class/net/$2/phy80211/name")" set netns name "$1"; ip netns exec "$1" ip link set lo up
  done
  printf 'interface=wlan1\ndriver=nl80211\nssid=Home\ncountry_code=DE\nhw_mode=g\nchannel=6\nwpa=2\nwpa_key_mgmt=WPA-PSK\nrsn_pairwise=CCMP\nwpa_passphrase=the right one\n' > /tmp/point.conf
  ip netns exec point ip address add 10.99.0.1/24 dev wlan1; ip netns exec point ip link set wlan1 up
  install -m 755 /boot/config/hostapd /tmp/hostapd
  systemd-run -q --unit=point ip netns exec point /tmp/hostapd /tmp/point.conf
  systemd-run -q --unit=leases ip netns exec point python3 /boot/config/leases.py
  printf 'network={\n\tssid="PARITAS"\n\tkey_mgmt=NONE\n}\n' > /tmp/phone.conf
  systemd-run -q --unit=phone ip netns exec phone /usr/sbin/wpa_supplicant -c /tmp/phone.conf -i wlan2 -D nl80211
}
phone() { ip netns exec phone "$@"; }
page() { phone python3 /boot/config/phone.py "$@"; }
what_is_so() {
  phone iw dev wlan2 link; iw dev; ip address show wlan0; networkctl status wlan0 --no-pager | head -20
  journalctl -b -o cat --no-pager -u hotspot -u phone -u point | tail -40; iptables-save | grep -i "hotspot\|8642"
}
# The phone is in the hotspot, with the address that it was given.
address() {
  local got=
  for i in $(seq 1 "${1:-60}"); do
    phone iw dev wlan2 link | grep -q "SSID: PARITAS" && got=$(page address 2> /dev/null) && [ -n "$got" ] && break
    sleep 1
  done
  [ -n "$got" ] || { echo "the phone got no address"; what_is_so; return 1; }
  phone ip address flush dev wlan2; phone ip address add "${got% *}/24" dev wlan2
  echo "the phone has ${got% *}, and asks ${got#* } for names"
}
until_says() { # what the page is told, as a pattern
  for i in $(seq 1 60); do page state > /tmp/state 2> /dev/null; grep -q "$1" /tmp/state && break; sleep 1; done
  cat /tmp/state; grep -q "$1" /tmp/state || { what_is_so; return 1; }
}
opens() {
  home
  mv /etc/paritas/web-password /run/was-password
  # paritas-web makes a code once there is no password.
  systemctl restart paritas-web; for i in $(seq 1 20); do [ -s /etc/paritas/web-password.code ] && break; sleep 1; done
  systemd-run -q --unit=hotspot /usr/local/sbin/paritas wifi hotspot $(for i in /sys/class/net/en*; do echo "--but ${i##*/}"; done)
  address 90 && page networks && page networks | grep -q '"Home"' && until_says choose
}
captive() {
  [ "$(page name captive.apple.com)" = 10.42.0.1 ] || { echo "names are not answered"; return 1; }
  page get http://10.42.0.1/hotspot-detect.html captive.apple.com | tee /tmp/led
  grep -q "^302 http://10.42.0.1/" /tmp/led && page get http://10.42.0.1/ | grep -q "Connect Your Server to Wi-Fi"
}
closed() {
  for p in 22 443 445; do
    phone timeout 3 bash -c "echo > /dev/tcp/10.42.0.1/$p" 2> /dev/null && { echo "port $p is open"; return 1; }
  done
  ! page state | grep -q code
}
wrong() {
  page join Home "not the right one"; sleep 6
  address 90 && until_says failed && grep -q "the password is not right" /tmp/state && ! [ -e /etc/paritas/wifi.json ]
}
joins() {
  page join Home "the right one"; sleep 6
  address 90 && until_says joined && grep -q '"address": "10.99.0.50"' /tmp/state && grep -q "\"code\": \"$(tr -d '\n' < /etc/paritas/web-password.code)\"" /tmp/state
}
stays() {
  page finish
  for i in $(seq 1 60); do
    ip -4 address show wlan0 | grep -q 10.99.0.50 && iw dev wlan0 link | grep -q "SSID: Home" && break
    sleep 1
  done
  ip netns exec point python3 /boot/config/phone.py get https://10.99.0.50/ | grep -q setup-code && ! systemctl is-active -q hotspot && ! iptables-save | grep -q PARITAS-HOTSPOT && systemctl is-active -q paritas-wifi@wlan0 || { what_is_so; return 1; }
}
