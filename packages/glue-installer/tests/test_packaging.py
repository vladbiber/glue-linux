"""Tests for PKGBUILD contents, launcher script, and find_catalog() resolution."""

import importlib
import os
import shutil
import subprocess
import re
import sys
import tempfile
import unittest
from pathlib import Path

_PKG_ROOT = Path(__file__).parent.parent
sys.path.insert(0, str(_PKG_ROOT))

_PKGBUILD = _PKG_ROOT / "PKGBUILD"
_LAUNCHER = _PKG_ROOT / "glue-install"


def _pkgbuild_text():
    return _PKGBUILD.read_text()


def _launcher_lines():
    return _LAUNCHER.read_text().splitlines()


# ---------------------------------------------------------------------------
# PKGBUILD contents
# ---------------------------------------------------------------------------

class TestPkgbuildContents(unittest.TestCase):

    def test_no_libnewt_in_depends(self):
        text = _pkgbuild_text()
        self.assertNotIn("libnewt", text)

    def test_python_in_depends(self):
        text = _pkgbuild_text()
        # depends=('python' ...) - python must appear in the depends array
        self.assertIn("'python'", text)

    def test_installs_to_usr_lib_glue_installer(self):
        text = _pkgbuild_text()
        self.assertIn("/usr/lib/glue-installer", text)

    def test_installs_catalog_json(self):
        text = _pkgbuild_text()
        self.assertIn("/usr/share/glue-installer/catalog/catalog.json", text)

    def test_installs_pacman_conf(self):
        text = _pkgbuild_text()
        self.assertIn("/usr/share/glue/pacman.conf", text)

    def test_installs_usr_bin_launcher(self):
        text = _pkgbuild_text()
        self.assertIn("/usr/bin/glue-install", text)

    def test_pkgrel_bumped_above_five(self):
        text = _pkgbuild_text()
        for line in text.splitlines():
            if line.startswith("pkgrel="):
                rel = int(line.split("=", 1)[1].strip())
                self.assertGreater(rel, 5, "pkgrel must be bumped beyond old value 5")
                return
        self.fail("pkgrel= not found in PKGBUILD")

    def test_no_bash_dep_required_by_installer(self):
        # The new installer is pure Python - bash is not needed as an explicit dep
        text = _pkgbuild_text()
        # 'bash' may appear in comments; must not appear in depends array line
        depends_line = next(
            (ln for ln in text.splitlines() if ln.strip().startswith("depends=")), ""
        )
        self.assertNotIn("'bash'", depends_line)


# ---------------------------------------------------------------------------
# Launcher contents
# ---------------------------------------------------------------------------

class TestLauncherContents(unittest.TestCase):

    def test_launcher_under_20_lines(self):
        lines = _launcher_lines()
        self.assertLess(len(lines), 20, f"Launcher has {len(lines)} lines (must be < 20)")

    def test_launcher_contains_python3_module(self):
        text = _LAUNCHER.read_text()
        self.assertIn("python3 -m glue_installer", text)

    def test_launcher_contains_at_args(self):
        text = _LAUNCHER.read_text()
        self.assertIn('"$@"', text)

    def test_launcher_no_whiptail(self):
        text = _LAUNCHER.read_text()
        self.assertNotIn("whiptail", text)

    def test_launcher_sets_pythonpath(self):
        text = _LAUNCHER.read_text()
        self.assertIn("PYTHONPATH", text)
        self.assertIn("/usr/lib/glue-installer", text)


# ---------------------------------------------------------------------------
# find_catalog() search order
# ---------------------------------------------------------------------------

class TestFindCatalog(unittest.TestCase):

    def setUp(self):
        # Force re-import so we get the real module under test
        if "glue_installer.__main__" in sys.modules:
            importlib.reload(sys.modules["glue_installer.__main__"])
        from glue_installer.__main__ import find_catalog
        self._find_catalog = find_catalog

    def _make_tmp_catalog(self, tmp_dir: Path) -> Path:
        """Create a minimal catalog.json under tmp_dir and return its path."""
        catalog_path = tmp_dir / "catalog.json"
        catalog_path.write_text('{"version":1}')
        return catalog_path

    def test_env_override_wins(self):
        with tempfile.TemporaryDirectory() as tmp:
            env_catalog = Path(tmp) / "custom_catalog.json"
            env_catalog.write_text("{}")
            old = os.environ.pop("GLUE_CATALOG", None)
            try:
                os.environ["GLUE_CATALOG"] = str(env_catalog)
                result = self._find_catalog()
                self.assertEqual(result, env_catalog)
            finally:
                os.environ.pop("GLUE_CATALOG", None)
                if old is not None:
                    os.environ["GLUE_CATALOG"] = old

    def test_packaged_path_wins_when_env_absent_and_file_exists(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            packaged_dir = tmp_path / "usr/share/glue-installer/catalog"
            packaged_dir.mkdir(parents=True)
            packaged_catalog = packaged_dir / "catalog.json"
            packaged_catalog.write_text("{}")

            old = os.environ.pop("GLUE_CATALOG", None)
            try:
                result = self._find_catalog(base_prefix=tmp)
                self.assertEqual(result, packaged_catalog)
            finally:
                if old is not None:
                    os.environ["GLUE_CATALOG"] = old

    def test_repo_fallback_when_packaged_missing(self):
        with tempfile.TemporaryDirectory() as tmp:
            # No packaged catalog in this tmp prefix
            old = os.environ.pop("GLUE_CATALOG", None)
            try:
                result = self._find_catalog(base_prefix=tmp)
                # Should fall back to the repo-relative catalog
                self.assertTrue(result.name == "catalog.json")
                self.assertIn("catalog", str(result))
                # Repo fallback path should be resolvable from the package root
                self.assertTrue(
                    str(result).startswith(str(_PKG_ROOT)) or result.exists(),
                    f"Fallback {result} is neither under PKG_ROOT nor exists"
                )
            finally:
                if old is not None:
                    os.environ["GLUE_CATALOG"] = old

    def test_root_prefix_yields_absolute_path_regardless_of_cwd(self):
        """Regression: base_prefix='/' must produce /usr/share/..., never a
        CWD-relative 'usr/share/...'. Path('/'.rstrip('/')) == Path('') made the
        packaged candidate relative, so the live ISO never found its catalog."""
        with tempfile.TemporaryDirectory() as tmp:
            # Decoy: a RELATIVE usr/share/... tree inside the CWD. With the bug,
            # find_catalog(base_prefix='/') resolves against this and returns a
            # relative path; fixed code must ignore it.
            decoy_dir = Path(tmp) / "usr/share/glue-installer/catalog"
            decoy_dir.mkdir(parents=True)
            (decoy_dir / "catalog.json").write_text("{}")

            old_env = os.environ.pop("GLUE_CATALOG", None)
            old_cwd = os.getcwd()
            try:
                os.chdir(tmp)
                result = self._find_catalog(base_prefix="/")
                self.assertTrue(
                    result.is_absolute(),
                    f"find_catalog(base_prefix='/') returned relative path {result}"
                )
                self.assertNotEqual(result, Path("usr/share/glue-installer/catalog/catalog.json"))
            finally:
                os.chdir(old_cwd)
                if old_env is not None:
                    os.environ["GLUE_CATALOG"] = old_env

    def test_env_overrides_even_when_packaged_exists(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            # Create both a packaged and an env-specified catalog
            packaged_dir = tmp_path / "usr/share/glue-installer/catalog"
            packaged_dir.mkdir(parents=True)
            (packaged_dir / "catalog.json").write_text("{}")
            env_catalog = tmp_path / "env_override.json"
            env_catalog.write_text("{}")

            old = os.environ.pop("GLUE_CATALOG", None)
            try:
                os.environ["GLUE_CATALOG"] = str(env_catalog)
                result = self._find_catalog(base_prefix=tmp)
                self.assertEqual(result, env_catalog)
            finally:
                os.environ.pop("GLUE_CATALOG", None)
                if old is not None:
                    os.environ["GLUE_CATALOG"] = old


if __name__ == "__main__":
    unittest.main()


# ---------------------------------------------------------------------------
# gluewc PKGBUILD guards
# ---------------------------------------------------------------------------

class TestGluewcPkgbuildGuards(unittest.TestCase):
    def setUp(self):
        self.text = (_PKG_ROOT.parent / "gluewc" / "PKGBUILD").read_text()

    def test_adaptive_sync_guard(self):
        self.assertIn("wlr_output_state_set_adaptive_sync_enabled", self.text)
        self.assertIn("lost per-output adaptive_sync", self.text)

    def test_alacritty_default_guard(self):
        self.assertIn("bind_insert = mod+Return = spawn:alacritty", self.text)
        self.assertIn("no longer the default terminal", self.text)

    def test_source_unchanged(self):
        # GitHub stays the default; GLUEWC_SRC only overrides it for local builds
        self.assertIn('source=("gluewc::git+${GLUEWC_SRC:-https://github.com/vladbiber/gluewc.git}#commit=$_commit")', self.text)
        self.assertRegex(self.text, r"\n_commit=[0-9a-f]{40}\n")

    #: the bar's hardware keys are guarded the same way
    def test_xf86_keybinding_guard(self):
        self.assertIn("XF86MonBrightnessUp = spawn:gluewc-backlight up", self.text)
        self.assertIn("XF86AudioRaiseVolume = spawn:.*wpctl set-volume", self.text)
        self.assertIn("XF86AudioPlay = spawn:playerctl play-pause", self.text)
        self.assertIn("lost the XF86 brightness/volume/media keybindings", self.text)

    def test_glueqs_depends_on_bar_runtime(self):
        text = (_PKG_ROOT.parent / "glueqs" / "PKGBUILD").read_text()
        depends = re.search(r"^depends=\((.*?)\)", text, re.S | re.M).group(1)
        for pkg in ("brightnessctl", "playerctl", "upower",
                    "power-profiles-daemon", "wl-clipboard", "quickshell"):
            self.assertIn(f"'{pkg}'", depends)
        self.assertNotIn("noctalia-qs", depends)


# ---------------------------------------------------------------------------
# gluemac + macshell PKGBUILDs (local sources mounted by build.sh)
# ---------------------------------------------------------------------------

class TestGluemacPkgbuilds(unittest.TestCase):
    def setUp(self):
        self.mac = (_PKG_ROOT.parent / "gluemac" / "PKGBUILD").read_text()
        self.shell = (_PKG_ROOT.parent / "macshell" / "PKGBUILD").read_text()

    def test_sources_are_github_or_mounted_checkouts(self):
        self.assertIn('git+${GLUEMAC_SRC:-https://github.com/vladbiber/gluemac.git}', self.mac)
        self.assertIn('git+${MACSHELL_SRC:-https://github.com/vladbiber/macshell.git}', self.shell)
        build = (_PKG_ROOT.parent.parent / "build.sh").read_text()
        self.assertIn('SRC_MOUNTS="$SRC_MOUNTS -v $HOME/$1:/src/$1:ro"', build)
        self.assertIn("local_src gluemac GLUEMAC_SRC", build)
        self.assertIn("local_src gluemac-macshell MACSHELL_SRC", build)
        make_iso = (_PKG_ROOT.parent.parent / "scripts" / "make-iso.sh").read_text()
        self.assertIn("noctalia-shell gluemac gluewin \\\n           inter-font ttf-roboto-flex macshell", make_iso)

    def test_gluemac_needs_pango_and_librsvg_and_guards_shell_autostart(self):
        depends = re.search(r"^depends=\((.*?)\)", self.mac, re.S | re.M).group(1)
        for pkg in ("wlroots0.20", "pango", "librsvg", "lcms2", "libglvnd", "mesa"):
            self.assertIn(f"'{pkg}'", depends)
        # SceneFX is vendored and linked statically
        self.assertNotIn("scenefx", depends)
        makedepends = re.search(r"^makedepends=\((.*?)\)", self.mac, re.S | re.M).group(1)
        for pkg in ("meson", "ninja"):
            self.assertIn(f"'{pkg}'", makedepends)
        self.assertIn("autostart = glue-macshell", self.mac)

    def test_macshell_credits_upstream_and_replaces_gluemac_shell(self):
        self.assertIn("Rickky (@0-ss)", self.shell)
        self.assertIn("https://github.com/0-ss/MacShell", self.shell)
        self.assertIn("license=('MIT')", self.shell)
        self.assertIn("replaces=('gluemac-shell')", self.shell)
        self.assertIn('local qs="$pkgdir/etc/xdg/quickshell"', self.shell)
        self.assertIn('"$pkgdir/usr/bin/glue-macshell"', self.shell)
        self.assertIn('"$pkgdir/etc/pam.d/maclock"', self.shell)
        # pacman updates it, and no Apple logo ships
        self.assertIn('macshell-update', self.shell)
        self.assertIn('apple-logo-*.svg', self.shell)
        depends = re.search(r"^depends=\((.*?)\)", self.shell, re.S | re.M).group(1)
        for pkg in ("quickshell", "awww", "inter-font", "ttf-roboto-flex", "glue-branding"):
            self.assertIn(f"'{pkg}'", depends)


# ---------------------------------------------------------------------------
# nvwm PKGBUILD keeps alacritty as the default terminal
# ---------------------------------------------------------------------------

class TestNvwmPkgbuildTerminal(unittest.TestCase):
    def setUp(self):
        self.text = (_PKG_ROOT.parent / "nvwm" / "PKGBUILD").read_text()

    def test_no_st_rewrite(self):
        self.assertNotIn("spawn:st", self.text)
        self.assertNotIn("terminal       = st", self.text)

    def test_alacritty_default_guard(self):
        self.assertIn("grep -q '^terminal       = alacritty' config.conf", self.text)
        self.assertIn("no longer defaults to alacritty", self.text)

    def test_alacritty_is_a_dependency(self):
        m = re.search(r"^depends=\((.*?)\)", self.text, re.S | re.M)
        self.assertIn("'alacritty'", m.group(1))


# ---------------------------------------------------------------------------
# Quickshell desktops: glue-hyprland, caelestia-shell (on gluewc), ii-vynx and their deps
# ---------------------------------------------------------------------------

class TestHyprlandPkgbuilds(unittest.TestCase):
    PKGS = _PKG_ROOT.parent

    def _read(self, name):
        return (self.PKGS / name / "PKGBUILD").read_text()

    def _depends(self, name):
        return re.search(r"^depends=\((.*?)\)", self._read(name), re.S | re.M).group(1)

    def test_every_dependency_is_built_before_its_user(self):
        make_iso = (self.PKGS.parent / "scripts" / "make-iso.sh").read_text()
        loop = re.search(r"^for pkg in (.*?); do", make_iso, re.S | re.M).group(1)
        order = loop.replace("\\", " ").split()
        before = {
            "caelestia-cli": ["python-materialyoucolor", "swappy"],
            "caelestia-shell": ["caelestia-cli", "libcava", "qt6-m3shapes",
                                "ttf-material-symbols-variable", "ttf-rubik-vf", "swappy"],
            "ii-vynx": ["matugen", "wlogout", "swappy", "ttf-google-sans-flex",
                        "ttf-readex-pro", "otf-space-grotesk", "ttf-material-symbols-variable"],
        }
        for pkg, deps in before.items():
            self.assertIn(pkg, order)
            for dep in deps:
                self.assertIn(f"'{dep}'", self._depends(pkg), (pkg, dep))
                self.assertLess(order.index(dep), order.index(pkg), (dep, pkg))
        self.assertIn("glue-hyprland", order)

    def test_shells_use_the_repo_quickshell(self):
        for pkg in ("caelestia-shell", "ii-vynx"):
            depends = self._depends(pkg)
            self.assertIn("'quickshell'", depends, pkg)
            self.assertNotIn("quickshell-git", depends, pkg)

    def test_launcher_starts_ii_only(self):
        launcher = (self.PKGS / "glue-hyprland" / "glue-hyprland").read_text()
        self.assertIn("ii-vynx-seed", launcher)
        self.assertIn('exec start-hyprland -- -c "$conf"', launcher)
        self.assertNotIn("caelestia", launcher)
        self.assertNotIn("caelestia", self._read("glue-hyprland"))
        self.assertFalse((self.PKGS / "glue-hyprland" / "caelestia").exists())
        self.assertIn("'adwaita-cursors'", self._depends("glue-hyprland"))

    def test_caelestia_is_patched_for_gluewc(self):
        text = self._read("caelestia-shell")
        self.assertIn('sh "$startdir/glue/apply.sh" "$pkgdir/etc/xdg/quickshell/caelestia"', text)
        glue = self.PKGS / "caelestia-shell" / "glue"
        hypr = (glue / "services" / "Hypr.qml").read_text()
        self.assertNotIn("import Quickshell.Hyprland", hypr)
        self.assertIn("gluewc-msg", hypr)
        self.assertIn('"/workspaces"', hypr)
        apply = (glue / "apply.sh").read_text()
        self.assertIn("set -eu", apply)
        self.assertIn("sourceComponent: wallpaperBackground", apply)
        result = subprocess.run(["sh", "-n", str(glue / "apply.sh")], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_ii_venv_is_system_wide_and_seed_keeps_user_files(self):
        text = self._read("ii-vynx")
        self.assertIn('"/usr/lib/ii-vynx/venv"', text)
        self.assertIn("--relocatable", text)
        for dep in ("python-dbus", "fd", "zip", "unzip", "bluez-utils"):
            self.assertIn(f"'{dep}'", self._depends("ii-vynx"), dep)
        seed = (self.PKGS / "ii-vynx" / "ii-vynx-seed").read_text()
        self.assertIn('[ -d "$cfg/hypr/custom" ] ||', seed)
        self.assertIn("--exclude=colors.conf", seed)
        result = subprocess.run(["sh", "-n"], input=seed, text=True, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
