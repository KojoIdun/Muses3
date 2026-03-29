#!/usr/bin/env python3
"""Phase A architecture fitness check: auth endpoint parity.

This check ensures the endpoint list in `BackendSchemaSpec.requiredAuthEndpoints`
stays aligned with server auth route registrations in `AuthController.boot(...)`.

Why this exists:
- iOS relies on a canonical contract artifact,
- server registers the executable route surface,
- mismatch means contract drift and broken integration risk.
"""

from __future__ import annotations

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
SPEC_FILE = ROOT / "ios-app/Muses3/Domain/Contracts/BackendSchemaSpec.swift"
AUTH_CONTROLLER = ROOT / "server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift"


def parse_required_endpoints(spec_text: str) -> set[str]:
    """Extract quoted endpoints from `requiredAuthEndpoints`.

    We intentionally keep parsing simple and explicit because this is a policy check,
    not a full Swift parser. The format is stable and owned by this repo.
    """
    block_match = re.search(r"requiredAuthEndpoints\s*:\s*Set<String>\s*=\s*\[(.*?)\]", spec_text, re.S)
    if not block_match:
        return set()

    block = block_match.group(1)
    entries = re.findall(r'"(POST\s+/auth/[^"]+)"', block)
    return set(entries)


def parse_server_auth_endpoints(controller_text: str) -> set[str]:
    """Extract `/auth/...` POST routes declared in `AuthController.boot`.

    Example handled:
      auth.post("signup", "start", use: signupStart)
    becomes:
      POST /auth/signup/start
    """
    endpoints: set[str] = set()
    pattern = re.compile(r"auth\.post\((.*?)\)")

    for call_args in pattern.findall(controller_text):
        # Capture all string path segments inside the post(...) call.
        segments = re.findall(r'"([a-zA-Z0-9\-]+)"', call_args)
        if not segments:
            continue
        path = "/auth/" + "/".join(segments)
        endpoints.add(f"POST {path}")

    return endpoints


def main() -> int:
    spec_text = SPEC_FILE.read_text()
    controller_text = AUTH_CONTROLLER.read_text()

    spec_endpoints = parse_required_endpoints(spec_text)
    server_endpoints = parse_server_auth_endpoints(controller_text)

    missing_in_server = sorted(spec_endpoints - server_endpoints)
    missing_in_spec = sorted(server_endpoints - spec_endpoints)

    print("== Phase A Auth Endpoint Parity Check ==")
    print(f"Spec endpoints:   {len(spec_endpoints)}")
    print(f"Server endpoints: {len(server_endpoints)}")

    if missing_in_server:
        print("\n[FAIL] Declared in spec but not on server:")
        for item in missing_in_server:
            print(f"  - {item}")
    else:
        print("\n[PASS] Every spec endpoint is present on server.")

    if missing_in_spec:
        print("\n[FAIL] Registered on server but missing in spec:")
        for item in missing_in_spec:
            print(f"  - {item}")
    else:
        print("\n[PASS] Every server endpoint is present in spec.")

    return 1 if (missing_in_server or missing_in_spec) else 0


if __name__ == "__main__":
    sys.exit(main())
