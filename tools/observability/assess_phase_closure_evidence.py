#!/usr/bin/env python3
"""
Assess telemetry phase-closure evidence by executing rule-mapped checks.

By default, this script does not modify status files.
Use --apply to write `done` updates for passing rule-mapped items.
"""

from __future__ import annotations

import argparse
import datetime as dt
import pathlib
import subprocess
import sys
from dataclasses import dataclass

try:
    from phase_closure_contract import (
        DEFAULT_STATUS_PATH,
        find_status_item,
        read_status_payload,
        recalculate_phase_statuses,
        write_status_payload,
    )
    from phase_closure_rules import EVIDENCE_RULES
except ModuleNotFoundError:
    from tools.observability.phase_closure_contract import (
        DEFAULT_STATUS_PATH,
        find_status_item,
        read_status_payload,
        recalculate_phase_statuses,
        write_status_payload,
    )
    from tools.observability.phase_closure_rules import EVIDENCE_RULES


@dataclass(frozen=True)
class RuleRunResult:
    item_id: str
    command: str
    passed: bool
    output: str


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Assess telemetry phase closure evidence")
    parser.add_argument("--status-file", default=DEFAULT_STATUS_PATH, help="Path to phase status JSON")
    parser.add_argument("--apply", action="store_true", help="Apply passing rule results to status JSON")
    parser.add_argument("--timeout-seconds", type=int, default=120, help="Per-command timeout")
    parser.add_argument("--verbose", action="store_true", help="Print command output")
    return parser.parse_args(argv)


def run_rule(command: str, timeout_seconds: int) -> tuple[bool, str]:
    completed = subprocess.run(
        command,
        shell=True,
        text=True,
        capture_output=True,
        timeout=timeout_seconds,
    )
    output = (completed.stdout or "") + (completed.stderr or "")
    return completed.returncode == 0, output.strip()


def run_all_rules(timeout_seconds: int, verbose: bool) -> list[RuleRunResult]:
    results: list[RuleRunResult] = []
    for rule in EVIDENCE_RULES:
        passed, output = run_rule(rule.command, timeout_seconds=timeout_seconds)
        result = RuleRunResult(
            item_id=rule.item_id,
            command=rule.command,
            passed=passed,
            output=output,
        )
        results.append(result)

        if verbose:
            print(f"\n[{ 'PASS' if passed else 'FAIL' }] {rule.item_id}")
            print(f"command: {rule.command}")
            if output:
                print(output)

    return results


def apply_results_to_status(payload: dict, results: list[RuleRunResult]) -> list[str]:
    now = dt.datetime.utcnow().replace(microsecond=0).isoformat() + "Z"
    updated_items: list[str] = []

    for result in results:
        if result.passed is False:
            continue

        found = find_status_item(payload, result.item_id)
        if found is None:
            continue

        phase, item = found
        evidence = item.get("evidence", [])
        if not isinstance(evidence, list):
            evidence = []

        evidence_line = f"{now} :: {result.command} (PASS)"
        if evidence_line not in evidence:
            evidence.append(evidence_line)

        item["evidence"] = evidence
        item["status"] = "done"
        updated_items.append(result.item_id)

        # Keep phase status coherent with item statuses.
        phase_items = phase.get("items", [])
        if isinstance(phase_items, list):
            for phase_item in phase_items:
                if not isinstance(phase_item, dict):
                    continue
                phase_item.setdefault("evidence", phase_item.get("evidence", []))

    recalculate_phase_statuses(payload)
    metadata = payload.get("metadata")
    if isinstance(metadata, dict):
        metadata["updated_at"] = dt.date.today().isoformat()

    return updated_items


def print_summary(results: list[RuleRunResult]) -> None:
    passed = [result for result in results if result.passed]
    failed = [result for result in results if result.passed is False]

    print("Evidence assessment summary")
    print("---------------------------")
    print(f"Rules evaluated: {len(results)}")
    print(f"Passed:          {len(passed)}")
    print(f"Failed:          {len(failed)}")

    if passed:
        print("\nPassing rules")
        print("-------------")
        for result in passed:
            print(f"- {result.item_id} :: {result.command}")

    if failed:
        print("\nFailing rules")
        print("-------------")
        for result in failed:
            print(f"- {result.item_id} :: {result.command}")


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)

    status_path = pathlib.Path(args.status_file).resolve()
    payload = read_status_payload(status_path)

    results = run_all_rules(timeout_seconds=args.timeout_seconds, verbose=args.verbose)
    print_summary(results)

    if not args.apply:
        print("\nDRY RUN: no status updates were written (use --apply to persist).")
        return 0

    updated_items = apply_results_to_status(payload, results)
    write_status_payload(status_path, payload)

    print("\nApplied updates")
    print("---------------")
    if updated_items:
        for item_id in updated_items:
            print(f"- marked done: {item_id}")
    else:
        print("- no items updated")

    return 0


if __name__ == "__main__":
    sys.exit(main())
