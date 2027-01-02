# Network

**Settings › Network** shows each network port, and a diagram of what is connected
to what.

## A fixed address

Best is a reservation in your router: the server keeps using DHCP, and always gets
the same address. Otherwise choose *A fixed address*, and give it with its length
(`192.168.1.10/24`), the router and a DNS server.

A change of the network has to be **confirmed**. If the page can no longer reach the
server, nothing is confirmed, and the old settings come back by themselves. You
cannot lock yourself out.

## Wi-Fi

> It is on the development branch only, and in no released version yet. It was not tried with a real adapter so far.

A cable is faster and steadier. Wi-Fi is for a server that stands where no cable goes.

### A New Server Without a Cable

It opens a Wi-Fi network called **PARITAS**, about a minute after it was turned on, if it has an adapter that can do that and was never set up.

1. Connect your phone or computer to **PARITAS**. A page opens by itself. If not, open `http://10.42.0.1/`.
2. Pick your country and your own Wi-Fi network, type its password, and choose **Connect**.
3. The server tries it, and its network is gone for up to a minute. Stay on the page. If your phone went to another network, connect it to **PARITAS** again.
4. The page shows the server's new address, and a code. **Write both down**, and choose **Finish**.
5. Go back to your own Wi-Fi, open the address, and [set the server up](First-Setup.md) with the code.

If the password was wrong, the page says so, and you try again. The network is open, but lets nobody do more than this, and it is gone for good once the
server is set up. The page encrypts your Wi-Fi password before it sends it.

### A Server That Is in Use

1. Open **Settings › Network**. If the server has an adapter that it knows, there is a part *Wi-Fi*.
2. **Choose a Network…**, pick your country and your network, and type its password.
3. **Join**. After a moment you are told the server's address there. Then you can take the cable out.

- If the password is wrong, you are told so, and the server stays in the network it was in.
- With a cable and Wi-Fi at once, the cable is used.
- Networks with a login of your own, as in companies, do not work, and neither does WEP.
- Virtual machines cannot have addresses of their own in your network over Wi-Fi. On the private network they work.
- Without the page: `paritas wifi scan`, then `paritas wifi join "My Network" --country DE`.

## VLANs

A VLAN keeps networks apart that share a cable: one for cameras, one for guests.
**Add VLAN…** gives the server a leg in one. The switch's port must be a *trunk*
that carries it, tagged. Containers and virtual machines can be put on a VLAN too.

## Who may reach the server

Your own networks and Tailscale, and nobody else: [the allowlists](Remote-Access.md#who-may-reach-the-server).

## The name

The server is found as `<name>.local` in your network. Change the name on
**Settings › System**.
