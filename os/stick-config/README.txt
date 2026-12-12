Paritas settings
================

This folder holds everything set on this Paritas system. Back it up, and
copy it to a new stick to move the system to it. The rest of the stick
(EFI and paritas) is the system itself, replaced as a whole by updates.

  paritas/          Paritas settings: shares (shares.json), web password
  state/            the web interface's HTTPS certificate and key
  samba/            Samba's password database (users' SMB passwords)
  users/            the users who may use the shares
  ssh/              SSH host keys, and authorized_keys: public keys that
                    may log in as root (one per line)
  network/          systemd-networkd files overriding DHCP on every wired
                    interface, such as a static address:
                      [Match]
                      Name=enp1s0
                      [Network]
                      Address=192.168.1.10/24
                      Gateway=192.168.1.1
                      DNS=192.168.1.1
  hostname          the system's name (default: paritas)

Anyone holding this stick can read these files, including password
hashes and keys: keep it, and its backups, safe.
