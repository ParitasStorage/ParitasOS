#!/usr/bin/env python3
"""A mail server for the boot test, just enough of one: what it is sent goes
to a file. Prints its two ports: one speaks TLS from the start, the other
offers STARTTLS and takes nothing without.

    mail.py CERTIFICATE KEY FILE"""
import socket
import ssl
import sys
import threading

context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
context.load_cert_chain(sys.argv[1], sys.argv[2])


def talk(c, tls):
    if tls:
        c = context.wrap_socket(c, server_side=True)
    lines = c.makefile("rb")

    def say(*answer):
        for i, text in enumerate(answer):
            c.sendall(b"%s%s%s\r\n" % (text[:3], b"-" if i < len(answer) - 1 else b" ", text[4:]))

    say(b"220 mail.test")
    while line := lines.readline().strip():
        word = line.split()[0].upper()
        if word == b"EHLO":
            say(b"250 mail.test", *([] if tls else [b"250 STARTTLS"]))
        elif word == b"STARTTLS":
            say(b"220 go on")
            c, tls = context.wrap_socket(c, server_side=True), True
            lines = c.makefile("rb")
        elif word == b"QUIT":
            say(b"221 bye")
            return
        elif not tls:
            say(b"530 STARTTLS first")
        elif word == b"DATA":
            say(b"354 go on")
            mail = b""
            while not mail.endswith(b"\r\n.\r\n"):
                mail += lines.readline() or b"\r\n.\r\n"
            with open(sys.argv[3], "ab") as f:
                f.write(mail)
            say(b"250 taken")
        else:
            say(b"250 ok")


def serve(s, tls):
    def one(c):
        # A certificate that is not trusted ends it.
        try:
            talk(c, tls)
        except OSError:
            pass
        finally:
            c.close()

    while True:
        threading.Thread(target=one, args=(s.accept()[0],), daemon=True).start()


ports = []
for tls in (True, False):
    s = socket.create_server(("127.0.0.1", 0))
    ports.append(str(s.getsockname()[1]))
    threading.Thread(target=serve, args=(s, tls)).start()
print(" ".join(ports), flush=True)
