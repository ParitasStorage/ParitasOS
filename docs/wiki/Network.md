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

## VLANs

A VLAN keeps networks apart that share a cable: one for cameras, one for guests.
**Add VLAN…** gives the server a leg in one. The switch's port must be a *trunk*
that carries it, tagged. Containers and virtual machines can be put on a VLAN too.

## Who may reach the server

Your own networks and Tailscale, and nobody else: [the allowlists](Remote-Access.md#who-may-reach-the-server).

## The name

The server is found as `<name>.local` in your network. Change the name on
**Settings › System**.
