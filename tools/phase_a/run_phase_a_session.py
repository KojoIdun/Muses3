#!/usr/bin/env python3
"""Phase A session runner.

This script is the single command to start a compliant Phase A work session.
It enforces the exact convergence flow requested by project policy:

1) Review docs preflight
2) Print current status dashboard
3) Run all structural guardrail checks
4) Persist a timestamped session artifact with pass/fail evidence

Why this exists:
- remove ambiguity from manual step ordering,
- keep a durable trace of "where we were" each session,
- guarantee we stop at Phase A boundaries and do not drift into Profile coding.
"""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
ARTIFACT_DIR = ROOT / "docs/phase-a-session-artifacts"


@dataclass(frozen=True)
class CheckCommand:
    """Represents one ordered session step command."""

    name: str
    args: tuple[str, ...]


# The command order is intentional and policy-driven.
CHECKS: tuple[CheckCommand, ...] = (
    CheckCommand("Preflight docs review", ("python", "tools/phase_a/preflight_docs_review.py")),
    CheckCommand("Phase A status dashboard", ("python", "tools/phase_a/phase_a_status_dashboard.py")),
    CheckCommand("Contract authority check", ("python", "tools/phase_a/check_contract_authority.py")),
    CheckCommand("Auth endpoint parity check", ("python", "tools/phase_a/check_auth_endpoint_parity.py")),
    CheckCommand("Route group parity check", ("python", "tools/phase_a/check_route_group_parity.py")),
    CheckCommand("Migration parity check", ("python", "tools/phase_a/check_migration_parity.py")),
)


def run_check(cmd: CheckCommand) -> tuple[int, str]:
    """Run a single check and return (exit_code, combined_output)."""
    completed = subprocess.run(
        cmd.args,
        cwd=ROOT,
        text=True,
        capture_output=True,
        check=False,
    )
    # Keep stdout+stderr together to preserve diagnostic context.
    output = (completed.stdout or "") + (completed.stderr or "")
    return completed.returncode, output


def write_artifact(timestamp: str, results: list[tuple[CheckCommand, int, str]]) -> Path:
    """Write a markdown artifact with step-by-step evidence for this session."""
    ARTIFACT_DIR.mkdir(parents=True, exist_ok=True)
    artifact_path = ARTIFACT_DIR / f"phase-a-session-{timestamp}.md"

    lines: list[str] = []
    lines.append(f"# Phase A Session Artifact - {timestamp}")
    lines.append("")

    overall_pass = all(code == 0 for _, code, _ in results)
    lines.append(f"Overall result: {'PASS' if overall_pass else 'FAIL'}")
    lines.append("")

    for cmd, code, output in results:
        lines.append(f"## {cmd.name}")
        lines.append("")
        lines.append(f"Command: `{' '.join(cmd.args)}`")
        lines.append(f"Exit code: `{code}`")
        lines.append("")
        lines.append("```text")
        lines.append(output.rstrip() or "(no output)")
        lines.append("```")
        lines.append("")

    lines.append("## Policy reminder")
    lines.append("")
    lines.append("Even with all checks passing, do not start Profile implementation automatically.")
    lines.append("Run the dedicated Profile architecture design pass first.")

    artifact_path.write_text("\n".join(lines) + "\n")
    return artifact_path


def main() -> int:
    now = datetime.now(timezone.utc)
    timestamp = now.strftime("%Y%m%dT%H%M%SZ")

    print("== Phase A Session Runner ==")
    print(f"UTC timestamp: {timestamp}")

    results: list[tuple[CheckCommand, int, str]] = []
    for cmd in CHECKS:
        print(f"\n--> Running: {cmd.name}")
        code, output = run_check(cmd)
        print(output.rstrip())
        print(f"[{'PASS' if code == 0 else 'FAIL'}] {cmd.name}")
        results.append((cmd, code, output))

    artifact = write_artifact(timestamp, results)
    print(f"\nSession artifact written: {artifact.relative_to(ROOT)}")

    overall_pass = all(code == 0 for _, code, _ in results)
    return 0 if overall_pass else 1


if __name__ == "__main__":
    sys.exit(main())
