from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class EvidenceCommand:
    id: str
    command: str
    note: str


@dataclass(frozen=True)
class EvidenceRule:
    item_id: str
    command_ids: tuple[str, ...]
    note: str


# Commands are intentionally reusable so multiple gate items can depend on the
# same executable proof without duplicating process execution during assessment.
EVIDENCE_COMMANDS: tuple[EvidenceCommand, ...] = (
    EvidenceCommand(
        id="catalog_parity",
        command="python3 tools/observability/check_catalog_parity.py",
        note="Catalog parity must pass for compatibility-sensitive gates.",
    ),
    EvidenceCommand(
        id="manifest_reconciliation",
        command=(
            "python3 tools/observability/check_phase_manifest_reconciliation.py "
            "--deferred-file observability/catalog/telemetry-manifest-deferred.txt"
        ),
        note="Manifest reconciliation must remain strict and deterministic.",
    ),
    EvidenceCommand(
        id="phase_closure_contract",
        command="python3 tools/observability/check_phase_closure_status.py",
        note="Machine-readable phase closure contract must remain valid.",
    ),
    EvidenceCommand(
        id="phase_contract_tests",
        command="python3 -m unittest tools.observability.tests.test_phase_closure_contract",
        note="Contract parser/mapping semantics must remain stable.",
    ),
    EvidenceCommand(
        id="phase_tools_tests",
        command="python3 -m unittest tools.observability.tests.test_phase_closure_tools",
        note="Status updater/report tooling must remain deterministic.",
    ),
    EvidenceCommand(
        id="phase_assessment_tests",
        command="python3 -m unittest tools.observability.tests.test_phase_closure_assessment",
        note="Evidence assessment engine behavior must remain stable.",
    ),
    EvidenceCommand(
        id="phase_invariant_checks",
        command="python3 tools/observability/check_phase_closure_invariants.py",
        note="Source-level invariants for Phases 2-5 must hold.",
    ),
    EvidenceCommand(
        id="phase_expectation_checks",
        command="python3 tools/observability/check_phase_evidence_expectations.py",
        note=(
            "Audit gate-to-code evidence expectations must remain present "
            "(test names, files, and guardrail semantics)."
        ),
    ),
    EvidenceCommand(
        id="phase_report_render",
        command=(
            "python3 tools/observability/render_phase_closure_report.py "
            "--output docs/telemetry-phase-closure-report.md"
        ),
        note="Rendered phase closure report must remain buildable.",
    ),
)


# Audit-focused executable evidence rules. The goal is full gate coverage: each
# phase closure item should map to one or more executable checks.
EVIDENCE_RULES: tuple[EvidenceRule, ...] = (
    EvidenceRule(
        item_id="phase2.default_equivalent_delivery_behavior",
        command_ids=("phase_invariant_checks", "phase_expectation_checks"),
        note="Delivery default-equivalence behavior is covered by expectation checks.",
    ),
    EvidenceRule(
        item_id="phase2.snapshot_and_flush_outcome_diagnostics",
        command_ids=("phase_invariant_checks", "phase_expectation_checks"),
        note="Queue snapshot and flush outcome diagnostics are asserted by expectations.",
    ),
    EvidenceRule(
        item_id="phase2.compatibility_parity_checks",
        command_ids=("catalog_parity", "phase_invariant_checks", "phase_expectation_checks"),
        note="Phase 2 compatibility requires parity + focused expectation checks.",
    ),
    EvidenceRule(
        item_id="phase3.controller_orchestration_thinness",
        command_ids=("phase_invariant_checks", "phase_expectation_checks"),
        note="Thin-controller + stage ownership expectations must remain true.",
    ),
    EvidenceRule(
        item_id="phase3.validation_metadata_from_stages",
        command_ids=("phase_invariant_checks", "phase_expectation_checks"),
        note="Validation metadata provenance must remain stage-owned.",
    ),
    EvidenceRule(
        item_id="phase3.compatibility_parity_checks",
        command_ids=("manifest_reconciliation", "phase_invariant_checks", "phase_expectation_checks"),
        note="Phase 3 compatibility requires strict manifest + expectation checks.",
    ),
    EvidenceRule(
        item_id="phase4.typed_source_runtime_preferred",
        command_ids=("phase_invariant_checks", "phase_expectation_checks"),
        note="Typed source/runtime precedence is asserted by expectations.",
    ),
    EvidenceRule(
        item_id="phase4.legacy_mapping_covered",
        command_ids=("phase_invariant_checks", "phase_expectation_checks"),
        note="Legacy compatibility mapping coverage is asserted by expectations.",
    ),
    EvidenceRule(
        item_id="phase4.classification_heuristics_centralized_or_documented",
        command_ids=("phase_invariant_checks", "phase_expectation_checks"),
        note="Heuristic centralization/documentation expectations must remain true.",
    ),
    EvidenceRule(
        item_id="phase5.fail_fast_non_dev_test",
        command_ids=("phase_invariant_checks", "phase_expectation_checks"),
        note="Fail-fast bootstrap behavior is validated by expectations.",
    ),
    EvidenceRule(
        item_id="phase5.explicit_truthy_override_only",
        command_ids=("phase_invariant_checks", "phase_expectation_checks"),
        note="Truthy override semantics are validated by expectations.",
    ),
    EvidenceRule(
        item_id="phase5.bootstrap_validation_deterministic_documented",
        command_ids=(
            "phase_invariant_checks",
            "phase_closure_contract",
            "phase_contract_tests",
            "phase_tools_tests",
            "phase_assessment_tests",
            "phase_report_render",
        ),
        note="Deterministic/documented bootstrap closure tooling must remain healthy.",
    ),
)


def commands_by_id() -> dict[str, EvidenceCommand]:
    return {command.id: command for command in EVIDENCE_COMMANDS}


def rules_by_item_id() -> dict[str, EvidenceRule]:
    return {rule.item_id: rule for rule in EVIDENCE_RULES}
