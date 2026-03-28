#!/usr/bin/env python3
"""Phase A preflight: verify core governance docs are present and readable.

This script operationalizes the workflow rule:
"review the relevant docs before proceeding."

It does not attempt semantic AI understanding; instead it enforces concrete,
checkable preconditions that guarantee the docs are available and carry key
sections needed for safe execution.
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]


@dataclass(frozen=True)
class DocRequirement:
    """Represents one required governance document + required text anchors.

    anchors are lightweight structural markers that prove the doc includes
    expected sections. This prevents accidental truncation/regression.
    """

    relative_path: str
    required_anchors: tuple[str, ...]


# Central list of docs that must be reviewed before any Phase A execution step.
DOC_REQUIREMENTS: tuple[DocRequirement, ...] = (
    DocRequirement(
        "docs/phase-a-execution-playbook.md",
        (
            "## 5) Unified Tracker",
            "## 7) Definition of Done (Phase A only)",
            "No Profile implementation work begins",
        ),
    ),
    DocRequirement(
        "docs/phase-a-progress.md",
        (
            "## Goal checklist",
            "## Current heading",
            "## Session log",
        ),
    ),
    DocRequirement(
        "docs/phase-a-closeout-report.md",
        (
            "## Goal status",
            "## Stop line (mandatory)",
        ),
    ),
    DocRequirement(
        "docs/module-activation-framework.md",
        (
            "## States",
            "## Promotion Checklist",
            "After that, stop Phase A and run dedicated Profile design.",
        ),
    ),
    DocRequirement(
        "docs/structural-architecture-roadmap.md",
        (
            "## Phase A completion status",
            "dedicated Profile architecture design pass",
        ),
    ),
)


def validate_doc(req: DocRequirement) -> list[str]:
    """Return validation errors for one document requirement.

    Empty list means the document passed all checks.
    """
    errors: list[str] = []
    path = ROOT / req.relative_path

    # Check #1: file existence.
    if not path.exists():
        errors.append(f"missing file: {req.relative_path}")
        return errors

    # Check #2: readability and non-empty content.
    text = path.read_text().strip()
    if not text:
        errors.append(f"empty file: {req.relative_path}")
        return errors

    # Check #3: required anchors are present.
    for anchor in req.required_anchors:
        if anchor not in text:
            errors.append(f"missing anchor '{anchor}' in {req.relative_path}")

    return errors


def main() -> int:
    print("== Phase A Preflight Doc Review Check ==")

    all_errors: list[str] = []

    # Evaluate each required document one by one so output stays actionable.
    for req in DOC_REQUIREMENTS:
        errors = validate_doc(req)
        if errors:
            print(f"[FAIL] {req.relative_path}")
            for error in errors:
                print(f"  - {error}")
            all_errors.extend(errors)
        else:
            print(f"[PASS] {req.relative_path}")

    if all_errors:
        print("\nPreflight failed. Resolve the doc issues above before proceeding.")
        return 1

    print("\nPreflight passed. Required docs are present and contain expected sections.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
