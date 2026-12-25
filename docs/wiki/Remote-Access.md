# Remote Access

**Do not forward the web page's port on your router.** A NAS that the whole internet
can reach is attacked within minutes. Use a private network instead.

**Settings › Remote Access** sets up **Tailscale**: an encrypted network between
your own devices only. Nothing is opened to the internet.

1. Make an account at [tailscale.com](https://tailscale.com/), and install Tailscale
   on your phone and laptop.
2. On **Settings › Remote Access**, choose **Turn On**, then **Log In to Tailscale**.
3. The page shows the server's name in that network. From your devices, wherever
   you are, open `https://<that name>`, and shares at `\\<that name>\<share>`.

Good to know:

- Logins expire after some months. To avoid being locked out while away, choose
  *Disable key expiry* for this server in Tailscale's administration.
- **Networks here** lets your devices reach other things at home through the server,
  such as a printer. Each has to be approved in Tailscale's administration.
- It works with the array stopped too, so you can help from afar.
- Two servers in two homes can reach each other this way, for
  [Mirror Backup](Mirror-Backup.md#how-two-homes-reach-each-other).
- You run your own coordination server (Headscale)? Give its address there.
