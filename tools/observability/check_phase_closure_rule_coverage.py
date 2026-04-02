#!/usr/bin/env python3
"""Verify every phase closure item has executable evidence rules."""

from __future__ import annotations

import argparse
import pathlib
import sys

try:
    from phase_closure_contract import DEFAULT_STATUS_PATH, iter_status_items, read_status_payload
    from phase_closure_rules import commands_by_id, rules_by_item_id
except ModuleNotFoundError:
    from tools.observability.phase_closure_contract import DEFAULT_STATUS_PATH, iter_status_items, read_status_payload
    from tools.observability.phase_closure_rules import commands_by_id, rules_by_item_id


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Check phase closure evidence rule coverage")
    parser.add_argument("--status-file", default=DEFAULT_STATUS_PATH, help="Path to phase status JSON")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    payload = read_status_payload(pathlib.Path(args.status_file).resolve())

    status_item_ids = {
        str(item.get("id", "")).strip()
        for _, item in iter_status_items(payload)
        if str(item.get("id", "")).strip()
    }
    rule_map = rules_by_item_id()
    command_map = commands_by_id()

    errors: list[str] = []

    missing_rules = sorted(status_item_ids - set(rule_map))
    stale_rules = sorted(set(rule_map) - status_item_ids)

    for item_id in missing_rules:
        errors.append(f"missing evidence rule for status item: {item_id}")

    for item_id in stale_rules:
        errors.append(f"stale evidence rule for unknown status item: {item_id}")

    for item_id, rule in sorted(rule_map.items()):
        if not rule.command_ids:
            errors.append(f"evidence rule for {item_id} has no command_ids")
            continue
        for command_id in rule.command_ids:
            if command_id not in command_map:
                errors.append(
                    f"evidence rule for {item_id} references unknown command id: {command_id}"
                )

    if errors:
        print("Phase closure rule coverage FAILED")
        for error in errors:
            print(f"- {error}")
        return 1

    print("Phase closure rule coverage PASSED")
    print(f"- status items: {len(status_item_ids)}")
    print(f"- evidence rules: {len(rule_map)}")
    print(f"- evidence commands: {len(command_map)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
