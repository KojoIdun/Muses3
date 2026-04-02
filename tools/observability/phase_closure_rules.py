from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class EvidenceRule:
    item_id: str
    command: str
    note: str


# Audit-focused executable evidence rules.
# These are intentionally conservative and map only to checks we can reliably run.
EVIDENCE_RULES: tuple[EvidenceRule, ...] = (
    EvidenceRule(
        item_id="phase2.compatibility_parity_checks",
        command="python3 tools/observability/check_catalog_parity.py",
        note="Catalog parity check should pass for Phase 2 compatibility gate.",
    ),
    EvidenceRule(
        item_id="phase3.compatibility_parity_checks",
        command="python3 tools/observability/check_phase_manifest_reconciliation.py",
        note="Manifest reconciliation should pass for Phase 3 compatibility gate.",
    ),
    EvidenceRule(
        item_id="phase5.bootstrap_validation_deterministic_documented",
        command="python3 tools/observability/check_phase_closure_status.py",
        note="Closure status contract should remain structurally valid and deterministic.",
    ),
)


def rules_by_item_id() -> dict[str, EvidenceRule]:
    return {rule.item_id: rule for rule in EVIDENCE_RULES}
