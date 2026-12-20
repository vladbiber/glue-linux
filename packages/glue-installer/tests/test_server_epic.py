"""Server modes, Miniserver, WinGlue and the Epic Games option, through every layer."""

import sys
import unittest
from pathlib import Path

_PKG_ROOT = Path(__file__).parent.parent
sys.path.insert(0, str(_PKG_ROOT))
sys.path.insert(0, str(Path(__file__).parent))

from test_hw_compat import _fake_pci, _nv
from test_ui_model import _advance_to, _new_wizard

from glue_installer.calamares_adapter import AdapterError, parse_selection
from glue_installer.calamares_config import GS_PREFIX, SESSIONS_KEY, selection_from_globalstorage
from glue_installer.catalog import load_catalog
from glue_installer.gpu import detect_gpu_vendors
from glue_installer.hw_compat import detect_hardware
from glue_installer.plan import PlanError, Selection, resolve_plan
from glue_installer.ui_model import Choose, Toggle

_CATALOG = load_catalog(_PKG_ROOT / "catalog" / "catalog.json")
_CPU = "vendor_id\t: GenuineIntel\n"
_GRAPHICAL = {"cage", "greetd", "greetd-tuigreet", "greetd-regreet", "xorg-server",
              "gluewc", "pipewire", "firefox", "steam", "glue-welcome", "glue-apps"}


def _plan(sessions=(), init="dinit", pci=None, **kw):
    kw.setdefault("support_ids", [])
    kw.setdefault("gaming", False)
    kw.setdefault("minimal", not sessions)
    sel = Selection(kernel_id="linux-cachyos", init_id=init, session_ids=list(sessions),
                    shell_choice={"gluewc": "glueqs"} if "gluewc" in sessions else {}, **kw)
    hardware = {} if pci is None else {"gpu_vendors": detect_gpu_vendors(pci),
                                       "hw": detect_hardware(pci, _CPU)}
    return resolve_plan(_CATALOG, sel, **hardware)


class TestServerPlans(unittest.TestCase):
    def test_both_servers_on_every_init(self):
        for server in ("server", "ai-server"):
            for init in ("dinit", "runit", "openrc"):
                with self.subTest(server=server, init=init):
                    plan = _plan(init=init, server=server)
                    for pkg in ("openssh", f"openssh-{init}", "tailscale",
                                f"tailscale-{init}", "glue-server", "glue-security"):
                        self.assertIn(pkg, plan.packages)
                    self.assertFalse(_GRAPHICAL & set(plan.packages))
                    self.assertFalse([p for p in plan.packages if p.startswith("systemd")])
                    for service in ("sshd", "tailscaled"):
                        self.assertIn(service, plan.services)
                    self.assertEqual("glue-ollama" in plan.services, server == "ai-server")
                    files = {f.path: f.content for f in plan.files}
                    self.assertIn("tcp dport 22 accept", files["/etc/glue/firewall.d/ssh.nft"])
                    self.assertIn("consoleblank=600", plan.cmdline_extra)

    def test_ai_server_driver_follows_the_card(self):
        for pci, want, never in (
                ([_nv("0x2520")], {"nvidia-open-dkms", "nvidia-utils", "opencl-nvidia"}, "rocm"),
                ([_nv("0x1c03")], {"nvidia-580xx-dkms", "opencl-nvidia-580xx"}, "nvidia-open"),
                ([("0x030000", "0x1002", "0x1638")], {"rocm-opencl-runtime"}, "nvidia"),
                ([("0x030000", "0x8086", "0x9a49")], {"intel-compute-runtime", "vpl-gpu-rt"},
                 "nvidia")):
            with self.subTest(pci=pci):
                plan = _plan(server="ai-server", pci=_fake_pci(pci))
                self.assertLessEqual(want, set(plan.packages))
                self.assertFalse([p for p in plan.packages if p.startswith(never)])

    def test_plain_server_has_no_graphics_driver(self):
        plan = _plan(server="server", pci=_fake_pci([_nv("0x2520")]))
        self.assertFalse([p for p in plan.packages if "nvidia" in p or p == "mesa"])

    def test_bad_combinations(self):
        with self.assertRaises(PlanError):
            _plan(server="nope")
        with self.assertRaises(PlanError):
            _plan(sessions=["gluewc"], server="server")


class TestNewSessions(unittest.TestCase):
    def test_miniserver_alone_is_a_console_with_ssh(self):
        plan = _plan(sessions=["miniserver"])
        self.assertFalse((_GRAPHICAL - {"greetd", "greetd-tuigreet"}) & set(plan.packages))
        self.assertIn("sshd", plan.services)
        self.assertIn("/etc/glue/firewall.d/ssh.nft", [f.path for f in plan.files])

    def test_desktop_without_miniserver_keeps_port_22_closed(self):
        plan = _plan(sessions=["gluewc"])
        self.assertNotIn("/etc/glue/firewall.d/ssh.nft", [f.path for f in plan.files])

    def test_winglue(self):
        plan = _plan(sessions=["gluewin"])
        self.assertIn("gluewin", plan.packages)
        self.assertIn("xorg-server", plan.packages)
        wrapper = next(f for f in plan.files if f.path.endswith("glue-session-gluewin"))
        self.assertIn("gluewin-session", wrapper.content)


class TestEpic(unittest.TestCase):
    def test_epic_brings_gaming(self):
        plan = _plan(sessions=["gluewc"], support_ids=["epic"])
        self.assertIn("glue-epic", plan.packages)
        self.assertIn("gamemode", plan.packages)

    def test_epic_needs_a_desktop(self):
        with self.assertRaises(PlanError):
            _plan(support_ids=["epic"])

    def test_graphical_installer_answers(self):
        gs = {SESSIONS_KEY: "gluewc", GS_PREFIX + "gluepurpose": "desktop",
              GS_PREFIX + "glueepic": "epic", GS_PREFIX + "gluesecureboot": "no-secureboot"}
        sel = parse_selection({**selection_from_globalstorage(gs, _CATALOG),
                               "shell": "glueqs"}, _CATALOG)
        self.assertIn("epic", sel.support_ids)
        self.assertTrue(sel.gaming and sel.secure_boot)
        self.assertEqual(sel.server, "")

    def test_graphical_installer_server_ignores_desktop_pages(self):
        gs = {SESSIONS_KEY: "gluewc,kde-plasma", GS_PREFIX + "gluepurpose": "ai-server",
              GS_PREFIX + "glueepic": "epic", GS_PREFIX + "gluegaming": "gaming-xbox",
              GS_PREFIX + "glueoffice": "office"}
        sel = parse_selection(selection_from_globalstorage(gs, _CATALOG), _CATALOG)
        self.assertEqual((sel.server, sel.session_ids, sel.support_ids, sel.gaming),
                         ("ai-server", [], [], False))
        resolve_plan(_CATALOG, sel)
        with self.assertRaises(AdapterError):
            parse_selection({"server": "mainframe"}, _CATALOG)


class TestTui(unittest.TestCase):
    def _finish(self, wizard, **toggles):
        seen = []
        while not wizard.is_finished():
            seen.append(wizard.current_screen().key)
            for screen, choice in (("kernel", "linux-cachyos"), ("init", "dinit")):
                if seen[-1] == screen:
                    wizard.apply(Choose(choice))
            for screen, item in toggles.items():
                if seen[-1] == screen:
                    wizard.apply(Toggle(item))
            wizard.next()
        return seen

    def test_server_mode(self):
        wizard = _new_wizard(_CATALOG)
        _advance_to(wizard, "mode")
        wizard.apply(Choose("ai-server"))
        seen = self._finish(wizard)
        self.assertFalse({"sessions", "gaming", "support"} & set(seen), seen)
        sel = wizard.to_selection()
        self.assertEqual((sel.server, sel.session_ids, sel.support_ids), ("ai-server", [], []))
        resolve_plan(_CATALOG, sel)

    def test_leaving_server_mode_restores_the_desktop_defaults(self):
        wizard = _new_wizard(_CATALOG)
        _advance_to(wizard, "mode")
        wizard.apply(Choose("server"))
        wizard.apply(Choose("custom"))
        self._finish(wizard, sessions="gluewin", support="epic")
        sel = wizard.to_selection()
        self.assertEqual(sel.server, "")
        self.assertLessEqual({"app-store", "epic"}, set(sel.support_ids))
        self.assertIn("glue-epic", resolve_plan(_CATALOG, sel).packages)


if __name__ == "__main__":
    unittest.main()
