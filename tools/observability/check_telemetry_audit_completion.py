#!/usr/bin/env python3
"""Aggregate telemetry audit completion check.

Runs the audit-only executable checks and verifies that all phase-closure items
are mapped and marked done.
"""

from __future__ import annotations

import argparse
import pathlib
import subprocess
import sys
from dataclasses import dataclass
from typing import Callable, Sequence

DEFAULT_DEFERRED_PATH = "observability/catalog/telemetry-manifest-deferred.txt"


@dataclass(frozen=True)
class CommandSpec:
    name: str
    argv: tuple[str, ...]


@dataclass(frozen=True)
class CommandResult:
    name: str
    argv: tuple[str, ...]
    returncode: int
    stdout: str
    stderr: str

    @property
    def passed(self) -> bool:
        return self.returncode == 0


def build_command_specs(deferred_file: str) -> tuple[CommandSpec, ...]:
    return (
        CommandSpec(
            name="manifest_reconciliation",
            argv=(
                "python3",
                "tools/observability/check_phase_manifest_reconciliation.py",
                "--deferred-file",
                deferred_file,
            ),
        ),
        CommandSpec(
            name="catalog_parity",
            argv=("python3", "tools/observability/check_catalog_parity.py"),
        ),
        CommandSpec(
            name="phase_status_closed",
            argv=(
                "python3",
                "tools/observability/check_phase_closure_status.py",
                "--require-closed",
            ),
        ),
        CommandSpec(
            name="rule_coverage",
            argv=("python3", "tools/observability/check_phase_closure_rule_coverage.py"),
        ),
        CommandSpec(
            name="evidence_expectations",
            argv=("python3", "tools/observability/check_phase_evidence_expectations.py"),
        ),
        CommandSpec(
            name="closure_invariants",
            argv=("python3", "tools/observability/check_phase_closure_invariants.py"),
        ),
        CommandSpec(
            name="schema_frontend_integrity",
            argv=("python3", "tools/observability/check_telemetry_schema_and_frontend_error_integrity.py"),
        ),
    )


def run_command(spec: CommandSpec, cwd: pathlib.Path) -> CommandResult:
    completed = subprocess.run(
        spec.argv,
        cwd=str(cwd),
        text=True,
        capture_output=True,
        check=False,
    )
    return CommandResult(
        name=spec.name,
        argv=spec.argv,
        returncode=completed.returncode,
        stdout=completed.stdout.strip(),
        stderr=completed.stderr.strip(),
    )


def execute_checks(
    specs: Sequence[CommandSpec],
    cwd: pathlib.Path,
    runner: Callable[[CommandSpec, pathlib.Path], CommandResult] = run_command,
) -> list[CommandResult]:
    return [runner(spec, cwd) for spec in specs]


def print_summary(results: Sequence[CommandResult], verbose: bool) -> None:
    print("\nTelemetry audit completion checks")
    print("--------------------------------")
    for result in results:
        status = "PASS" if result.passed else "FAIL"
        command_str = " ".join(result.argv)
        print(f"[{status}] {result.name}: {command_str}")
        if verbose and result.stdout:
            print("--- stdout ---")
            print(result.stdout)
        if verbose and result.stderr:
            print("--- stderr ---")
            print(result.stderr)


def determine_exit_code(results: Sequence[CommandResult]) -> int:
    return 0 if all(result.passed for result in results) else 1


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description=(
            "Run telemetry scalability/extendability audit completion checks "
            "for audit-phase closure (Phases 2-5)."
        )
    )
    parser.add_argument(
        "--deferred-file",
        default=DEFAULT_DEFERRED_PATH,
        help="Path to telemetry manifest deferred list file",
    )
    parser.add_argument(
        "--verbose",
        action="store_true",
        help="Print per-command stdout/stderr",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    repo_root = pathlib.Path(".").resolve()

    results = execute_checks(
        specs=build_command_specs(deferred_file=args.deferred_file),
        cwd=repo_root,
    )
    print_summary(results, verbose=args.verbose)

    exit_code = determine_exit_code(results)
    if exit_code == 0:
        print("\nPASS: telemetry audit closure checks are fully satisfied.")
    else:
        print("\nFAIL: one or more telemetry audit closure checks failed.")
    return exit_code


if __name__ == "__main__":
    sys.exit(main())
