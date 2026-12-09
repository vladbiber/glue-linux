#!/usr/bin/env python3
"""A stand-in greetd for the bench: speaks greetd's IPC on a unix socket and
wants the password "glue" for every user. Each request is logged as one JSON
line. Like greetd, any error response cancels the session, and a cancel after
an auth error fails the way greetd's does once its session worker is gone.

usage: fake-greetd.py SOCKET [LOG]
"""
import json
import os
import socketserver
import struct
import sys

PASSWORD = "glue"
sock_path = sys.argv[1]
log = open(sys.argv[2], "a", buffering=1) if len(sys.argv) > 2 else sys.stdout


class Handler(socketserver.BaseRequestHandler):
    def recv(self, n):
        data = b""
        while len(data) < n:
            chunk = self.request.recv(n - len(data))
            if not chunk:
                raise EOFError
            data += chunk
        return data

    def send(self, msg):
        body = json.dumps(msg).encode()
        self.request.sendall(struct.pack("=I", len(body)) + body)

    def handle(self):
        user, state = None, None  # state: password, ready, started
        gone = False  # the last answer was an auth error
        while True:
            try:
                req = json.loads(self.recv(struct.unpack("=I", self.recv(4))[0]))
            except (EOFError, ConnectionError):
                return
            log.write(json.dumps(req) + "\n")
            kind = req.get("type")
            if kind == "create_session":
                if user:
                    resp = error("error", "a session is already being configured")
                else:
                    user, state = req.get("username"), "password"
                    resp = {"type": "auth_message", "auth_message_type": "secret", "auth_message": "Password: "}
            elif kind == "post_auth_message_response" and state == "password":
                if req.get("response") == PASSWORD:
                    state, resp = "ready", {"type": "success"}
                else:
                    resp = error("auth_error", "pam_authenticate: AUTH_ERR")
            elif kind == "start_session" and state == "ready":
                state, resp = "started", {"type": "success"}
            elif kind == "cancel_session" and gone:
                resp = error("error", "unable to send message: Connection refused (os error 111)")
            elif kind == "cancel_session":
                user, state, resp = None, None, {"type": "success"}
            else:
                resp = error("error", f"unexpected {kind}")
            gone = resp.get("error_type") == "auth_error"
            if resp["type"] == "error":
                user, state = None, None
            self.send(resp)


def error(kind, text):
    return {"type": "error", "error_type": kind, "description": text}


class Server(socketserver.ThreadingMixIn, socketserver.UnixStreamServer):
    daemon_threads = True


if os.path.exists(sock_path):
    os.unlink(sock_path)
with Server(sock_path, Handler) as srv:
    srv.serve_forever()
