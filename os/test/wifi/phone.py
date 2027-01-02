#!/usr/bin/env python3
"""A phone in the hotspot of a new server, for the boot test (part hotspot):

  phone.py address              gets an address from the server, and prints it and who to ask for names
  phone.py name NAME            asks the server for a name, and prints the address
  phone.py state | networks     what the page is told
  phone.py join NAME PASSWORD   as the page does it, the password encrypted
  phone.py finish
  phone.py get URL [HOST]       the status of what is there, where it leads, and its text
"""
import hashlib
import json
import os
import socket
import ssl
import struct
import sys
import urllib.error
import urllib.request

SERVER = "10.42.0.1"
CARD = "wlan2"
P = 2**255 - 19


def address():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_BINDTODEVICE, CARD.encode())
    s.bind(("", 68))
    s.settimeout(4)
    mac = bytes.fromhex(open(f"/sys/class/net/{CARD}/address").read().strip().replace(":", ""))
    number = os.urandom(4)

    def ask(kind, more=b""):
        q = struct.pack("!BBBB4sHH", 1, 1, 6, 0, number, 0, 0x8000) + bytes(16)
        q += mac.ljust(16, b"\0") + bytes(192) + b"\x63\x82\x53\x63"
        q += bytes([53, 1, kind]) + more + b"\x37\x03\x01\x03\x06\xff"
        s.sendto(q, ("255.255.255.255", 67))
        answer = s.recv(2048)
        options, rest = {}, answer[240:]
        while rest and rest[0] != 255:
            options[rest[0]] = rest[2 : 2 + rest[1]]
            rest = rest[2 + rest[1] :]
        return answer[16:20], options

    mine, options = ask(1)
    mine, options = ask(3, b"\x32\x04" + mine + b"\x36\x04" + options[54])
    print(socket.inet_ntoa(mine), socket.inet_ntoa(options[6][:4]))


def name(asked):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.settimeout(5)
    labels = b"".join(bytes([len(p)]) + p.encode() for p in asked.split("."))
    s.sendto(b"\x12\x34\x01\0\0\x01\0\0\0\0\0\0" + labels + b"\0\0\x01\0\x01", (SERVER, 53))
    print(socket.inet_ntoa(s.recv(512)[-4:]))


def x25519(scalar, point):
    k = bytearray(scalar)
    k[0] &= 248
    k[31] = k[31] & 127 | 64
    k, u = int.from_bytes(k, "little"), int.from_bytes(point, "little") % 2**255
    x2, z2, x3, z3, swap = 1, 0, u, 1, 0
    for t in reversed(range(255)):
        bit = k >> t & 1
        if swap ^ bit:
            x2, x3, z2, z3 = x3, x2, z3, z2
        swap = bit
        a, b = x2 + z2, x2 - z2
        aa, bb = a * a % P, b * b % P
        e, da, cb = aa - bb, (x3 - z3) * a % P, (x3 + z3) * b % P
        x3, z3 = (da + cb) ** 2 % P, u * (da - cb) ** 2 % P
        x2, z2 = aa * bb % P, e * (aa + 121665 * e) % P
    if swap:
        x2, z2 = x3, z3
    return (x2 * pow(z2, P - 2, P) % P).to_bytes(32, "little")


def ask(path, body=None):
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(f"http://{SERVER}{path}", data=data)
    try:
        return json.load(urllib.request.urlopen(request, timeout=5))
    except urllib.error.HTTPError as e:
        return json.load(e)


def join(network, password):
    own, typed = os.urandom(32), password.encode()
    secret = x25519(own, bytes.fromhex(ask("/state")["key"]))

    def mixed(*parts):
        return hashlib.sha256(secret + b"".join(parts)).digest()

    clear = (bytes([len(typed)]) + typed).ljust(64, b"\0")
    masks = mixed(b"paritas 1") + mixed(b"paritas 2")
    text = bytes(a ^ b for a, b in zip(clear, masks))
    key = x25519(own, bytes([9]) + bytes(31)).hex()
    sealed = {"key": key, "text": text.hex(), "tag": mixed(b"paritas tag", text).hex()}
    print(ask("/join", {"country": "DE", "ssid": network, "password": sealed}))


class Stay(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *_):
        return None


def get(url, host=None):
    trust = ssl.create_default_context()
    trust.check_hostname, trust.verify_mode = False, ssl.CERT_NONE
    request = urllib.request.Request(url, headers={"Host": host} if host else {})
    opener = urllib.request.build_opener(Stay, urllib.request.HTTPSHandler(context=trust))
    try:
        answer = opener.open(request, timeout=10)
    except urllib.error.HTTPError as e:
        answer = e
    print(answer.status, answer.headers.get("Location", ""))
    print(answer.read().decode(errors="replace"))


what, rest = sys.argv[1], sys.argv[2:]
if what == "address":
    address()
elif what == "name":
    name(*rest)
elif what == "join":
    join(*rest)
elif what == "get":
    get(*rest)
elif what == "finish":
    print(ask("/finish", {}))
else:
    print(json.dumps(ask("/state")[what]))
