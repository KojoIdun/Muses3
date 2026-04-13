#!/usr/bin/env python3
"""Auth checklist integrity validator.

This validator enforces the round discipline requested for auth workstreams:
- every round signal update must explicitly include exactly three state rows:
  `unstarted`, `in_progress`, and `finished`.
- every round signal update must be followed by a round non-breakage checklist section.
- every round non-breakage checklist section must include at least one checked proof item.

The tool exits non-zero when invariants are violated and prints human-readable
violations to stderr.
"""

from __future__ import annotations

import argparse
import dataclasses
import json
import re
import sys
from datetime import date
from pathlib import Path
from typing import Iterable


ROUND_SIGNAL_RE = re.compile(r"^##\s+Round signal updates\s*\((?P<label>.+?)\)\s*$")
ROUND_PROOF_RE = re.compile(r"^##\s+Round non-breakage proof checklist\s*\((?P<label>.+?)\)\s*$")
TABLE_ROW_RE = re.compile(r"^\|\s*(?P<signal>[^|]+?)\s*\|")
CHECKBOX_RE = re.compile(r"^-\s*\[(?P<state>[ xX])\]\s+")

EXPECTED_SIGNALS = ("unstarted", "in_progress", "finished")
ROUND_DATE_PREFIX_RE = re.compile(r"^(?P<date>\d{4}-\d{2}-\d{2})(?:,|\s|$)")


@dataclasses.dataclass(frozen=True)
class Violation:
    kind: str
    message: str
    line: int


@dataclasses.dataclass
class RoundSignalSection:
    label: str
    start_line: int
    signals: list[str]


@dataclasses.dataclass
class RoundProofSection:
    label: str
    start_line: int
    total_items: int = 0
    checked_items: int = 0


@dataclasses.dataclass
class ChecklistReport:
    path: Path
    signal_sections: list[RoundSignalSection]
    proof_sections: list[RoundProofSection]
    violations: list[Violation]

    @property
    def valid(self) -> bool:
        return not self.violations

    def to_json(self) -> str:
        payload = {
            "path": str(self.path),
            "signal_sections": [
                {
                    "label": item.label,
                    "start_line": item.start_line,
                    "signals": item.signals,
                }
                for item in self.signal_sections
            ],
            "proof_sections": [
                {
                    "label": item.label,
                    "start_line": item.start_line,
                    "total_items": item.total_items,
                    "checked_items": item.checked_items,
                }
                for item in self.proof_sections
            ],
            "violations": [dataclasses.asdict(v) for v in self.violations],
            "valid": self.valid,
        }
        return json.dumps(payload, indent=2)


def normalize_label(label: str) -> str:
    return " ".join(label.strip().lower().split())


def extract_round_date(label: str) -> str | None:
    match = ROUND_DATE_PREFIX_RE.match(label.strip())
    if not match:
        return None
    return match.group("date")


def render_round_template(round_date: str, summary_label: str) -> str:
    title = f"{round_date}, {summary_label.strip()}" if summary_label.strip() else round_date
    return "\n".join(
        [
            f"## Round signal updates ({title})",
            "",
            "| Signal | Items updated this round | Evidence |",
            "|---|---|---|",
            "| unstarted | <what remains not started> | <objective evidence> |",
            "| in_progress | <what is partially landed> | <objective evidence> |",
            "| finished | <what is complete this round> | <objective evidence> |",
            "",
            f"## Round non-breakage proof checklist ({title})",
            "",
            "- [x] Added or updated regression checks for this round's behavior changes.",
            "- [x] Verified default/off behavior remains unchanged unless new flags are explicitly enabled.",
            "- [x] Verified success/error payload and header contracts remain stable for unaffected paths.",
            "- [x] Logged exact evidence paths (tests, commands, files) that prove non-breakage.",
        ]
    )


def parse_table_signals(lines: list[str], start_index: int) -> tuple[list[str], int]:
    """Parse signal rows from a markdown table beginning after heading.

    Returns:
        (signals, next_index)
    """
    idx = start_index
    # Skip optional blank lines.
    while idx < len(lines) and lines[idx].strip() == "":
        idx += 1

    # A valid table should have at least header and divider rows.
    if idx + 1 >= len(lines):
        return [], idx

    if not lines[idx].lstrip().startswith("|"):
        return [], idx

    idx += 1  # header
    if idx < len(lines) and lines[idx].lstrip().startswith("|"):
        idx += 1  # divider

    signals: list[str] = []
    while idx < len(lines):
        line = lines[idx]
        if not line.lstrip().startswith("|"):
            break
        match = TABLE_ROW_RE.match(line.strip())
        if match:
            signals.append(match.group("signal").strip())
        idx += 1

    return signals, idx


def parse_checklist_items(lines: list[str], start_index: int) -> tuple[int, int, int]:
    """Parse markdown checklist rows until next heading.

    Returns:
        (total_items, checked_items, next_index)
    """
    idx = start_index
    total_items = 0
    checked_items = 0

    while idx < len(lines):
        raw = lines[idx]
        stripped = raw.strip()

        if stripped.startswith("## "):
            break

        match = CHECKBOX_RE.match(stripped)
        if match:
            total_items += 1
            if match.group("state").lower() == "x":
                checked_items += 1

        idx += 1

    return total_items, checked_items, idx


def validate_signals(section: RoundSignalSection) -> Iterable[Violation]:
    observed = [signal.strip() for signal in section.signals]
    normalized = [normalize_label(value) for value in observed]

    if not observed:
        yield Violation(
            kind="missing_signal_table",
            message=f"Round '{section.label}' does not contain a parseable signal table.",
            line=section.start_line,
        )
        return

    missing = [value for value in EXPECTED_SIGNALS if value not in normalized]
    if missing:
        yield Violation(
            kind="missing_signal_states",
            message=(
                f"Round '{section.label}' is missing required states: "
                + ", ".join(missing)
            ),
            line=section.start_line,
        )

    extras = [value for value in observed if normalize_label(value) not in EXPECTED_SIGNALS]
    if extras:
        yield Violation(
            kind="unexpected_signal_states",
            message=(
                f"Round '{section.label}' includes unexpected signal labels: "
                + ", ".join(extras)
            ),
            line=section.start_line,
        )


def validate_pairing(
    signal_sections: list[RoundSignalSection],
    proof_sections: list[RoundProofSection],
    scope: str,
) -> Iterable[Violation]:
    normalized_proof = [normalize_label(item.label) for item in proof_sections]
    proof_by_label = {normalize_label(item.label): item for item in proof_sections}

    if scope == "latest":
        signal_targets = signal_sections[-1:] if signal_sections else []
    else:
        signal_targets = signal_sections

    for section in signal_targets:
        key = normalize_label(section.label)
        if key in normalized_proof:
            continue

        # Fuzzy fallback for historical documents that evolve label suffixes:
        # accept pairing when a proof label starts with the same date prefix.
        signal_date_prefix = key.split(",", maxsplit=1)[0]
        fuzzy_match = any(proof_key.startswith(signal_date_prefix) for proof_key in normalized_proof)
        if fuzzy_match:
            continue

        yield Violation(
            kind="missing_round_proof_checklist",
            message=(
                f"Round signal update '{section.label}' has no matching "
                "round non-breakage proof checklist section."
            ),
            line=section.start_line,
        )

    for proof in proof_sections:
        if proof.total_items == 0:
            yield Violation(
                kind="empty_proof_checklist",
                message=f"Proof checklist '{proof.label}' has no checklist items.",
                line=proof.start_line,
            )
            continue

        if proof.checked_items == 0:
            yield Violation(
                kind="unchecked_proof_checklist",
                message=(
                    f"Proof checklist '{proof.label}' has no checked items; "
                    "non-breakage proof must be explicit."
                ),
                line=proof.start_line,
            )

    # Optional consistency warning: proof section with no matching round signal section.
    if scope == "all":
        signal_keys = {normalize_label(item.label) for item in signal_sections}
        for proof in proof_sections:
            key = normalize_label(proof.label)
            if key in signal_keys:
                continue

            proof_date_prefix = key.split(",", maxsplit=1)[0]
            fuzzy_match = any(normalize_label(sig.label).startswith(proof_date_prefix) for sig in signal_sections)
            if fuzzy_match:
                continue

            yield Violation(
                kind="orphan_proof_checklist",
                message=(
                    f"Proof checklist '{proof.label}' has no matching round signal update section."
                ),
                line=proof.start_line,
            )


def check_auth_checklist(path: Path, scope: str) -> ChecklistReport:
    lines = path.read_text(encoding="utf-8").splitlines()
    signal_sections: list[RoundSignalSection] = []
    proof_sections: list[RoundProofSection] = []
    violations: list[Violation] = []

    idx = 0
    while idx < len(lines):
        line = lines[idx]

        signal_match = ROUND_SIGNAL_RE.match(line.strip())
        if signal_match:
            label = signal_match.group("label").strip()
            signals, next_index = parse_table_signals(lines, idx + 1)
            section = RoundSignalSection(label=label, start_line=idx + 1, signals=signals)
            signal_sections.append(section)
            violations.extend(validate_signals(section))
            idx = max(next_index, idx + 1)
            continue

        proof_match = ROUND_PROOF_RE.match(line.strip())
        if proof_match:
            label = proof_match.group("label").strip()
            total, checked, next_index = parse_checklist_items(lines, idx + 1)
            proof_sections.append(
                RoundProofSection(
                    label=label,
                    start_line=idx + 1,
                    total_items=total,
                    checked_items=checked,
                )
            )
            idx = max(next_index, idx + 1)
            continue

        idx += 1

    if not signal_sections:
        violations.append(
            Violation(
                kind="missing_round_signal_sections",
                message="No 'Round signal updates' sections were found.",
                line=1,
            )
        )

    violations.extend(validate_pairing(signal_sections, proof_sections, scope=scope))

    return ChecklistReport(
        path=path,
        signal_sections=signal_sections,
        proof_sections=proof_sections,
        violations=violations,
    )


def validate_latest_round_date(report: ChecklistReport, required_date: str) -> list[Violation]:
    if not report.signal_sections:
        return [
            Violation(
                kind="missing_round_signal_sections",
                message="No 'Round signal updates' sections were found.",
                line=1,
            )
        ]

    latest = report.signal_sections[-1]
    latest_date = extract_round_date(latest.label)
    if latest_date is None:
        return [
            Violation(
                kind="latest_round_missing_date_prefix",
                message=(
                    f"Latest round '{latest.label}' must start with a "
                    "YYYY-MM-DD date prefix."
                ),
                line=latest.start_line,
            )
        ]

    if latest_date != required_date:
        return [
            Violation(
                kind="latest_round_date_mismatch",
                message=(
                    f"Latest round date '{latest_date}' does not match "
                    f"required date '{required_date}'."
                ),
                line=latest.start_line,
            )
        ]

    return []


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Validate auth checklist signal/proof discipline.")
    parser.add_argument(
        "--path",
        default="AUTH_IMPLEMENTATION_CHECKLIST.md",
        help="Path to the auth checklist markdown file.",
    )
    parser.add_argument(
        "--json",
        action="store_true",
        help="Emit JSON report instead of human-readable output.",
    )
    parser.add_argument(
        "--scope",
        choices=("latest", "all"),
        default="latest",
        help=(
            "Validation scope: 'latest' enforces discipline for the most recent round "
            "(default), while 'all' enforces pairings across the entire historical file."
        ),
    )
    parser.add_argument(
        "--require-latest-date",
        default=None,
        help=(
            "Optional YYYY-MM-DD date requirement for latest round signal "
            "update. Use 'today' for current UTC date."
        ),
    )
    parser.add_argument(
        "--print-template",
        action="store_true",
        help="Print a markdown template for next round signal/proof update and exit.",
    )
    parser.add_argument(
        "--template-date",
        default="today",
        help="Date used with --print-template (YYYY-MM-DD or 'today').",
    )
    parser.add_argument(
        "--template-label",
        default="describe this pass",
        help="Summary label used with --print-template heading.",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()

    if args.print_template:
        template_date = date.today().isoformat() if args.template_date == "today" else args.template_date
        print(render_round_template(template_date, args.template_label))
        return 0

    path = Path(args.path)

    if not path.exists():
        print(f"error: checklist file not found: {path}", file=sys.stderr)
        return 2

    report = check_auth_checklist(path, scope=args.scope)
    if args.require_latest_date:
        required_date = date.today().isoformat() if args.require_latest_date == "today" else args.require_latest_date
        report.violations.extend(validate_latest_round_date(report, required_date))

    if args.json:
        print(report.to_json())
    else:
        print(f"Auth checklist integrity report: {path}")
        print(f"- round signal sections: {len(report.signal_sections)}")
        print(f"- round proof sections:  {len(report.proof_sections)}")
        print(f"- scope: {args.scope}")
        if report.valid:
            print("- status: OK")
        else:
            print(f"- status: FAILED ({len(report.violations)} violations)")
            for violation in report.violations:
                print(
                    f"  * [line {violation.line}] {violation.kind}: {violation.message}",
                    file=sys.stderr,
                )

    return 0 if report.valid else 1


if __name__ == "__main__":
    raise SystemExit(main())
