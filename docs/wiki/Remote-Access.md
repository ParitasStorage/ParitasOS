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

## Who May Reach the Server

Most routers keep the internet out. Some do not for IPv6, and nobody tells you. So the server looks for itself, too:
the **Allowlists**, on **Settings › Remote Access**, let in who is on the list, and drop everything else before any
program sees it. They are on from the start, and at home you notice nothing of them.

**Always let in:** the networks the server is in, every private home network, and your Tailscale.

They do not replace the first rule on this page: still open no port on your router.

### When You Need to Change Something

Mostly never. **Also allowed** is for someone who comes from outside *without* Tailscale:

- A friend's server that sends its [Mirror Backup](Mirror-Backup.md) copies to a public address of yours. Tailscale is
  simpler, as a home's address changes now and then, and then the entry is wrong.
- Another network of your own whose devices have public IPv6 addresses, such as a second one behind your router.

Give one address or network on each line, such as `203.0.113.7` or `2001:db8:12::/48`, and choose **Apply**.

**Open to everyone** lets the whole world reach one thing: the web page, the shares, SSH or Mirror Backup. Do not tick
one unless you know why. A *Public* share would then be open to anyone who finds the server, without a password.

*Docker Containers* is ticked at first. Someone who makes an app reachable from the internet does that on purpose, at the
router, and it should not stop for a reason that is hard to find. If you have no such app, untick it.

### Turning It Off

Untick **Use the allowlists**, and **Apply**. Everyone who finds the server can then try to log in.

### Shut Out?

The page does not apply a list that would shut out the computer you sit at. If you cannot get in from somewhere else:

- Go to a computer in your home network, or use Tailscale. Those are always let in.
- Or log in as `root` on the server's own screen, and run `paritas allowlist --enabled false`.

This is new, and has not been tried on a server with a public address yet.
