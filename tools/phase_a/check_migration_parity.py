#!/usr/bin/env python3
"""Phase A architecture fitness check: migration parity.

Fails if migration files exist in the repo that are not registered in
`server/Sources/MusesServer/Bootstrap/configure.swift`.
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
CONFIGURE_FILE = ROOT / "server/Sources/MusesServer/Bootstrap/configure.swift"
MIGRATIONS_ROOT = ROOT / "server/Sources/MusesServer"


@dataclass(frozen=True)
class Report:
    migration_files: set[str]
    registered: set[str]

    @property
    def orphan_files(self) -> list[str]:
        return sorted(self.migration_files - self.registered)

    @property
    def missing_files(self) -> list[str]:
        return sorted(self.registered - self.migration_files)


def parse_registered_migrations(configure_text: str) -> set[str]:
    pattern = re.compile(r"app\.migrations\.add\((\w+)\(\)\)")
    return set(pattern.findall(configure_text))


def collect_migration_files(root: Path) -> set[str]:
    names: set[str] = set()
    for path in root.rglob("Migrations/*.swift"):
        names.add(path.stem)
    return names


def build_report() -> Report:
    configure_text = CONFIGURE_FILE.read_text()
    registered = parse_registered_migrations(configure_text)
    files = collect_migration_files(MIGRATIONS_ROOT)
    return Report(migration_files=files, registered=registered)


def main() -> int:
    report = build_report()

    print("== Phase A Migration Parity Check ==")
    print(f"Migration files discovered: {len(report.migration_files)}")
    print(f"Migrations registered:      {len(report.registered)}")

    if report.orphan_files:
        print("\n[FAIL] Unregistered migration files found:")
        for item in report.orphan_files:
            print(f"  - {item}")
    else:
        print("\n[PASS] No unregistered migration files.")

    if report.missing_files:
        print("\n[FAIL] Registered migrations without files:")
        for item in report.missing_files:
            print(f"  - {item}")
    else:
        print("\n[PASS] All registered migrations map to files.")

    return 1 if (report.orphan_files or report.missing_files) else 0


if __name__ == "__main__":
    sys.exit(main())
