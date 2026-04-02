#!/usr/bin/env python3
"""
Update one telemetry phase-closure status item safely.

Examples:
  python3 tools/observability/update_phase_closure_status.py \
    --item-id phase2.compatibility_parity_checks \
    --status done \
    --evidence "python3 tools/observability/check_catalog_parity.py (PASS)"
"""

from __future__ import annotations

import argparse
import datetime as dt
import pathlib
import sys

try:
    from phase_closure_contract import (
        ALLOWED_ITEM_STATUS,
        DEFAULT_STATUS_PATH,
        find_status_item,
        read_status_payload,
        recalculate_phase_statuses,
        write_status_payload,
    )
except ModuleNotFoundError:
    from tools.observability.phase_closure_contract import (
        ALLOWED_ITEM_STATUS,
        DEFAULT_STATUS_PATH,
        find_status_item,
        read_status_payload,
        recalculate_phase_statuses,
        write_status_payload,
    )


DEF_OWNER = "Platform Observability"


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Update telemetry phase-closure status item")
    parser.add_argument("--status-file", default=DEFAULT_STATUS_PATH, help="Path to phase status JSON")
    parser.add_argument("--item-id", required=True, help="Status item ID to update")
    parser.add_argument("--status", required=True, choices=sorted(ALLOWED_ITEM_STATUS), help="New item status")
    parser.add_argument("--evidence", action="append", default=[], help="Evidence string to append (repeatable)")
    parser.add_argument("--replace-evidence", action="store_true", help="Replace evidence list instead of appending")
    parser.add_argument("--owner", default=DEF_OWNER, help="Owner value for metadata")
    parser.add_argument("--dry-run", action="store_true", help="Show change without writing file")
    return parser.parse_args(argv)


def update_item(
    payload: dict,
    item_id: str,
    status: str,
    evidence: list[str],
    replace_evidence: bool,
) -> tuple[dict, dict]:
    found = find_status_item(payload, item_id)
    if found is None:
        raise SystemExit(f"ERROR: item id not found: {item_id}")

    phase, item = found
    item["status"] = status

    current_evidence = item.get("evidence", [])
    if not isinstance(current_evidence, list):
        current_evidence = []

    cleaned_new = [line.strip() for line in evidence if line.strip()]
    if replace_evidence:
        merged = cleaned_new
    else:
        merged = current_evidence + cleaned_new

    deduped: list[str] = []
    seen: set[str] = set()
    for entry in merged:
        if entry in seen:
            continue
        seen.add(entry)
        deduped.append(entry)

    item["evidence"] = deduped

    if status == "done" and not deduped:
        raise SystemExit("ERROR: done status requires at least one evidence entry")

    recalculate_phase_statuses(payload)
    return phase, item


def update_metadata(payload: dict, owner: str) -> None:
    metadata = payload.get("metadata")
    if not isinstance(metadata, dict):
        metadata = {}
        payload["metadata"] = metadata

    metadata["updated_at"] = dt.date.today().isoformat()
    metadata["owner"] = owner


def print_change(phase: dict, item: dict) -> None:
    phase_num = phase.get("phase")
    phase_status = phase.get("status")
    print("Update summary")
    print("--------------")
    print(f"Item:   {item.get('id')}")
    print(f"Status: {item.get('status')}")
    print(f"Phase:  {phase_num} ({phase_status})")
    print("Evidence:")
    for entry in item.get("evidence", []):
        print(f"- {entry}")


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)

    status_path = pathlib.Path(args.status_file).resolve()
    payload = read_status_payload(status_path)

    phase, item = update_item(
        payload=payload,
        item_id=args.item_id,
        status=args.status,
        evidence=args.evidence,
        replace_evidence=args.replace_evidence,
    )
    update_metadata(payload, owner=args.owner)

    print_change(phase, item)

    if args.dry_run:
        print("\nDRY RUN: no file changes written.")
        return 0

    write_status_payload(status_path, payload)
    print(f"\nWrote updates to {status_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
