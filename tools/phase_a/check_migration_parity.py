#!/usr/bin/env python3
"""Phase A architecture fitness check: migration parity.

Core policy outcomes:
1) Every migration file must be either:
   - registered in `configure.swift`, or
   - explicitly listed in `migration_policy_allowlist.txt`.
2) Every registered migration must map to a real migration file.

This lets Phase A stay strict while still allowing intentional scaffold-era deferrals.
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
CONFIGURE_FILE = ROOT / "server/Sources/MusesServer/Bootstrap/configure.swift"
MIGRATIONS_ROOT = ROOT / "server/Sources/MusesServer"
ALLOWLIST_FILE = ROOT / "tools/phase_a/migration_policy_allowlist.txt"


@dataclass(frozen=True)
class Report:
    migration_files: set[str]
    registered: set[str]
    allowlisted_unregistered: set[str]

    @property
    def orphan_files(self) -> list[str]:
        """Migration files that are neither registered nor allowlisted."""
        return sorted(self.migration_files - self.registered - self.allowlisted_unregistered)

    @property
    def missing_files(self) -> list[str]:
        """Registered migrations that do not map to a file on disk."""
        return sorted(self.registered - self.migration_files)

    @property
    def stale_allowlist_entries(self) -> list[str]:
        """Allowlist names that no longer exist as migration files."""
        return sorted(self.allowlisted_unregistered - self.migration_files)


# -----------------------------
# Parsing helpers
# -----------------------------

def parse_registered_migrations(configure_text: str) -> set[str]:
    """Parse migration class names from app.migrations.add(...) lines."""
    pattern = re.compile(r"app\.migrations\.add\((\w+)\(\)\)")
    return set(pattern.findall(configure_text))


def collect_migration_files(root: Path) -> set[str]:
    """Collect migration class names from file stems under */Migrations/*.swift."""
    return {path.stem for path in root.rglob("Migrations/*.swift")}


def parse_allowlist(path: Path) -> set[str]:
    """Load allowlisted migration class names.

    Supports comments via `#` and blank lines.
    """
    if not path.exists():
        return set()

    names: set[str] = set()
    for raw in path.read_text().splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        names.add(line)
    return names


def build_report() -> Report:
    configure_text = CONFIGURE_FILE.read_text()
    registered = parse_registered_migrations(configure_text)
    files = collect_migration_files(MIGRATIONS_ROOT)
    allowlisted = parse_allowlist(ALLOWLIST_FILE)
    return Report(migration_files=files, registered=registered, allowlisted_unregistered=allowlisted)


# -----------------------------
# Entrypoint
# -----------------------------

def main() -> int:
    report = build_report()

    print("== Phase A Migration Parity Check ==")
    print(f"Migration files discovered: {len(report.migration_files)}")
    print(f"Migrations registered:      {len(report.registered)}")
    print(f"Allowlisted deferrals:     {len(report.allowlisted_unregistered)}")

    if report.orphan_files:
        print("\n[FAIL] Unclassified migration files (neither registered nor allowlisted):")
        for item in report.orphan_files:
            print(f"  - {item}")
    else:
        print("\n[PASS] All migration files are either registered or allowlisted.")

    if report.missing_files:
        print("\n[FAIL] Registered migrations without files:")
        for item in report.missing_files:
            print(f"  - {item}")
    else:
        print("\n[PASS] All registered migrations map to files.")

    if report.stale_allowlist_entries:
        print("\n[FAIL] Stale allowlist entries (remove from allowlist):")
        for item in report.stale_allowlist_entries:
            print(f"  - {item}")
    else:
        print("\n[PASS] Allowlist entries map to real files.")

    return 1 if (report.orphan_files or report.missing_files or report.stale_allowlist_entries) else 0


if __name__ == "__main__":
    sys.exit(main())
