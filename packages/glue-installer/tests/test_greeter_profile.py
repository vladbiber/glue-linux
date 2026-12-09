"""Focused tests for the graphical greeter profile."""

import struct
import os
import subprocess
import sys
import tomllib
import unittest
from pathlib import Path

_PKG_ROOT = Path(__file__).parent.parent
_REPO_ROOT = _PKG_ROOT.parent.parent
sys.path.insert(0, str(_PKG_ROOT))

from glue_installer.catalog import Session
from glue_installer.plan_greeter import (
    _GREETER_WRAPPER_CONTENT,
    _REGREET_CONFIG_CONTENT,
    _REGREET_CSS_CONTENT,
    _greeter_files,
)


def _session(session_id: str, session_type: str) -> Session:
    return Session(
        id=session_id, name=session_id, kind="wm", description="test",
        ease=3, lightness=3, keybindings=[], screenshot=None,
        packages=[], services=[], shell_choices=[],
        session_type=session_type, exec=f"start-{session_id}",
    )


class ReGreetConfigTest(unittest.TestCase):

    def test_toml_uses_approved_wallpaper_and_glue_name(self):
        config = tomllib.loads(_REGREET_CONFIG_CONTENT)
        self.assertEqual(config["background"]["path"],
                         "/usr/share/backgrounds/glue/wallpaper.png")
        self.assertEqual(config["background"]["fit"], "Cover")
        self.assertFalse(config["GTK"]["application_prefer_dark_theme"])
        self.assertEqual(config["appearance"]["greeting_msg"], "Glue Linux")
        self.assertFalse(config["skip_selection"])

    def test_css_uses_clean_neutral_palette_without_old_amber_theme(self):
        for color in ("#FFFFFF", "#25272B", "#B5484D", "#96363C",
                      "#D5D7DA"):
            self.assertIn(color, _REGREET_CSS_CONTENT)
        for old_color in ("#100A02", "#A66900", "#F1B00A"):
            self.assertNotIn(old_color, _REGREET_CSS_CONTENT)

    def test_live_profile_carries_graphical_greeter_and_fallback(self):
        profile = (_REPO_ROOT / "iso-profile/glue/profile.yaml").read_text()
        for package in ("accountsservice", "cage", "greetd-regreet",
                        "greetd-tuigreet"):
            self.assertIn(f"    - {package}\n", profile)


class GreeterLauncherTest(unittest.TestCase):

    def test_wrapper_is_valid_posix_shell(self):
        result = subprocess.run(
            ["sh", "-n"], input=_GREETER_WRAPPER_CONTENT,
            text=True, capture_output=True,
        )
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_wrapper_uses_kms_guard_cage_and_tuigreet_fallback(self):
        self.assertIn("/dev/dri/card*", _GREETER_WRAPPER_CONTENT)
        self.assertIn("cage -s -mlast -d -- regreet", _GREETER_WRAPPER_CONTENT)
        self.assertIn("/usr/bin/tuigreet", _GREETER_WRAPPER_CONTENT)
        self.assertIn("--sessions /usr/share/glue/sessions",
                      _GREETER_WRAPPER_CONTENT)

    def test_handheld_edition_runs_its_greeter_with_both_session_lists(self):
        import tempfile
        with tempfile.TemporaryDirectory() as t:
            for d in ("sys/wayland-sessions", "sys/xsessions", "glue", "bin", "run", "share"):
                os.makedirs(f"{t}/{d}")
            open(f"{t}/card0", "w").close()
            open(f"{t}/edition", "w").write("handheld\n")
            open(f"{t}/sys/wayland-sessions/glue-home.desktop", "w").write("Exec=glue-handheld-session home\n")
            open(f"{t}/sys/wayland-sessions/hyprland.desktop", "w").write("Exec=Hyprland\n")
            open(f"{t}/sys/xsessions/glue-gluewin.desktop", "w").write("Exec=glue-handheld-gluewin\n")
            open(f"{t}/glue/gluewc.desktop", "w").write("X-Glue-SessionType=wayland\n")
            stub = f"{t}/bin/glue-handheld-greeter"
            open(stub, "w").write('#!/bin/sh\ncd "$XDG_DATA_DIRS" && ls wayland-sessions xsessions\n')
            os.chmod(stub, 0o755)
            script = (_GREETER_WRAPPER_CONTENT
                      .replace("/etc/glue/edition", f"{t}/edition")
                      .replace("/dev/dri/card*", f"{t}/card*")
                      .replace("/usr/share/wayland-sessions", f"{t}/sys/wayland-sessions")
                      .replace("/usr/share/xsessions", f"{t}/sys/xsessions")
                      .replace("/usr/share/glue/sessions", f"{t}/glue")
                      .replace("/usr/share/*", f"{t}/share/*"))
            env = dict(os.environ, PATH=f"{t}/bin:/usr/bin:/bin", XDG_RUNTIME_DIR=f"{t}/run")
            out = subprocess.run(["sh", "-c", script], env=env, text=True,
                                 capture_output=True)
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertEqual(out.stdout.split(), ["wayland-sessions:", "glue-home.desktop",
                         "gluewc.desktop", "xsessions:", "glue-gluewin.desktop"])

    def test_wrapper_installs_wallpaper_for_each_new_session(self):
        from glue_installer.plan_greeter import _session_wrapper_content
        wayland = _session("gluewc", "wayland")
        x11 = _session("nvwm", "x11")
        glueqs = _session_wrapper_content(wayland, "glueqs", "glueqs")
        noctalia = _session_wrapper_content(wayland, "qs -c noctalia-shell", "noctalia")
        desktop = _session_wrapper_content(x11, None)
        self.assertIn("glue-wallpaper-init gluewc glueqs", glueqs)
        self.assertIn("glue-wallpaper-init gluewc noctalia", noctalia)
        self.assertIn("glue-wallpaper-init nvwm none", desktop)

    def test_gluemac_wrapper_inits_wallpaper_and_leaves_shell_to_gluemac(self):
        from glue_installer.catalog import load_catalog
        catalog = load_catalog(_PKG_ROOT / "catalog" / "catalog.json")
        sessions = [s for s in catalog.sessions if s.id == "gluemac"]
        shells = {s.id: s for s in catalog.shells}
        files = {f.path: f.content for f in _greeter_files(
            sessions, {"gluemac": "macshell"}, shells)}
        wrapper = files["/usr/local/bin/glue-session-gluemac"]
        self.assertIn("glue-wallpaper-init gluemac macshell", wrapper)
        self.assertIn("    gluemac-session\n", wrapper)
        # gluemac's autostart runs MacShell; the wrapper must not start another
        self.assertNotIn("glue-macshell", wrapper)
        self.assertIn("gluewc|gluemac", wrapper)
        self.assertIn("/usr/share/xdg-desktop-portal/gluemac-portals.conf", files)
        entry = files["/usr/share/glue/sessions/gluemac.desktop"]
        self.assertIn("DesktopNames=gluemac", entry)
        self.assertIn("X-Glue-SessionType=wayland", entry)
        result = subprocess.run(["sh", "-n"], input=wrapper, text=True,
                                capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_hyprland_wrappers_start_glue_hyprland_and_keep_its_portal_conf(self):
        from glue_installer.catalog import load_catalog
        catalog = load_catalog(_PKG_ROOT / "catalog" / "catalog.json")
        sessions = [s for s in catalog.sessions if s.id.startswith("hyprland-")]
        shells = {s.id: s for s in catalog.shells}
        files = {f.path: f.content for f in _greeter_files(
            sessions, {"hyprland-ii": "ii"}, shells)}
        for sid, shell in (("hyprland-ii", "ii"),):
            wrapper = files[f"/usr/local/bin/glue-session-{sid}"]
            self.assertIn(f"    glue-hyprland {shell}\n", wrapper)
            self.assertIn(f"glue-wallpaper-init {sid} {shell}", wrapper)
            # Hyprland and xdph warn unless the name is exactly "Hyprland"
            self.assertIn("export XDG_CURRENT_DESKTOP=Hyprland\n", wrapper)
            self.assertIn("export XCURSOR_THEME=Adwaita", wrapper)
            self.assertIn("gluewc|gluemac|Hyprland", wrapper)
            self.assertNotIn("qs -c", wrapper)
            result = subprocess.run(["sh", "-n"], input=wrapper, text=True,
                                    capture_output=True)
            self.assertEqual(result.returncode, 0, result.stderr)
        # xdg-desktop-portal-hyprland owns hyprland-portals.conf
        self.assertNotIn("/usr/share/xdg-desktop-portal/hyprland-portals.conf", files)
        self.assertIn("/etc/xdg/hyprland-mimeapps.list", files)

    def test_wrapper_builds_regreet_view_from_glue_sessions(self):
        self.assertIn("/usr/share/glue/sessions/*.desktop",
                      _GREETER_WRAPPER_CONTENT)
        self.assertIn("X-Glue-SessionType=x11", _GREETER_WRAPPER_CONTENT)
        self.assertIn('export XDG_DATA_DIRS="$session_data"',
                      _GREETER_WRAPPER_CONTENT)
        self.assertIn("xsessions|wayland-sessions", _GREETER_WRAPPER_CONTENT)
        self.assertIn('ln -s "$data"', _GREETER_WRAPPER_CONTENT)


class GeneratedSessionEntryTest(unittest.TestCase):

    def test_entries_record_x11_and_wayland_for_regreet(self):
        files = _greeter_files(
            [_session("x-test", "x11"), _session("wl-test", "wayland")],
            {}, {},
        )
        by_path = {file.path: file for file in files}
        self.assertIn(
            "X-Glue-SessionType=x11",
            by_path["/usr/share/glue/sessions/x-test.desktop"].content,
        )
        self.assertIn(
            "X-Glue-SessionType=wayland",
            by_path["/usr/share/glue/sessions/wl-test.desktop"].content,
        )

    def test_profile_installs_config_css_and_executable_launcher(self):
        files = _greeter_files([_session("wl-test", "wayland")], {}, {})
        by_path = {file.path: file for file in files}
        self.assertEqual(by_path["/etc/greetd/regreet.toml"].mode, 0o644)
        self.assertEqual(by_path["/etc/greetd/regreet.css"].mode, 0o644)
        self.assertEqual(by_path["/usr/local/bin/glue-greeter"].mode, 0o755)


class GreeterScreenshotTest(unittest.TestCase):

    def test_real_capture_is_committed_at_1920x1080(self):
        path = _REPO_ROOT / "screenshots/greeter.png"
        self.assertTrue(path.is_file(), "run scripts/greeter-headless.sh")
        data = path.read_bytes()
        self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
        self.assertEqual(data[12:16], b"IHDR")
        self.assertEqual(struct.unpack(">II", data[16:24]), (1920, 1080))
        self.assertGreater(len(data), 10_000, "capture is unexpectedly small")


if __name__ == "__main__":
    unittest.main()
