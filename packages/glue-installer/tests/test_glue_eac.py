"""Tests for the parsers in packages/glue-boot/glue-eac, with stub commands."""

import os
import subprocess
import tempfile
import unittest
from pathlib import Path

_SCRIPT = Path(__file__).parent.parent.parent / "glue-boot" / "glue-eac"
_EFI = (
    "BootCurrent: 0016\n"
    "BootOrder: 0016,0000\n"
    "Boot0000* Windows Boot Manager\tHD(1,GPT,5ee3a189-0000,0x1000,0x100000)/\\EFI\\Microsoft\\Boot\\bootmgfw.efi\n"
    "Boot0016* Glue Linux\tHD(1,GPT,aaaa-bbbb,0x800,0x100000)/\\EFI\\limine\\BOOTX64.EFI\n"
    "Boot0041  Glue EAC\tHD(1,GPT,AAAA-BBBB,0x800,0x100000)/\\EFI\\cachyos-eac\\systemd-bootx64.efi\n"
)


class GlueEacCase(unittest.TestCase):

    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.bin = Path(self._tmp.name)
        self.stub("findmnt", "echo /dev/nvme1n1p1")
        self.stub("lsblk", "echo aaaa-bbbb")
        self.stub("efibootmgr", f"printf '%s' '{_EFI}'")

    def tearDown(self):
        self._tmp.cleanup()

    def stub(self, name, body):
        p = self.bin / name
        p.write_text(f"#!/bin/sh\n{body}\n")
        p.chmod(0o755)

    def call(self, expr):
        # every function, none of the main code
        lib = _SCRIPT.read_text().split('[ "$(id -u)" -eq 0 ]')[0]
        env = dict(os.environ, PATH=f"{self.bin}:{os.environ['PATH']}")
        return subprocess.run(["bash", "-c", lib + "\n" + expr],
                              capture_output=True, text=True, env=env)

    def test_bootnum_matches_label_loader_and_partition(self):
        r = self.call("eac_bootnum")
        self.assertEqual((r.returncode, r.stdout), (0, "0041\n"), r.stderr)

    def test_bootnum_empty_when_missing(self):
        self.stub("lsblk", "echo cccc-dddd")
        r = self.call("num=$(eac_bootnum); echo \"[$num]\"")
        self.assertEqual((r.returncode, r.stdout), (0, "[]\n"), r.stderr)

    def test_cmdline_replaces_eac_keys_keeps_the_rest(self):
        self.stub("glue-boot-update", "printf '/Glue\\ncmdline: root=UUID=x rw quiet "
                  "lsm=landlock,apparmor module.sig_enforce=0\\n/Old\\ncmdline: root=UUID=y\\n'")
        r = self.call("eac_cmdline")
        self.assertEqual(r.returncode, 0, r.stderr)
        words = r.stdout.split()
        self.assertEqual(words[:3], ["root=UUID=x", "rw", "quiet"])
        self.assertNotIn("lsm=landlock,apparmor", words)
        self.assertNotIn("module.sig_enforce=0", words)
        self.assertIn("lsm=landlock,lockdown,yama,integrity,bpf", words)
        self.assertIn("module.sig_enforce=1", words)
        self.assertNotIn("root=UUID=y", words)

    def test_cmdline_without_root_dies(self):
        self.stub("glue-boot-update", "exit 1")
        r = self.call("eac_cmdline")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("no root=", r.stderr)


if __name__ == "__main__":
    unittest.main()
