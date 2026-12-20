"""packages/glue-server/glue-server: the Ollama download and keys-only, in a fake root."""

import hashlib
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

_SCRIPT = Path(__file__).parent.parent.parent / "glue-server" / "glue-server"
_TAR = "ollama-linux-amd64.tar.zst"


@unittest.skipUnless(
    subprocess.run(["unshare", "-r", "true"], capture_output=True).returncode == 0,
    "needs user namespaces")
class GlueServerCase(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = Path(tmp.name)
        self.root, self.www, self.bin = (self.tmp / d for d in ("root", "www", "bin"))
        for d in (self.root, self.www, self.bin):
            d.mkdir()
        self.calls = self.tmp / "calls"
        for name in ("dinitctl", "sv", "rc-service", "sshd"):
            self.stub(name, f'echo "{name} $*" >> {self.calls}')
        self.release("one")

    def stub(self, name, body):
        p = self.bin / name
        p.write_text(f"#!/bin/sh\n{body}\n")
        p.chmod(0o755)

    def release(self, text):
        (self.tmp / "t/bin").mkdir(parents=True, exist_ok=True)
        exe = self.tmp / "t/bin/ollama"
        exe.write_text(f"#!/bin/sh\necho {text}\n")
        exe.chmod(0o755)
        subprocess.run(["tar", "--zstd", "-cf", self.www / _TAR, "-C", self.tmp / "t", "bin"],
                       check=True)
        digest = hashlib.sha256((self.www / _TAR).read_bytes()).hexdigest()
        (self.www / "sha256sum.txt").write_text(f"{'0' * 64}  ./other\n{digest}  ./{_TAR}\n")

    def run_it(self, *args):
        env = dict(os.environ, PATH=f"{self.bin}:{os.environ['PATH']}", SUDO_USER="root",
                   GLUE_SERVER_ROOT=str(self.root), GLUE_OLLAMA_URL=f"file://{self.www}")
        return subprocess.run(["unshare", "-r", "sh", str(_SCRIPT), *args],
                              capture_output=True, text=True, env=env)

    def installed(self):
        return (self.root / "opt/ollama/bin/ollama").read_text()

    def test_download_then_update_then_nothing_to_do(self):
        r = self.run_it("ai-update")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("one", self.installed())
        self.assertIn("already the newest", self.run_it("ai-update").stdout)
        self.release("two")
        self.assertEqual(self.run_it("ai-update").returncode, 0)
        self.assertIn("two", self.installed())
        self.assertEqual([p.name for p in (self.root / "opt").iterdir()], ["ollama"])
        self.assertFalse((self.root / "var/tmp/glue-ollama").exists())
        self.assertEqual(self.calls.read_text().count("restart"), 2)

    def test_a_tampered_download_is_never_installed(self):
        self.run_it("ai-update")
        self.release("two")
        with (self.www / _TAR).open("ab") as f:
            f.write(b"x")
        r = self.run_it("ai-update")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("one", self.installed())

    def test_an_interrupted_download_continues(self):
        part = self.root / "var/tmp/glue-ollama"
        part.mkdir(parents=True)
        (part / _TAR).write_bytes((self.www / _TAR).read_bytes()[:40])
        self.assertEqual(self.run_it("ai-update").returncode, 0)
        self.assertIn("one", self.installed())

    def test_keys_only_refuses_to_lock_the_user_out(self):
        home = self.root / os.path.expanduser("~root").lstrip("/")
        conf = self.root / "etc/ssh/sshd_config.d/40-glue-keys-only.conf"
        conf.parent.mkdir(parents=True)
        self.assertNotEqual(self.run_it("keys-only").returncode, 0)
        self.assertFalse(conf.exists())
        (home / ".ssh").mkdir(parents=True)
        (home / ".ssh/authorized_keys").write_text("ssh-ed25519 AAAA\n")
        self.stub("sshd", "exit 1")
        self.assertNotEqual(self.run_it("keys-only").returncode, 0)
        self.assertFalse(conf.exists())
        self.stub("sshd", "exit 0")
        self.run_it("keys-only")
        self.assertIn("PasswordAuthentication no", conf.read_text())


if __name__ == "__main__":
    unittest.main()
