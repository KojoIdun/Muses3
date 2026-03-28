#!/usr/bin/env python3
"""Phase A session runner.

This script is the single command to start a compliant Phase A work session.
It enforces the exact convergence flow requested by project policy:

1) Review docs preflight
2) Print current status dashboard
3) Run all structural guardrail checks
4) Persist a timestamped session artifact with pass/fail evidence
5) Update a stable pointer file to the latest artifact

Why this exists:
- remove ambiguity from manual step ordering,
- keep a durable trace of "where we were" each session,
- guarantee we stop at Phase A boundaries and do not drift into Profile coding.
"""

from __future__ import annotations

from datetime import datetime, timezone
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
ARTIFACT_DIR = ROOT / "docs/phase-a-session-artifacts"
LATEST_POINTER = ARTIFACT_DIR / "LATEST.md"

# Import shared policy from tools/phase_a.
sys.path.append(str(ROOT / "tools/phase_a"))
from phase_a_policy import CHECK_SEQUENCE, CheckCommand  # noqa: E402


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


def write_latest_pointer(artifact_path: Path, overall_pass: bool) -> None:
    """Write a stable pointer file so humans/CI can find the latest artifact quickly."""
    relative = artifact_path.relative_to(ROOT)
    lines = [
        "# Latest Phase A Session Artifact",
        "",
        f"Status: {'PASS' if overall_pass else 'FAIL'}",
        f"Artifact: `{relative}`",
        "",
        "Do not begin Profile implementation automatically.",
        "Run the dedicated Profile architecture design pass first.",
    ]
    LATEST_POINTER.write_text("\n".join(lines) + "\n")




def run_convergence_report_generation() -> tuple[int, str]:
    """Generate the consolidated convergence report after session evidence is written."""
    completed = subprocess.run(
        ("python", "tools/phase_a/generate_convergence_report.py"),
        cwd=ROOT,
        text=True,
        capture_output=True,
        check=False,
    )
    output = (completed.stdout or "") + (completed.stderr or "")
    return completed.returncode, output


def main() -> int:
    now = datetime.now(timezone.utc)
    timestamp = now.strftime("%Y%m%dT%H%M%SZ")

    print("== Phase A Session Runner ==")
    print(f"UTC timestamp: {timestamp}")

    results: list[tuple[CheckCommand, int, str]] = []
    for cmd in CHECK_SEQUENCE:
        print(f"\n--> Running: {cmd.name}")
        code, output = run_check(cmd)
        print(output.rstrip())
        print(f"[{'PASS' if code == 0 else 'FAIL'}] {cmd.name}")
        results.append((cmd, code, output))

    artifact = write_artifact(timestamp, results)
    overall_pass = all(code == 0 for _, code, _ in results)
    write_latest_pointer(artifact, overall_pass)

    print(f"\nSession artifact written: {artifact.relative_to(ROOT)}")
    print(f"Latest pointer updated: {LATEST_POINTER.relative_to(ROOT)}")

    # Generate convergence report as the final session output artifact.
    report_code, report_output = run_convergence_report_generation()
    print(report_output.rstrip())

    return 0 if (overall_pass and report_code == 0) else 1


if __name__ == "__main__":
    sys.exit(main())
