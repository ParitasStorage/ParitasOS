Paritas settings
================

This folder holds everything set on this Paritas system. Back it up, and
copy it to a new stick to move the system to it. The rest of the stick
(EFI and paritas) is the system itself, replaced as a whole by updates.

The web page (Settings > System) and `paritas system` change the host name, time
zone, network, SSH keys and root's password, and write these files; they
can also be edited here by hand, with the server off.

  paritas/          Paritas settings: shares (shares.json), web password,
                    where notifications are sent (notify.json, with the
                    mail password and push tokens). While no web password
                    is set, web-password.code has the code the web page
                    asks for to choose one (also on the server's screen)
  state/            the web interface's HTTPS certificate and key, the
                    notifications kept (notifications.json), and each
                    disk's health history (health/, one file per disk)
  samba/            Samba's password database (users' SMB passwords)
  users/            the users who may use the shares, and root (the hash
                    of root's console password)
  ssh/              SSH host keys, and authorized_keys: public keys that
                    may log in as root (one per line)
  network/          systemd-networkd files overriding DHCP on every wired
                    interface (the web page writes 10-paritas.network),
                    such as a static address:
                      [Match]
                      Name=enp1s0
                      [Network]
                      Address=192.168.1.10/24
                      Gateway=192.168.1.1
                      DNS=192.168.1.1
  hostname          the system's name (default: paritas)
  timezone          the time zone, such as Europe/London (default: UTC)

Anyone holding this stick can read these files, including password
hashes and keys: keep it, and its backups, safe.
