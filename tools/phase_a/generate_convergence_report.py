#!/usr/bin/env python3
"""Generate a consolidated Phase A convergence report.

This tool transforms policy + progress + latest session evidence into one concise
artifact that answers:
- where we are now,
- what goals are complete,
- what comes next,
- and whether the stop-line is still active.
"""

from __future__ import annotations

from datetime import datetime, timezone
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
PROGRESS_FILE = ROOT / "docs/phase-a-progress.md"
LATEST_FILE = ROOT / "docs/phase-a-session-artifacts/LATEST.md"
OUTPUT_FILE = ROOT / "docs/phase-a-convergence-report.md"


def parse_goals(progress_text: str) -> tuple[list[str], list[str]]:
    """Return (complete_goals, pending_goals) from markdown checklist lines."""
    lines = [line.strip() for line in progress_text.splitlines() if re.match(r"- \[[ x]\] G\d+:", line.strip())]
    complete = [line for line in lines if "[x]" in line]
    pending = [line for line in lines if "[ ]" in line]
    return complete, pending


def parse_next_steps(progress_text: str) -> list[str]:
    """Extract numbered steps beneath '**Next deterministic step**'."""
    capture = False
    steps: list[str] = []
    for line in progress_text.splitlines():
        stripped = line.strip()
        if stripped == "**Next deterministic step**":
            capture = True
            continue
        if capture and re.match(r"\d+\.\s+", stripped):
            steps.append(stripped)
        elif capture and stripped.startswith("## "):
            break
    return steps


def parse_latest_artifact(latest_text: str) -> str:
    """Extract artifact pointer from LATEST.md content."""
    match = re.search(r"Artifact:\s*`([^`]+)`", latest_text)
    return match.group(1) if match else "(unknown)"


def main() -> int:
    if not PROGRESS_FILE.exists() or not LATEST_FILE.exists():
        print("[FAIL] Required source files missing for convergence report generation.")
        return 1

    progress_text = PROGRESS_FILE.read_text()
    latest_text = LATEST_FILE.read_text()

    complete, pending = parse_goals(progress_text)
    next_steps = parse_next_steps(progress_text)
    latest_artifact = parse_latest_artifact(latest_text)

    generated_at = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%SZ")

    lines: list[str] = []
    lines.append("# Phase A Convergence Report")
    lines.append("")
    lines.append(f"Generated at (UTC): {generated_at}")
    lines.append("")
    lines.append("## Current status")
    lines.append("")
    lines.append(f"- Goals complete: {len(complete)}")
    lines.append(f"- Goals pending: {len(pending)}")
    lines.append(f"- Latest session artifact: `{latest_artifact}`")
    lines.append("")
    lines.append("## Completed goals")
    lines.append("")
    for goal in complete:
        lines.append(f"- {goal}")
    if not complete:
        lines.append("- (none)")
    lines.append("")
    lines.append("## Pending goals")
    lines.append("")
    for goal in pending:
        lines.append(f"- {goal}")
    if not pending:
        lines.append("- (none)")
    lines.append("")
    lines.append("## Next deterministic steps")
    lines.append("")
    for step in next_steps:
        lines.append(f"- {step}")
    if not next_steps:
        lines.append("- (none)")
    lines.append("")
    lines.append("## Stop-line reminder")
    lines.append("")
    lines.append("Do not begin Profile implementation automatically.")
    lines.append("Run the dedicated Profile architecture design pass first.")

    OUTPUT_FILE.write_text("\n".join(lines) + "\n")
    print(f"[PASS] Wrote convergence report: {OUTPUT_FILE.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
