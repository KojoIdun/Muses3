#!/usr/bin/env python3
"""Phase A architecture fitness check: backend contract authority presence.

Validates that `BackendSchemaSpec.swift` is populated with key guardrail fields.
"""

from __future__ import annotations

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
SPEC_FILE = ROOT / "ios-app/Muses3/Domain/Contracts/BackendSchemaSpec.swift"


def main() -> int:
    text = SPEC_FILE.read_text()

    checks = {
        "schemaVersion": bool(re.search(r"schemaVersion\s*=\s*\".+\"", text)),
        "requiredAuthEndpoints": "requiredAuthEndpoints" in text,
        "expectedRouteGroups": "expectedRouteGroups" in text,
        "auth login endpoint": "POST /auth/login" in text,
        "auth signup start endpoint": "POST /auth/signup/start" in text,
    }

    print("== Phase A Contract Authority Check ==")
    failed = []
    for name, passed in checks.items():
        status = "PASS" if passed else "FAIL"
        print(f"[{status}] {name}")
        if not passed:
            failed.append(name)

    if failed:
        print("\nContract authority check failed; missing required fields.")
        return 1

    print("\nContract authority check passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
