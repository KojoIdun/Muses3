#!/usr/bin/env python3
"""
Render telemetry phase closure status JSON into markdown report.
"""

from __future__ import annotations

import argparse
import pathlib
import sys
from typing import Iterable

try:
    from phase_closure_contract import DEFAULT_STATUS_PATH, read_status_payload
except ModuleNotFoundError:
    from tools.observability.phase_closure_contract import DEFAULT_STATUS_PATH, read_status_payload

DEFAULT_OUTPUT_PATH = "docs/telemetry-phase-closure-report.md"


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Render telemetry phase closure report markdown")
    parser.add_argument("--status-file", default=DEFAULT_STATUS_PATH, help="Path to phase status JSON")
    parser.add_argument("--output", default=DEFAULT_OUTPUT_PATH, help="Output markdown file path")
    parser.add_argument("--stdout", action="store_true", help="Print markdown to stdout instead of writing")
    return parser.parse_args(argv)


def phase_emoji(status: str) -> str:
    return {
        "done": "✅",
        "in_progress": "🟡",
        "not_started": "⚪",
    }.get(status, "❓")


def item_checkbox(status: str) -> str:
    return "[x]" if status == "done" else "[ ]"


def iter_phases(payload: dict) -> Iterable[dict]:
    phases = payload.get("phases", [])
    if not isinstance(phases, list):
        raise SystemExit("ERROR: status payload missing phases list")
    for phase in phases:
        if not isinstance(phase, dict):
            raise SystemExit("ERROR: status payload has non-object phase")
        yield phase


def render(payload: dict) -> str:
    metadata = payload.get("metadata", {}) if isinstance(payload.get("metadata"), dict) else {}
    updated_at = metadata.get("updated_at", "unknown")
    owner = metadata.get("owner", "unknown")

    lines: list[str] = []
    lines.append("# Telemetry phase closure report")
    lines.append("")
    lines.append(f"Generated from: `observability/catalog/telemetry-phase-closure-status.json`")
    lines.append(f"Updated at: {updated_at}")
    lines.append(f"Owner: {owner}")
    lines.append("")

    for phase in iter_phases(payload):
        phase_num = phase.get("phase", "?")
        title = phase.get("title", "Untitled phase")
        status = str(phase.get("status", "unknown"))
        items = phase.get("items", []) if isinstance(phase.get("items"), list) else []

        done = sum(1 for item in items if isinstance(item, dict) and item.get("status") == "done")
        total = len(items)

        lines.append(f"## {phase_emoji(status)} Phase {phase_num} — {title}")
        lines.append(f"Status: **{status}** ({done}/{total} items done)")
        lines.append("")

        for item in items:
            if not isinstance(item, dict):
                continue
            item_id = item.get("id", "unknown")
            description = item.get("description", "(missing description)")
            item_status = item.get("status", "unknown")
            lines.append(f"- {item_checkbox(item_status)} `{item_id}` — {description}")

            evidence = item.get("evidence", []) if isinstance(item.get("evidence"), list) else []
            for entry in evidence:
                lines.append(f"  - evidence: {entry}")
        lines.append("")

    return "\n".join(lines).rstrip() + "\n"


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    status_path = pathlib.Path(args.status_file).resolve()
    payload = read_status_payload(status_path)

    markdown = render(payload)
    if args.stdout:
        print(markdown, end="")
        return 0

    output_path = pathlib.Path(args.output).resolve()
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(markdown, encoding="utf-8")
    print(f"Wrote report to {output_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
