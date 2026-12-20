"""
Data types shared by the plan resolver and its helpers (no logic, no I/O).
"""

from __future__ import annotations

from dataclasses import dataclass, field
from typing import Dict, List

class PlanError(Exception):
    """Raised for any selection validation failure. Message names the offending field/id."""


@dataclass
class Selection:
    kernel_id: str
    init_id: str
    session_ids: List[str]
    shell_choice: Dict[str, str]  # session_id -> shell_id, required when shell_choices non-empty
    support_ids: List[str]
    gaming: bool
    minimal: bool
    # CPU scheduler from the Gaming screen; only consulted when
    # gaming is True. Defaults to scx_lavd so existing callers keep working.
    scheduler: str = "scx_lavd"
    # Swap screen: auto|zram|none, hibernate laptop-only
    swap_mode: str = "auto"
    hibernate: bool = False
    # Offline install: clone the live system with rsync instead
    # of basestrap; kernel_id/init_id are then the live ones (linux, runit).
    offline: bool = False
    # Secure Boot page: sbctl keys + signed, config-enrolled Limine (UEFI)
    secure_boot: bool = False
    # Security page: basic|hardened|super, applied by `glue-security level`
    security_level: str = "basic"
    # Catalog server id, "" = a desktop (or bare minimal) install
    server: str = ""


@dataclass
class PlannedFile:
    path: str
    content: str
    mode: int  # e.g. 0o644


@dataclass
class InstallPlan:
    packages: List[str]    # deduplicated, sorted alphabetically
    services: List[str]    # deduplicated, sorted alphabetically
    files: List[PlannedFile]  # sorted by path
    warnings: List[str]    # in the fixed order documented above
    # extra kernel cmdline tokens for limine.conf (sorted, deduplicated)
    cmdline_extra: List[str] = field(default_factory=list)
    # glue-security level run on the target after configuration
    security_level: str = "basic"
