#!/usr/bin/env python3
"""
Executable telemetry phase-closure validator.

Validates:
- status schema correctness,
- checklist/status mapping coherence,
- optional strict closure requirement.
"""

from __future__ import annotations

import argparse
import pathlib
import sys

try:
    from phase_closure_contract import (
        DEFAULT_AUDIT_PATH,
        DEFAULT_STATUS_PATH,
        PHASES,
        ValidationResult,
        build_validation_result,
        determine_exit_code,
        read_text,
    )
except ModuleNotFoundError:
    from tools.observability.phase_closure_contract import (
        DEFAULT_AUDIT_PATH,
        DEFAULT_STATUS_PATH,
        PHASES,
        ValidationResult,
        build_validation_result,
        determine_exit_code,
        read_text,
    )


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Validate telemetry phase closure status contract against audit checklist."
    )
    parser.add_argument("--audit", default=DEFAULT_AUDIT_PATH, help="Path to telemetry audit markdown")
    parser.add_argument("--status", default=DEFAULT_STATUS_PATH, help="Path to telemetry phase status JSON")
    parser.add_argument(
        "--require-closed",
        action="store_true",
        help="Fail unless every checklist item is marked done",
    )
    return parser.parse_args(argv)


def print_report(result: ValidationResult) -> None:
    print("\nTelemetry phase closure status summary")
    print("-----------------------------------")
    print(f"Checklist items parsed: {len(result.checklist_items)}")
    print(f"Status items loaded:    {len(result.status_items)}")
    print(f"Done items:             {result.done_count}")
    print(f"Open items:             {result.total_count - result.done_count}")

    for phase in PHASES:
        phase_items = [item for item in result.status_items if item.phase == phase]
        done = sum(1 for item in phase_items if item.status == "done")
        total = len(phase_items)
        print(f"Phase {phase}: {done}/{total} done")

    if result.unmapped_checklist:
        print("\nUnmapped checklist items")
        print("------------------------")
        for item in result.unmapped_checklist:
            print(f"- Phase {item.phase}: {item.description}")

    if result.orphan_status_items:
        print("\nOrphan status items (not found in audit checklist)")
        print("--------------------------------------------------")
        for item in result.orphan_status_items:
            print(f"- Phase {item.phase} ({item.item_id}): {item.description}")

    if result.invalid_status_items:
        print("\nInvalid status items")
        print("--------------------")
        for item in result.invalid_status_items:
            print(f"- Phase {item.phase} ({item.item_id}): status={item.status!r}")


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)

    repo_root = pathlib.Path(".").resolve()
    audit_path = (repo_root / args.audit).resolve()
    status_path = (repo_root / args.status).resolve()

    audit_text = read_text(audit_path)
    status_text = read_text(status_path)

    result, load_errors = build_validation_result(audit_text=audit_text, status_text=status_text)
    print_report(result)

    if load_errors:
        print("\nStatus payload errors")
        print("---------------------")
        for err in load_errors:
            print(f"- {err}")

    exit_code = determine_exit_code(result, args.require_closed, load_errors)
    if exit_code == 0:
        if args.require_closed:
            print("\nPASS: all phase closure items are mapped and marked done.")
        else:
            print("\nPASS: status contract is structurally valid and mapped to the audit checklist.")
    else:
        if args.require_closed:
            print("\nFAIL: phase closure contract invalid or contains non-done items.")
        else:
            print("\nFAIL: phase closure status contract is invalid or out of sync.")
    return exit_code


if __name__ == "__main__":
    sys.exit(main())
