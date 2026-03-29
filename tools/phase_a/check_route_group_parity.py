#!/usr/bin/env python3
"""Phase A architecture fitness check: route group parity.

Compares:
- `BackendSchemaSpec.expectedRouteGroups` (client contract expectation)
- controllers registered in `server/.../Bootstrap/routes.swift`.

Current mapping convention:
- `AuthController`      -> `auth`
- `TelemetryController` -> `telemetry`

This script keeps mapping rule simple: `<Name>Controller` -> lowercase `<name>`.
"""

from __future__ import annotations

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
SPEC_FILE = ROOT / "ios-app/Muses3/Domain/Contracts/BackendSchemaSpec.swift"
ROUTES_FILE = ROOT / "server/Sources/MusesServer/Bootstrap/routes.swift"


def parse_expected_route_groups(spec_text: str) -> set[str]:
    block_match = re.search(r"expectedRouteGroups\s*:\s*Set<String>\s*=\s*\[(.*?)\]", spec_text, re.S)
    if not block_match:
        return set()
    return set(re.findall(r'"([a-zA-Z0-9\-]+)"', block_match.group(1)))


def parse_registered_route_groups(routes_text: str) -> set[str]:
    controllers = re.findall(r"register\(collection:\s*(\w+)Controller\(\)\)", routes_text)
    # Convert controller class stem to expected route group naming.
    return {name.lower() for name in controllers}


def main() -> int:
    spec_text = SPEC_FILE.read_text()
    routes_text = ROUTES_FILE.read_text()

    expected = parse_expected_route_groups(spec_text)
    registered = parse_registered_route_groups(routes_text)

    missing_in_server = sorted(expected - registered)
    missing_in_spec = sorted(registered - expected)

    print("== Phase A Route Group Parity Check ==")
    print(f"Expected groups:  {sorted(expected)}")
    print(f"Registered groups:{sorted(registered)}")

    if missing_in_server:
        print("\n[FAIL] Expected by spec but not registered by server:")
        for item in missing_in_server:
            print(f"  - {item}")
    else:
        print("\n[PASS] All expected groups are registered.")

    if missing_in_spec:
        print("\n[FAIL] Registered by server but missing from spec:")
        for item in missing_in_spec:
            print(f"  - {item}")
    else:
        print("\n[PASS] All registered groups are declared in spec.")

    return 1 if (missing_in_server or missing_in_spec) else 0


if __name__ == "__main__":
    sys.exit(main())
