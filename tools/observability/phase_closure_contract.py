from __future__ import annotations

import json
import pathlib
import re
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

    @property
    def key(self) -> str:
        return checklist_key(self.phase, self.description)


@dataclass(frozen=True)
class PhaseStatusItem:
    phase: int
    item_id: str
    description: str
    status: str
    checklist_key_override: str | None = None

    @property
    def key(self) -> str:
        if self.checklist_key_override:
            return self.checklist_key_override
        return checklist_key(self.phase, self.description)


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


def read_text(path: pathlib.Path) -> str:
    if not path.exists():
        raise SystemExit(f"ERROR: file not found: {path}")
    return path.read_text(encoding="utf-8")


def strip_markdown_code_ticks(value: str) -> str:
    return value.replace("`", "")


def collapse_whitespace(value: str) -> str:
    return " ".join(value.split()).strip()


def normalize_punctuation(value: str) -> str:
    normalized = value
    normalized = normalized.replace("“", '"').replace("”", '"')
    normalized = normalized.replace("’", "'")
    normalized = normalized.replace("–", "-").replace("—", "-")
    normalized = normalized.replace("…", "...")
    return normalized


def normalize_description(value: str) -> str:
    normalized = normalize_punctuation(strip_markdown_code_ticks(value))
    normalized = collapse_whitespace(normalized).lower()
    return normalized


def checklist_key(phase: int, description: str) -> str:
    return f"phase{phase}:{normalize_description(description)}"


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
                checklist_key_override=(
                    str(raw_item.get("checklist_key", "")).strip() or None
                ),
            )
            parsed.append(item)
            if (
                not item.item_id
                or not item.description
                or item.status not in ALLOWED_ITEM_STATUS
            ):
                invalid.append(item)

    return parsed, invalid, top_errors


def validate_mapping(
    checklist_items: Iterable[ChecklistGate],
    status_items: Iterable[PhaseStatusItem],
) -> ValidationResult:
    checklist = tuple(checklist_items)
    status = tuple(status_items)

    checklist_keyed = {item.key: item for item in checklist}
    status_keyed = {item.key: item for item in status}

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


def build_validation_result(audit_text: str, status_text: str) -> tuple[ValidationResult, list[str]]:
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
    return merged_result, load_errors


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


def read_status_payload(path: pathlib.Path) -> dict:
    raw = read_text(path)
    try:
        payload = json.loads(raw)
    except json.JSONDecodeError as exc:
        raise SystemExit(f"ERROR: invalid JSON in status file: {exc}") from exc
    if not isinstance(payload, dict):
        raise SystemExit("ERROR: status file root must be a JSON object")
    return payload


def write_status_payload(path: pathlib.Path, payload: dict) -> None:
    path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")


def iter_status_items(payload: dict) -> Iterable[tuple[dict, dict]]:
    phases = payload.get("phases")
    if not isinstance(phases, list):
        raise SystemExit("ERROR: status file must contain a 'phases' array")

    for phase in phases:
        if not isinstance(phase, dict):
            raise SystemExit("ERROR: each phase entry must be an object")
        items = phase.get("items")
        if not isinstance(items, list):
            raise SystemExit("ERROR: each phase entry must contain an 'items' array")
        for item in items:
            if not isinstance(item, dict):
                raise SystemExit("ERROR: each item entry must be an object")
            yield phase, item


def find_status_item(payload: dict, item_id: str) -> tuple[dict, dict] | None:
    for phase, item in iter_status_items(payload):
        if str(item.get("id", "")).strip() == item_id:
            return phase, item
    return None


def recalculate_phase_statuses(payload: dict) -> None:
    phases = payload.get("phases")
    if not isinstance(phases, list):
        raise SystemExit("ERROR: status file must contain a 'phases' array")

    for phase in phases:
        items = phase.get("items")
        if not isinstance(items, list):
            raise SystemExit("ERROR: each phase entry must contain an 'items' array")
        statuses = [str(item.get("status", "")).strip() for item in items if isinstance(item, dict)]

        if not statuses:
            phase["status"] = "not_started"
            continue

        if all(status == "done" for status in statuses):
            phase["status"] = "done"
        elif any(status == "in_progress" for status in statuses) or any(status == "done" for status in statuses):
            phase["status"] = "in_progress"
        else:
            phase["status"] = "not_started"
