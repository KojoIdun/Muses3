#!/usr/bin/env python3
"""
check_phase_closure_status.py

Purpose
-------
Provide an executable, audit-focused closure check for telemetry phases 2-5.

Inputs
------
1) The human plan/checklist doc:
   docs/telemetry-scalability-extendability-audit.md
2) A machine-readable status file:
   observability/catalog/telemetry-phase-closure-status.json

Behavior
--------
- Verifies the status file structure is valid and complete for phases 2-5.
- Verifies every checklist bullet from the audit closure section has a mapped item.
- Reports open/in-progress/done counts per phase.
- By default, exits non-zero only on structural drift/errors.
- With --require-closed, exits non-zero unless all checklist items are done.
"""

from __future__ import annotations

import argparse
import json
import pathlib
import re
import sys
from dataclasses import dataclass
from typing import Iterable

DEFAULT_AUDIT_PATH = "docs/telemetry-scalability-extendability-audit.md"
DEFAULT_STATUS_PATH = "observability/catalog/telemetry-phase-closure-status.json"

PHASES = (2, 3, 4, 5)
PHASE_HEADER_RE = re.compile(r"^###\s+Phase\s+([2-5])\s+closure gate\s*$")
BULLET_RE = re.compile(r"^-\s+(.*\S)\s*$")

ALLOWED_ITEM_STATUS = {"open", "in_progress", "done"}
ALLOWED_PHASE_STATUS = {"not_started", "in_progress", "done"}


@dataclass(frozen=True)
class ChecklistGate:
    phase: int
    description: str


@dataclass(frozen=True)
class PhaseStatusItem:
    phase: int
    item_id: str
    description: str
    status: str


@dataclass(frozen=True)
class ValidationResult:
    checklist_items: tuple[ChecklistGate, ...]
    status_items: tuple[PhaseStatusItem, ...]
    unmapped_checklist: tuple[ChecklistGate, ...]
    orphan_status_items: tuple[PhaseStatusItem, ...]
    invalid_status_items: tuple[PhaseStatusItem, ...]

    @property
    def done_count(self) -> int:
        return sum(1 for item in self.status_items if item.status == "done")

    @property
    def total_count(self) -> int:
        return len(self.status_items)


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


def read_text(path: pathlib.Path) -> str:
    if not path.exists():
        raise SystemExit(f"ERROR: file not found: {path}")
    return path.read_text(encoding="utf-8")


def parse_checklist_gates(audit_text: str) -> list[ChecklistGate]:
    lines = audit_text.splitlines()
    current_phase: int | None = None
    gates: list[ChecklistGate] = []

    for raw in lines:
        line = raw.strip()
        header_match = PHASE_HEADER_RE.match(line)
        if header_match:
            current_phase = int(header_match.group(1))
            continue

        if current_phase is None:
            continue

        bullet_match = BULLET_RE.match(line)
        if bullet_match:
            gates.append(ChecklistGate(phase=current_phase, description=bullet_match.group(1)))

        if line.startswith("### ") and PHASE_HEADER_RE.match(line) is None:
            current_phase = None

    if not gates:
        raise SystemExit("ERROR: no phase closure checklist bullets parsed from audit file")

    return gates


def load_status_items(status_text: str) -> tuple[list[PhaseStatusItem], list[PhaseStatusItem], list[str]]:
    try:
        payload = json.loads(status_text)
    except json.JSONDecodeError as exc:
        raise SystemExit(f"ERROR: invalid JSON in status file: {exc}") from exc

    top_errors: list[str] = []
    raw_phases = payload.get("phases")
    if not isinstance(raw_phases, list):
        raise SystemExit("ERROR: status file must contain a 'phases' array")

    parsed: list[PhaseStatusItem] = []
    invalid: list[PhaseStatusItem] = []

    for phase_entry in raw_phases:
        if not isinstance(phase_entry, dict):
            top_errors.append("phase entry is not an object")
            continue

        phase_num = phase_entry.get("phase")
        phase_status = phase_entry.get("status")
        if phase_num not in PHASES:
            top_errors.append(f"unexpected phase value: {phase_num!r}")
            continue
        if phase_status not in ALLOWED_PHASE_STATUS:
            top_errors.append(f"invalid phase status for phase {phase_num}: {phase_status!r}")

        items = phase_entry.get("items")
        if not isinstance(items, list):
            top_errors.append(f"phase {phase_num} missing 'items' array")
            continue

        for raw_item in items:
            if not isinstance(raw_item, dict):
                top_errors.append(f"phase {phase_num} contains non-object item")
                continue

            item = PhaseStatusItem(
                phase=phase_num,
                item_id=str(raw_item.get("id", "")).strip(),
                description=str(raw_item.get("description", "")).strip(),
                status=str(raw_item.get("status", "")).strip(),
            )
            parsed.append(item)
            if (
                not item.item_id
                or not item.description
                or item.status not in ALLOWED_ITEM_STATUS
            ):
                invalid.append(item)

    return parsed, invalid, top_errors


def normalize_text(value: str) -> str:
    return " ".join(value.split()).strip().lower()


def validate_mapping(
    checklist_items: Iterable[ChecklistGate],
    status_items: Iterable[PhaseStatusItem],
) -> ValidationResult:
    checklist = tuple(checklist_items)
    status = tuple(status_items)

    checklist_keyed = {(item.phase, normalize_text(item.description)): item for item in checklist}
    status_keyed = {(item.phase, normalize_text(item.description)): item for item in status}

    unmapped = tuple(item for key, item in checklist_keyed.items() if key not in status_keyed)
    orphan = tuple(item for key, item in status_keyed.items() if key not in checklist_keyed)
    invalid = tuple(item for item in status if item.status not in ALLOWED_ITEM_STATUS or not item.item_id)

    return ValidationResult(
        checklist_items=checklist,
        status_items=status,
        unmapped_checklist=unmapped,
        orphan_status_items=orphan,
        invalid_status_items=invalid,
    )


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


def determine_exit_code(
    result: ValidationResult,
    require_closed: bool,
    structural_errors: list[str],
) -> int:
    if structural_errors:
        return 1
    if result.unmapped_checklist or result.orphan_status_items or result.invalid_status_items:
        return 1
    if require_closed and result.done_count != result.total_count:
        return 1
    return 0


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)

    repo_root = pathlib.Path(".").resolve()
    audit_path = (repo_root / args.audit).resolve()
    status_path = (repo_root / args.status).resolve()

    audit_text = read_text(audit_path)
    status_text = read_text(status_path)

    checklist = parse_checklist_gates(audit_text)
    status_items, invalid_from_load, load_errors = load_status_items(status_text)

    result = validate_mapping(checklist, status_items)
    merged_result = ValidationResult(
        checklist_items=result.checklist_items,
        status_items=result.status_items,
        unmapped_checklist=result.unmapped_checklist,
        orphan_status_items=result.orphan_status_items,
        invalid_status_items=tuple(list(result.invalid_status_items) + invalid_from_load),
    )

    print_report(merged_result)

    if load_errors:
        print("\nStatus payload errors")
        print("---------------------")
        for err in load_errors:
            print(f"- {err}")

    exit_code = determine_exit_code(merged_result, args.require_closed, load_errors)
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
