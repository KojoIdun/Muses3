#!/usr/bin/env python3
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCHEMA_PATH = ROOT / "observability/catalog/telemetry-catalog.schema.json"
IOS_GENERATED = ROOT / "ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/GeneratedObservabilityCatalog.swift"
SERVER_GENERATED = ROOT / "server/Sources/MusesServer/Core/LoggingTracking/Contracts/GeneratedTelemetryCatalog.swift"


def extract_array(file_text: str, declaration: str) -> list[str]:
    match = re.search(rf"{re.escape(declaration)}\s*=\s*\[(.*?)\n\s*\]", file_text, re.S)
    if not match:
        raise ValueError(f"Could not find declaration: {declaration}")
    return re.findall(r'"([^"]+)"', match.group(1))


def main() -> int:
    schema = json.loads(SCHEMA_PATH.read_text())
    schema_events = schema["event_names"]
    schema_errors = schema["error_codes"]

    ios_text = IOS_GENERATED.read_text()
    server_text = SERVER_GENERATED.read_text()

    ios_events = extract_array(ios_text, "public static let eventNames: [String]")
    ios_errors = extract_array(ios_text, "public static let errorCodes: [String]")
    server_events = extract_array(server_text, "static let eventNames: [String]")
    server_errors = extract_array(server_text, "static let errorCodes: [String]")

    failures: list[str] = []
    if ios_events != schema_events:
        failures.append("iOS generated eventNames do not match schema")
    if ios_errors != schema_errors:
        failures.append("iOS generated errorCodes do not match schema")
    if server_events != schema_events:
        failures.append("Server generated eventNames do not match schema")
    if server_errors != schema_errors:
        failures.append("Server generated errorCodes do not match schema")

    if failures:
        print("Catalog parity check FAILED:")
        for failure in failures:
            print(f"- {failure}")
        return 1

    print("Catalog parity check PASSED")
    print(f"event_names={len(schema_events)} error_codes={len(schema_errors)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
