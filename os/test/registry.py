#!/usr/bin/env python3
"""A container registry for the boot test, just enough of one: images are
pushed to it, looked up and pulled, all kept in memory. Prints its port.

    registry.py [USER PASSWORD CERTIFICATE KEY]

With these, it speaks HTTPS and wants a login."""
import base64
import hashlib
import re
import ssl
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

blobs, manifests, uploads = {}, {}, {}
login = None
if len(sys.argv) > 1:
    login = "Basic " + base64.b64encode(f"{sys.argv[1]}:{sys.argv[2]}".encode()).decode()


class Registry(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *_):
        pass

    def say(self, status, body=b"", **headers):
        self.send_response(status)
        for name, value in headers.items():
            self.send_header(name.replace("_", "-"), value)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def parse_request(self):
        if not super().parse_request():
            return False
        if login and self.headers.get("Authorization") != login:
            self.body()
            self.say(401, b"{}", WWW_Authenticate='Basic realm="Test"')
            return False
        return True

    def body(self):
        if self.headers.get("Transfer-Encoding") == "chunked":
            parts = []
            while size := int(self.rfile.readline(), 16):
                parts.append(self.rfile.read(size))
                self.rfile.readline()
            self.rfile.readline()
            return b"".join(parts)
        return self.rfile.read(int(self.headers.get("Content-Length", 0)))

    def do_GET(self):
        path = self.path.split("?")[0]
        if path == "/v2/":
            return self.say(200)
        if m := re.fullmatch(r"/v2/(.+)/blobs/(.+)", path):
            blob = blobs.get(m[2])
            if blob is None:
                return self.say(404)
            return self.say(200, blob, Docker_Content_Digest=m[2])
        if m := re.fullmatch(r"/v2/(.+)/manifests/(.+)", path):
            found = manifests.get((m[1], m[2]))
            if found is None:
                return self.say(404)
            kind, text, digest = found
            return self.say(200, text, Content_Type=kind, Docker_Content_Digest=digest)
        self.say(404)

    do_HEAD = do_GET

    def do_POST(self):
        self.body()
        name = str(len(uploads))
        uploads[name] = b""
        self.say(202, Location=f"{self.path.split('?')[0].rstrip('/')}/{name}", Range="0-0")

    def do_PATCH(self):
        name = self.path.split("?")[0].rsplit("/", 1)[1]
        uploads[name] += self.body()
        self.say(202, Location=self.path, Range=f"0-{max(len(uploads[name]) - 1, 0)}")

    def do_PUT(self):
        path, _, query = self.path.partition("?")
        body = self.body()
        if m := re.fullmatch(r"/v2/(.+)/manifests/(.+)", path):
            digest = "sha256:" + hashlib.sha256(body).hexdigest()
            for name in (m[2], digest):
                manifests[(m[1], name)] = (self.headers["Content-Type"], body, digest)
            return self.say(201, Location=path, Docker_Content_Digest=digest)
        data = uploads.pop(path.rsplit("/", 1)[1]) + body
        digest = "sha256:" + hashlib.sha256(data).hexdigest()
        blobs[digest] = data
        self.say(201, Location=path, Docker_Content_Digest=digest)


server = ThreadingHTTPServer(("127.0.0.1", 0), Registry)
if login:
    tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    tls.load_cert_chain(sys.argv[3], sys.argv[4])
    server.socket = tls.wrap_socket(server.socket, server_side=True)
print(server.server_port, flush=True)
server.serve_forever()
