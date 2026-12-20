"""The one-choice Calamares pages: ids, texts and defaults.

Pure data built from the catalog; calamares_config renders them into
settings.conf, modules/*.conf and ChoiceData.js and reads the answers back.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from typing import List, Optional

GS_PREFIX = "packagechooser_"
GAMING_ON = "gaming"
GAMING_OFF = "no-gaming"
GAMING_XBOX = "gaming-xbox"
OFFICE_ON = "office"
OFFICE_OFF = "no-office"
PURPOSE_DESKTOP = "desktop"    # the other purpose ids are catalog server ids
EPIC_ON = "epic"
EPIC_OFF = "no-epic"
SECUREBOOT_ON = "secureboot"
SECUREBOOT_OFF = "no-secureboot"
# Security page item id -> selection security_level
SECURITY_LEVELS = {"security-basic": "basic", "security-hardened": "hardened",
                   "security-super": "super"}
# one-choice QML pages (ChoicePage.qml) in the order the user sees them; the
# desktop page comes right after gluepurpose
PAGE_IDS = ("gluepurpose", "gluekernel", "glueinit", "gluegaming", "glueepic",
            "glueoffice", "gluesecureboot", "gluesecurity")
# pages a server install ignores: they say so instead of showing choices
DESKTOP_ONLY = ("gluegaming", "glueepic", "glueoffice")


@dataclass
class Item:
    id: str
    name: str
    description: str
    badge: str = ""
    points: List[str] = field(default_factory=list)


@dataclass
class Page:
    id: str
    step: str
    mode: str                      # optional|required|optionalmultiple
    items: List[Item] = field(default_factory=list)
    default: Optional[str] = None  # pre-selected item id
    title: str = ""
    subtitle: str = ""

    @property
    def gs_key(self) -> str:
        return GS_PREFIX + self.id

    def item_ids(self) -> List[str]:
        return [it.id for it in self.items if it.id]


def build_pages(catalog) -> List[Page]:
    """The one-choice pages, ids and texts taken from the catalog only."""
    purpose = Page("gluepurpose", "Purpose", "required",
                   title="What is this computer for?",
                   subtitle="A server install has no desktop: you work on it over "
                            "SSH or on its console.",
                   default=PURPOSE_DESKTOP)
    purpose.items.append(Item(
        PURPOSE_DESKTOP, "Desktop or laptop",
        "A computer you sit at: you pick the desktop, games and apps on the next "
        "pages.", badge="Recommended",
        points=["Want both? Pick this, then tick Miniserver next to your desktop: "
                "it turns the computer into a small server from the login screen"]))
    for s in catalog.servers:
        purpose.items.append(Item(s.id, s.name, s.description, points=list(s.points)))

    kernel = Page("gluekernel", "Kernel", "required",
                  title="Choose the kernel",
                  subtitle="The kernel is the core of the system. If you are not "
                           "sure, keep the recommended one.")
    for k in catalog.kernels:
        kernel.items.append(Item(k.id, k.name, k.description,
                                 badge="Recommended" if k.primary else ""))
    kernel.default = next((k.id for k in catalog.kernels if k.primary),
                          catalog.kernels[0].id)

    init = Page("glueinit", "Init system", "required",
                title="Choose the init system",
                subtitle="The init system starts your computer's services. All "
                         "three work the same for everyday use; keep the "
                         "recommended one if you are not sure.")
    for i in catalog.inits:
        init.items.append(Item(i.id, i.name, i.description,
                               badge="Recommended" if i.recommended else ""))
    init.default = next((i.id for i in catalog.inits if i.recommended),
                        catalog.inits[0].id)

    gaming = Page("gluegaming", "Gaming", "required",
                  title="Do you play games on this computer?",
                  subtitle="Gaming sets everything up in one go, so games work "
                           "right after the first login.")
    gaming.items.append(Item(
        GAMING_ON, "Yes, set it up for gaming",
        "Ready to play right after install, tuned like CachyOS.",
        badge="Larger download",
        points=["Steam with Proton, plus Heroic and Lutris for Epic, GOG and others",
                "Wine for Windows programs",
                "Graphics drivers for your card, installed automatically",
                "MangoHud, GameMode and Gamescope for FPS and smoother play",
                "Record the screen, clips and replays with GPU Screen Recorder (Alt+Z)",
                "PlayStation, Switch, Steam and Xbox controllers, also over Bluetooth",
                "A CPU scheduler and process priorities tuned for games"]))
    gaming.items.append(Item(
        GAMING_XBOX, "Yes, gaming with an Xbox Wireless Adapter",
        "Everything above, plus the driver for Microsoft's USB wireless "
        "adapter.",
        badge="Larger download",
        points=["Only if you use the Xbox Wireless Adapter stick",
                "Xbox controllers over Bluetooth already work with the option above",
                "Xbox 360 and xinput-mode pads stop working on USB with this driver"]))
    gaming.items.append(Item(
        GAMING_OFF, "No, keep it light",
        "A smaller, lighter system. You can still install Steam or other "
        "launchers later from Glue Apps."))
    gaming.default = GAMING_OFF

    epic = Page("glueepic", "Epic Games", "required",
                title="Epic Games and Fortnite?",
                subtitle="Epic's own launcher for Linux is new and still a beta. "
                         "Most games work without any of this; Fortnite needs all "
                         "of it.", default=EPIC_OFF)
    epic.items.append(Item(
        EPIC_OFF, "No, not now",
        "Other Epic games also run from Heroic, which comes with the gaming setup. "
        "You can add this later with `sudo pacman -S glue-epic`.",
        badge="Recommended"))
    epic.items.append(Item(
        EPIC_ON, "Yes, set it up for Epic Games",
        "Epic's official launcher, the kernel that Easy Anti-Cheat accepts and "
        "Epic's anti-cheat service.", badge="Beta",
        points=["Turns on the gaming setup and Secure Boot too",
                "After the first restart open \"Epic Games\" from the menu: it "
                "finishes the setup and tells you what is missing",
                "The computer must start in UEFI mode and have Secure Boot, TPM 2.0 "
                "and VT-d or AMD-Vi (IOMMU) turned on in the firmware settings",
                "NVIDIA cards: GeForce GTX 900 or newer",
                "Fortnite starts from its own boot, \"Restart into Fortnite mode\" "
                "in the menu; the normal start stays as it is",
                "Epic does not officially support Glue Linux: an update from Epic "
                "can break it"]))

    office = Page("glueoffice", "Office", "required",
                  title="Do you want an office suite?",
                  subtitle="Documents, spreadsheets and presentations that open "
                           "and save Microsoft Office files.")
    office.items.append(Item(
        OFFICE_ON, "Yes, install ONLYOFFICE",
        "Looks and works like Microsoft Office: the same ribbon tabs as Word, "
        "Excel and PowerPoint.",
        badge="About 300 MB",
        points=["Documents, spreadsheets and presentations in one app",
                "Opens and saves .docx, .xlsx and .pptx files with their layout intact",
                "Free and open source, works offline"]))
    office.items.append(Item(
        OFFICE_OFF, "No, not now",
        "You can install ONLYOFFICE or LibreOffice later from Glue Apps."))
    office.default = OFFICE_OFF

    secure = Page("gluesecureboot", "Secure Boot", "required",
                  title="Set up Secure Boot?",
                  subtitle="Secure Boot lets the computer start only a boot "
                           "menu and kernel signed with your own keys. Most "
                           "people can leave it off.")
    secure.items.append(Item(
        SECUREBOOT_OFF, "No, start normally",
        "Works on every computer. You can turn it on later with "
        "`sudo glue-secureboot enable`.", badge="Recommended"))
    secure.items.append(Item(
        SECUREBOOT_ON, "Yes, set up Secure Boot",
        "Glue Linux creates its own keys and signs its boot menu and kernels.",
        points=["Only for computers that start in UEFI mode",
                "If Secure Boot is in Setup Mode, the keys are enrolled now "
                "together with Microsoft's, so Windows keeps starting",
                "Otherwise: clear the Secure Boot keys in the firmware settings, "
                "then run `sudo glue-secureboot enable` once",
                "Other Linux systems on this computer only start from the menu "
                "while Secure Boot is off, unless they are signed with these keys"]))
    secure.default = SECUREBOOT_OFF
    pages = [purpose, kernel, init, gaming, epic, office, secure, security_page()]
    assert tuple(p.id for p in pages) == PAGE_IDS
    return pages


def security_page() -> Page:
    page = Page("gluesecurity", "Security", "required",
                title="How much protection do you want?",
                subtitle="Disk encryption is chosen on the Partitions page, where you "
                         "set its passphrase. Everything else here can be changed "
                         "later in Settings; encryption cannot.")
    page.items.append(Item(
        "security-basic", "Basic",
        "Strong protection that costs you nothing in speed or games.",
        badge="Recommended",
        points=["Firewall on",
                "AppArmor keeps apps inside their limits",
                "Kernel protections with zero cost",
                "Security update notices",
                "Blocks phishing pages and malicious ads (uBlock Origin in the browser)",
                "Zero impact on games",
                "Better protected out of the box than Arch, Artix or Linux Mint"]))
    page.items.append(Item(
        "security-hardened", "Hardened",
        "More walls between apps, for a tiny cost in speed.",
        points=["Everything in Basic",
                "Apps cannot read each other's memory",
                "A random Wi-Fi MAC address for every network",
                "Kernel memory laid out so bugs are harder to exploit",
                "Ransomware protection: daily copies of your documents and photos "
                "that only the system can change",
                "Under 1-2% slower in games (estimate)",
                "Breaks: game trainers and Cheat Engine"]))
    page.items.append(Item(
        "security-super", "Super hardened",
        "Maximum protection for sensitive work. Not for gaming.",
        points=["Encrypt the disk too: tick Encrypt system on the Partitions page "
                "(go Back). Without it a stolen laptop can be read",
                "Secure Boot is set up automatically on UEFI computers",
                "Hardened kernel with kernel lockdown",
                "USBGuard: new USB devices stay blocked until you allow them",
                "Shuts down when you close the lid, so the encryption key never "
                "stays in memory; the screen locks after 5 idle minutes, never "
                "during a video",
                "Freed memory wiped, Thunderbolt/USB-C memory attacks blocked",
                "LibreWolf instead of Firefox",
                "10-30% slower; Steam, Flatpak apps and anti-cheat games may stop working",
                "No hibernation; with an NVIDIA card kernel lockdown is skipped"]))
    page.items[0].points.append("Antivirus for downloads (ClamAV): one switch in Settings")
    page.default = "security-basic"
    return page
