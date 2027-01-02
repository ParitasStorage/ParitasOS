#!/usr/bin/env python3
# Gives everybody who asks 10.99.0.50, with itself as the router: DHCP as short as it gets.
import socket, struct
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
s.setsockopt(socket.SOL_SOCKET, socket.SO_BINDTODEVICE, b"wlan1"); s.bind(("", 67))
me, you = socket.inet_aton("10.99.0.1"), socket.inet_aton("10.99.0.50")
while True:
    q = s.recv(2048); o, kind = q[240:], None
    while o and o[0] != 255:
        if o[0] == 0: o = o[1:]; continue
        if o[0] == 53: kind = o[2]
        o = o[2 + o[1]:]
    if kind not in (1, 3): continue
    a = struct.pack("!BBBB4sHH4s4s4s4s", 2, 1, 6, 0, q[4:8], 0, 0x8000, bytes(4), you, me, bytes(4)) + q[28:44] + bytes(192) + b"\x63\x82\x53\x63"
    a += bytes([53, 1, 2 if kind == 1 else 5, 54, 4]) + me + b"\x33\x04\x00\x00\x0e\x10" + b"\x01\x04\xff\xff\xff\x00" + b"\x03\x04" + me + b"\xff"
    s.sendto(a.ljust(300, b"\0"), ("255.255.255.255", 68))
