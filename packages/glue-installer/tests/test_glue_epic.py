"""packages/glue-epic: what stands in for systemd, and how the launcher starts."""

import os
import signal
import socket
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

EPIC = Path(__file__).resolve().parents[2] / "glue-epic"

RUN_ADAPTER = """
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("eac_socket", sys.argv[1])
m = importlib.util.module_from_spec(importlib.util.spec_from_loader("eac_socket", loader))
sys.dont_write_bytecode = True
loader.exec_module(m)
m.DAEMON, m.NOTIFY, m.ADDRESS = sys.argv[2], sys.argv[3], b"\\0" + sys.argv[4].encode()
m.trusted = lambda path: True
m.main()
"""

DAEMON = """#!/usr/bin/python3
import os, socket, time
assert os.environ["LISTEN_PID"] == str(os.getpid()) and os.environ["LISTEN_FDS"] == "1"
socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM).sendto(b"READY=1", os.environ["NOTIFY_SOCKET"])
listener = socket.socket(fileno=3)
listener.setblocking(True)
while True:
    c, _ = listener.accept()
    c.send(str(os.getpid()).encode())
"""


def script(path, text):
    path.write_text(text)
    path.chmod(0o755)


class EacSocketTest(unittest.TestCase):
    def ask(self):
        with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as c:
            c.settimeout(10)
            c.connect("\0" + self.address)
            return c.recv(64).decode()

    def test_starts_on_demand_and_again_after_stop(self):
        self.address = f"glue-epic-test-{os.getpid()}"
        with tempfile.TemporaryDirectory() as tmp:
            script(Path(tmp, "daemon"), DAEMON)
            adapter = subprocess.Popen(
                [sys.executable, "-c", RUN_ADAPTER, EPIC / "eac-socket",
                 f"{tmp}/daemon", f"{tmp}/run/notify", self.address],
                stdout=subprocess.PIPE, text=True)
            self.addCleanup(adapter.stdout.close)
            self.addCleanup(adapter.wait)
            self.addCleanup(adapter.kill)
            self.assertEqual(adapter.stdout.readline(), "listening\n")
            first = self.ask()
            self.assertEqual(self.ask(), first)
            os.kill(int(Path(tmp, "run/pid").read_text()), signal.SIGUSR1)
            self.assertIn("ready", adapter.stdout.readline())
            self.assertIn("ended", adapter.stdout.readline())
            second = self.ask()
            self.assertNotEqual(second, first)
            adapter.terminate()
            adapter.wait(5)
            time.sleep(0.2)
            self.assertFalse(Path("/proc", second).exists())


class SystemctlTest(unittest.TestCase):
    def run_it(self, *args):
        with tempfile.TemporaryDirectory() as tmp:
            script(Path(tmp, "service"), f'#!/bin/sh\necho "$1" >> {tmp}/calls\n')
            text = (EPIC / "systemctl").read_text().replace("/usr/lib/glue-epic/service", f"{tmp}/service")
            script(Path(tmp, "systemctl"), text)
            rc = subprocess.run([f"{tmp}/systemctl", *args], capture_output=True).returncode
            calls = Path(tmp, "calls")
            return rc, calls.read_text().split() if calls.exists() else []

    def test_epic_calls(self):
        self.assertEqual(self.run_it("daemon-reload"), (0, []))
        self.assertEqual(self.run_it("start", "easyanticheat_eos.socket"), (0, ["start"]))
        self.assertEqual(self.run_it("--quiet", "stop", "easyanticheat_eos.service"), (0, ["stop-daemon"]))
        self.assertEqual(self.run_it("disable", "--now", "easyanticheat_eos.socket"), (0, ["stop"]))

    def test_anything_else_is_refused(self):
        for args in (["stop", "sshd.service"], ["poweroff"], ["mask", "easyanticheat_eos.service"], []):
            rc, calls = self.run_it(*args)
            self.assertNotEqual(rc, 0, args)
            self.assertEqual(calls, [], args)


class LauncherTest(unittest.TestCase):
    def test_sign_in_link_reaches_a_renamed_launcher(self):
        with tempfile.TemporaryDirectory() as tmp:
            Path(tmp, "glue-epic").mkdir()
            script(Path(tmp, "glue-epic", "Epic Games Launcher-2.AppImage"), '#!/bin/sh\necho "$@"; echo "$PATH"\n')
            link = "com.epicgames.launcher://auth?code=a b&x=1"
            out = subprocess.run([EPIC / "glue-epic", link], capture_output=True, text=True,
                                 env={**os.environ, "XDG_DATA_HOME": tmp}).stdout.splitlines()
            self.assertEqual(out[0], link)
            self.assertTrue(out[1].startswith("/usr/lib/glue-epic/bin:"))


if __name__ == "__main__":
    unittest.main()
