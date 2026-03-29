#!/usr/bin/env python3
"""Phase A status dashboard.

Reads `docs/phase-a-progress.md` and prints a concise execution dashboard so the
team always knows:
- where we are,
- what is done,
- what comes next,
- and whether stop-line policy is respected.
"""

from __future__ import annotations

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
PROGRESS_FILE = ROOT / "docs/phase-a-progress.md"


def extract_goal_lines(text: str) -> list[str]:
    # We only parse markdown checkbox lines under the goal checklist.
    return [line.strip() for line in text.splitlines() if re.match(r"- \[[ x]\] G\d+:", line.strip())]


def extract_next_steps(text: str) -> list[str]:
    # Capture numbered "Next deterministic step" items.
    capture = False
    steps: list[str] = []
    for line in text.splitlines():
        stripped = line.strip()
        if stripped == "**Next deterministic step**":
            capture = True
            continue
        if capture and re.match(r"\d+\.\s+", stripped):
            steps.append(stripped)
        elif capture and stripped.startswith("## "):
            break
    return steps


def main() -> int:
    if not PROGRESS_FILE.exists():
        print("[FAIL] Progress file missing: docs/phase-a-progress.md")
        return 1

    text = PROGRESS_FILE.read_text()

    goals = extract_goal_lines(text)
    completed = [g for g in goals if "[x]" in g]
    pending = [g for g in goals if "[ ]" in g]
    next_steps = extract_next_steps(text)

    print("== Phase A Status Dashboard ==")
    print(f"Total goals:     {len(goals)}")
    print(f"Completed goals: {len(completed)}")
    print(f"Pending goals:   {len(pending)}")

    print("\nGoal summary:")
    for goal in goals:
        print(f"  {goal}")

    print("\nNext deterministic steps:")
    if next_steps:
        for step in next_steps:
            print(f"  {step}")
    else:
        print("  (none found)")

    # If goals are complete, remind the team not to start Profile implementation.
    if goals and not pending:
        print("\nPhase A appears complete. Stop-line policy applies: run Profile design pass before coding Profile.")

    return 0


if __name__ == "__main__":
    sys.exit(main())
