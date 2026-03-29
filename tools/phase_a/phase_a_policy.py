#!/usr/bin/env python3
"""Central Phase A policy definitions.

This module intentionally centralizes all policy constants used by Phase A tools so
we don't duplicate critical workflow rules across scripts.

Keeping policy in one place reduces drift risk and makes review easier.
"""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class DocRequirement:
    """One required governance document + required anchors.

    - `relative_path`: repository-relative markdown file path.
    - `required_anchors`: structural strings that must exist in the file.

    These anchors are intentionally lightweight; they provide a practical way to
    assert a document still contains key sections without implementing a full
    markdown parser.
    """

    relative_path: str
    required_anchors: tuple[str, ...]


@dataclass(frozen=True)
class CheckCommand:
    """One ordered check command used by session runner orchestration."""

    name: str
    args: tuple[str, ...]


# ---------------------------------------------------------------------------
# Phase A doc-review policy
# ---------------------------------------------------------------------------
# This is the mandatory set of docs that must be present before proceeding.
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


# ---------------------------------------------------------------------------
# Phase A check execution policy
# ---------------------------------------------------------------------------
# This order is intentional. Do not reorder without policy review.
CHECK_SEQUENCE: tuple[CheckCommand, ...] = (
    CheckCommand("Preflight docs review", ("python", "tools/phase_a/preflight_docs_review.py")),
    CheckCommand("Phase A status dashboard", ("python", "tools/phase_a/phase_a_status_dashboard.py")),
    CheckCommand("Contract authority check", ("python", "tools/phase_a/check_contract_authority.py")),
    CheckCommand("Auth endpoint parity check", ("python", "tools/phase_a/check_auth_endpoint_parity.py")),
    CheckCommand("Route group parity check", ("python", "tools/phase_a/check_route_group_parity.py")),
    CheckCommand("Migration parity check", ("python", "tools/phase_a/check_migration_parity.py")),
)
