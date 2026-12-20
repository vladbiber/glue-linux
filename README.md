# Glue Linux

A light, Arch-based Linux distribution without systemd, tuned for gaming and
easy enough for someone who has never installed Linux.

> **Beta.** Glue Linux is tested on a small number of machines. Back up your
> data before installing next to another system, and please report problems in
> [Issues](https://github.com/vladbiber/glue-linux/issues) (attach the link
> from `glue-debug --upload`).

![gluewc with the glueqs bar](packages/glue-installer/catalog/screenshots/gluewc-glueqs-bar.png)

- **No systemd:** pick **dinit** (default), **runit** or **OpenRC** at install time.
- **Kernel:** `linux-cachyos` (default), `linux-zen`, or CachyOS's handheld
  kernel with the Steam Deck and ROG Ally patches. On CPUs with x86-64-v3 the
  kernel and the gaming packages come from CachyOS's v3 builds.
- **Graphical installer:** Calamares with Glue's own pages for the network,
  the desktops, the kernel, the init system and gaming.
- **Twelve desktops, install as many as you like:** gluewc + glueqs (default),
  gluewc + Noctalia, gluewc + Caelestia, gluewc + MacShell, Glue Mac,
  WinGlue, Hyprland + ii, nvwm, KDE Plasma, XFCE, GNOME and Cinnamon. Several of
  them can be installed at the same time, side by side; the login screen lets you
  pick which one to start each time.
- **Miniserver mode:** one more choice on the login screen. The same computer
  becomes a quiet server you reach over SSH, with the screen off and no
  desktop running, until you log in to a desktop again.
- **Server installs:** a bare server (SSH, firewall, Tailscale, no desktop at
  all) or an AI and render server for a gaming PC, with the drivers for its
  graphics card, Ollama and FFmpeg. See [Servers](#servers).
- **Epic Games (beta):** Epic's own launcher and what Fortnite needs to start.
  See [Epic Games and Fortnite](#epic-games-and-fortnite-beta).
- **Glue Handheld (in progress):** an edition for the Steam Deck and the ROG
  Ally, driven entirely with the controller and the touchscreen. A clean
  console-style login with the desktop picker in a corner, and four
  console-style desktops: Glue Home, Glue Five, Glue Four and Glue Wave.
  Recent apps with pins and folders, Steam games on the home screen, the Home
  button to jump between apps, your own button binds, Steam Gaming Mode and
  gluewin as sessions. Details in [handheld/README.md](handheld/README.md).
- **Glue Apps:** one store for the system repositories, Flathub, the AUR and
  AppImages, with a system update that keeps going when one package can't.
- **Gaming in one click:** Steam with Proton-CachyOS and GE-Proton, Heroic,
  Lutris, Wine, GameMode, MangoHud, Gamescope, the `scx_lavd` scheduler and
  ananicy-cpp priorities. `gamemoderun` and Game Mode switch to the
  performance profile, and the open-file limit fits Proton. Graphics drivers
  are picked for your card.

## Download

**[Glue Linux Beta 2026-12-20](https://archive.org/details/glue-runit-20261220-x86_64)**
(`glue-runit-20261220-x86_64.iso`, 3.2 GB, on the Internet Archive):
[direct download](https://archive.org/download/glue-runit-20261220-x86_64/glue-runit-20261220-x86_64.iso)
or [torrent](https://archive.org/download/glue-runit-20261220-x86_64/glue-runit-20261220-x86_64_archive.torrent),
usually the faster of the two.

**[Glue Handheld 2026-12-09](https://archive.org/details/glue-runit-20261209-x86_64-handheld)**
(`glue-runit-20261209-x86_64-handheld.iso`, 3.3 GB), the edition for the Steam Deck and the ROG Ally:
[direct download](https://archive.org/download/glue-runit-20261209-x86_64-handheld/glue-runit-20261209-x86_64-handheld.iso)
or [torrent](https://archive.org/download/glue-runit-20261209-x86_64-handheld/glue-runit-20261209-x86_64-handheld_archive.torrent).
It has only been tested in a virtual machine so far, not on a real handheld,
and it does not have the server installs and the Epic Games page yet.

Download the `.sha256` and `.sig` files next to the ISO and check it:

```sh
sha256sum -c glue-runit-20261220-x86_64.iso.sha256
curl -LO https://raw.githubusercontent.com/vladbiber/glue-linux/main/packages/glue-keyring/glue.gpg
gpg --import glue.gpg
gpg --verify glue-runit-20261220-x86_64.iso.sig glue-runit-20261220-x86_64.iso
```

For the handheld ISO use the same commands with `glue-runit-20261209-x86_64-handheld`.
The signature must come from `AD7968C58A7207B04514DB731B8E340953FBCD66`,
the same key that signs the [glue] repository.

## Installing

Boot the ISO (Ventoy works). The live desktop opens **Glue Welcome**; press
**Install Glue Linux**. The installer asks, in this order:

1. **Network:** shows whether you are online and opens the Wi-Fi window. The
   install downloads its packages, so it needs a connection.
2. **Location, keyboard, partitions, user.** *Encrypt system* puts the root
   partition in LUKS; the passphrase is asked at boot with your keyboard
   layout. An existing EFI partition can be
   reused without formatting: when another system already boots with Limine
   from it, Glue adds its entries at the end of that menu and keeps a backup
   of the original `limine.conf`. Other operating systems found on the disks
   get their own entries.
3. **What the computer is for:** a desktop, a server, or an AI and render
   server. The pages about desktops and gaming are skipped for a server.
4. **Desktop:** cards with a preview, how light each desktop is and how much
   memory it uses when idle. Pick one or more.
5. **Kernel** and **init system** (the defaults are fine for most people).
6. **Gaming:** yes or no, and **Epic Games**, off by default.

With a desktop you always get the app store, Bluetooth, PipeWire,
NetworkManager, zram swap, Wi-Fi regulatory data and microcode. SSDs are mounted with
TRIM, everything with `noatime`.

### Graphics on the live system

The live desktop runs gluewc on your graphics card. If the card can't run it
(an unsupported or very old GPU), the installer opens in a simple full-screen
mode instead; the boot menu also has **NVIDIA off** and **safe graphics**
entries. When something goes wrong, `glue-debug --upload` in a terminal
collects the graphics and session logs and gives you a link to share.

Laptops with NVIDIA work both in hybrid mode (Intel or AMD drives the screen)
and with the MUX switched to the NVIDIA card. The installed system gets the
NVIDIA driver for your card's generation and a `prime-run` helper; put
`prime-run %command%` in a Steam game's launch options to run it on the
dedicated GPU of a hybrid laptop.

## After the install

- **Glue Welcome** opens at login (Super+Shift+F1 brings it back): the keys of
  the desktop you are in, an update button, system information and settings.
- **Glue Apps** ([separate repository](https://github.com/vladbiber/glue-apps))
  searches every source at once. *Update all* asks for the password once,
  clears a lock left by a power cut, refreshes the package keys, and if one
  package cannot be upgraded it leaves it for later and updates the rest.
  Flatpak and AUR apps are updated after the system, so a broken AUR recipe
  never blocks system updates.
- **Screen sharing** works on gluewc through the desktop portal (Discord,
  OBS, browsers).
- On the tiling desktops folders open in Files, pictures in Image Viewer,
  videos in Celluloid and PDFs in Papers, even when KDE or Cinnamon are
  installed next to them.

## Servers

Both server installs come without a desktop or a login screen, and with SSH on
from the first start. The firewall lets in only SSH and your own Tailscale
network. Root cannot log in over SSH, and the computer never goes to sleep,
also with a laptop's lid closed.

```sh
sudo tailscale up            # once: reach the server from anywhere
glue-server                  # its addresses, the graphics card, what is running
sudo glue-server keys-only   # SSH keys only, no passwords (after ssh-copy-id)
```

The **AI and render server** adds the driver for your card (NVIDIA with CUDA,
NVENC and OpenCL, AMD with ROCm OpenCL, Intel with Quick Sync), FFmpeg with
hardware encoding, nvtop and `uv` for Python tools.
[Ollama](https://ollama.com) is downloaded at the first start (about 1.7 GB);
then `ollama run llama3.2` works on the server, and port 11434 answers on your
Tailscale network only. `sudo glue-server ai-update` gets a newer Ollama.

Docker, Blender, the CUDA toolkit and ComfyUI are not included; install them
when you need them (`sudo pacman -S docker blender cuda`).

## Epic Games and Fortnite (beta)

Epic has its own launcher for Linux, in beta. Epic does not officially support
Glue Linux, so an Epic update can break this at any time.

Tick **Epic Games** in the installer, or later `sudo pacman -S glue-epic`. Then
open *Epic Games* from the menu. The launcher itself works right away. Fortnite
and other Easy Anti-Cheat games also need:

- Glue installed in UEFI mode, with TPM 2.0 and the IOMMU (VT-d or AMD-Vi) on
- Secure Boot on; `glue-epic` sets up the keys and tells you what to change in
  the firmware settings
- with NVIDIA, a GeForce 900 or newer
- a second boot with the CachyOS kernel that Easy Anti-Cheat accepts, and
  Epic's anti-cheat service. `glue-epic` installs both, after asking; the
  service is closed source and runs as root

Your normal boot stays the default one. *Restart into Fortnite mode* in the menu
starts the other one once. `glue-epic status` shows what is missing and
`glue-epic remove` undoes all of it.

## The [glue] repository

Glue's own packages live in a signed pacman repository,
[glue-repo](https://github.com/vladbiber/glue-repo/releases/tag/x86_64), so
gluewc, glueqs, Glue Apps, the installer and the gaming pieces built without
systemd are updated with the rest of the system. It comes first in
`/etc/pacman.conf`, which keeps a package of the same name from another
repository or the AUR from replacing them. The signing key is in the
`glue-keyring` package.

It also carries a few apps that are not installed by default:

| Package | What it is |
|---|---|
| `ctify` | Lightweight music player (SDL2) |
| `spotc` | Spotify in the terminal, with slowed and reverb playback |
| `creader` | PDF, EPUB and comic reader (SDL2 + MuPDF) |
| `librespot` | Spotify Connect client, used by spotc |

```sh
sudo pacman -S ctify      # or: yay -S ctify
```

## Known limitations

- Secure Boot has to be off to start the installer. On the installed system
  `sudo glue-secureboot enable` sets it up with your own keys.
- The install downloads its packages, so it needs an internet connection.
- With disk encryption only the root partition is encrypted; /boot (the EFI
  partition) stays readable, because Limine cannot open LUKS.

## gluewc and glueqs

[gluewc](https://github.com/vladbiber/gluewc) is the default Wayland
compositor: tiling with three layouts (bsp, scroll, drift) on one key, an
overview on a tap of Super, animations and blur.
[glueqs](https://github.com/vladbiber/glueqs) is its bar and shell: launcher,
notifications, network, volume and brightness panels (with sleep mode), media
controls and a settings window for gluewc itself.

## Glue Mac

[gluemac](https://github.com/vladbiber/gluemac) is a gluewc fork that behaves
like macOS: floating windows with traffic lights, Spaces, Mission Control, full
screen apps in their own Space with the menu bar coming down at the top edge.
The menu bar, Dock, Spotlight, Control Center and lock screen are
[MacShell](https://github.com/0-ss/MacShell) by Rickky and vSuol, packaged
from [the Glue fork](https://github.com/vladbiber/macshell).

## Building the ISO

You need Docker; the build runs in a container, so any host distro works.

```sh
git clone https://github.com/vladbiber/glue-linux.git
cd glue-linux
./build.sh
```

`build.sh` builds the `[glue]` packages from `packages/` and runs `buildiso`
on `iso-profile/glue/`. When a GnuPG home with the signing key exists at
`~/.local/share/glue-signing` (or `GLUE_SIGN_HOME`), the packages and the
database are signed, and `scripts/publish-repo.sh` uploads the repository. The ISO lands in `out/` (about 2.6 GB). Later runs
reuse the package cache; `GLUE_PKGS="gluewc glueqs" ./build.sh` rebuilds only
the packages you name, and `GLUE_REPO_ONLY=1` stops after the repository
(for publishing package updates without a new ISO).
`GLUE_EDITION=handheld ./build.sh` builds the Steam Deck / ROG Ally edition
(see `handheld/README.md`).

Copy it to a Ventoy stick (`cp out/glue-runit-*.iso /run/media/$USER/Ventoy/ && sync`)
or write it with `dd`. To try it in a VM:

```sh
qemu-system-x86_64 -enable-kvm -m 6G -cdrom out/glue-runit-*-x86_64.iso
```

Prebuilt ISOs are on the Internet Archive, see [Download](#download).

## Repository layout

```
glue-linux/
├── build.sh, Dockerfile        # containerised ISO build
├── scripts/                    # make-iso.sh, headless checks and screenshot tools
├── iso-profile/glue/           # live ISO profile and overlay
└── packages/
    ├── glue-installer/         # install logic and the catalog of desktops/kernels
    ├── glue-calamares-config/  # Calamares pages, job modules and branding
    ├── glue-welcome/           # Welcome window and the Wi-Fi window
    ├── glue-apps/              # PKGBUILD for the store
    ├── glue-boot/              # Limine config generator and pacman hooks
    ├── glue-branding/          # wallpaper, os-release, terminal and rofi themes
    ├── glue-settings/          # sysctl and udev tuning
    ├── glue-server/            # server installs: Ollama service, firewall, glue-server
    ├── glue-epic/              # Epic Games Launcher and Easy Anti-Cheat setup
    ├── gluewc/, glueqs/, gluewin/, nvwm/ # desktops
    ├── glue-keyring/           # signing key of the [glue] repository
    ├── ctify/, spotc/, creader/, librespot/  # optional apps of the repository
    ├── calamares/, pahole/     # rebuilds that fix Artix and CachyOS packages
    └── scx-scheds/, ananicy-cpp/, lib32-mangohud/, ... # gaming pieces without systemd
```

Adding a desktop, kernel or shell is an edit of
`packages/glue-installer/catalog/catalog.json`; the Calamares pages are
generated from it (`python -m glue_installer.calamares_config`).

## Tests

The install logic, the generated Calamares files, the boot menu generator and
Glue Welcome are covered by about 1300 tests that run without root:

```sh
sh scripts/gate.sh
```

## Credits

Glue Linux is put together from the work of many projects:

- [Artix Linux](https://artixlinux.org) and [Arch Linux](https://archlinux.org):
  the base system, the init systems and artools, which builds the ISO
- [CachyOS](https://cachyos.org): the kernels, the v3 package builds,
  [CachyOS-Settings](https://github.com/CachyOS/CachyOS-Settings) (ported to
  dinit, runit and OpenRC in `glue-settings`) and the
  [ananicy rules](https://github.com/CachyOS/ananicy-rules)
- [Calamares](https://calamares.io): the graphical installer
- [dwl](https://codeberg.org/dwl/dwl), [wlroots](https://gitlab.freedesktop.org/wlroots/wlroots)
  and [SceneFX](https://github.com/wlrfx/scenefx): the base of gluewc and gluemac
- [Quickshell](https://quickshell.org): every shell here runs on it
- [MacShell](https://github.com/0-ss/MacShell) by Rickky and vSuol,
  [Noctalia](https://github.com/noctalia-dev/noctalia-shell),
  [Caelestia](https://github.com/caelestia-dots/shell),
  [ii](https://github.com/end-4/dots-hyprland) by end-4 through the
  [ii-vynx fork](https://github.com/P3DROVFX/ii-p3drovfx) and
  [ilyamiro's configuration](https://github.com/ilyamiro/nixos-configuration):
  the desktop shells
- [Hyprland](https://hyprland.org), [KDE Plasma](https://kde.org/plasma-desktop),
  [GNOME](https://www.gnome.org), [XFCE](https://xfce.org) and
  [Cinnamon](https://github.com/linuxmint/cinnamon): the other desktops
- [greetd](https://sr.ht/~kennylevinsen/greetd), [ReGreet](https://github.com/rharish101/ReGreet)
  and [cage](https://www.hjdskes.nl/projects/cage/): the login screen
- [sched-ext](https://github.com/sched-ext/scx), [ananicy-cpp](https://gitlab.com/ananicy-cpp/ananicy-cpp),
  [GameMode](https://github.com/FeralInteractive/gamemode),
  [MangoHud](https://github.com/flightlessmango/MangoHud),
  [GE-Proton](https://github.com/GloriousEggroll/proton-ge-custom) and
  [Limine](https://github.com/limine-bootloader/limine)
- [matugen](https://github.com/InioX/matugen), [swww](https://github.com/LGFae/swww),
  [wlogout](https://github.com/ArtsyMacaw/wlogout), [cava](https://github.com/LukashonakV/cava),
  [m3shapes](https://github.com/soramanew/m3shapes) and
  [materialyoucolor](https://github.com/T-Dynamos/materialyoucolor-python),
  packaged in `[glue]` for the shells that need them
- [Inter](https://github.com/rsms/inter) and
  [Open Runde](https://github.com/lauridskern/open-runde) by Laurids Kern
  (SIL OFL 1.1): the fonts of MacShell

Each package keeps its upstream license; see `packages/*/PKGBUILD`.
