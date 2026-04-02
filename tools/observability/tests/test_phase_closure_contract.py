import unittest

from tools.observability.phase_closure_contract import (
    ChecklistGate,
    PhaseStatusItem,
    build_validation_result,
    checklist_key,
    determine_exit_code,
    normalize_description,
    parse_checklist_gates,
    validate_mapping,
)


class PhaseClosureContractTests(unittest.TestCase):
    def test_normalize_description_strips_backticks_and_normalizes_punctuation(self) -> None:
        raw = "`TelemetryController` remains orchestration–thin; source_runtime is preferred…"
        normalized = normalize_description(raw)

        self.assertIn("telemetrycontroller", normalized)
        self.assertNotIn("`", normalized)
        self.assertIn("orchestration-thin", normalized)
        self.assertIn("...", normalized)

    def test_checklist_key_is_phase_scoped(self) -> None:
        a = checklist_key(2, "Relevant compatibility/parity checks pass.")
        b = checklist_key(3, "Relevant compatibility/parity checks pass.")

        self.assertNotEqual(a, b)
        self.assertTrue(a.startswith("phase2:"))
        self.assertTrue(b.startswith("phase3:"))

    def test_parse_checklist_gates_extracts_phase_bullets(self) -> None:
        doc = """
        ### Phase 2 closure gate
        - Delivery configuration behavior remains default-equivalent.
        - Relevant compatibility/parity checks pass.

        ### Phase 3 closure gate
        - `TelemetryController` remains orchestration-thin.
        """
        gates = parse_checklist_gates(doc)

        self.assertEqual(len(gates), 3)
        self.assertEqual(gates[0].phase, 2)
        self.assertEqual(gates[-1].phase, 3)

    def test_validate_mapping_uses_description_matching(self) -> None:
        checklist = [
            ChecklistGate(phase=2, description="Delivery configuration behavior remains default-equivalent."),
            ChecklistGate(phase=2, description="Relevant compatibility/parity checks pass."),
        ]
        status = [
            PhaseStatusItem(
                phase=2,
                item_id="phase2.delivery",
                description="Delivery configuration behavior remains default-equivalent.",
                status="in_progress",
            ),
            PhaseStatusItem(
                phase=2,
                item_id="phase2.compat",
                description="Relevant compatibility/parity checks pass.",
                status="done",
            ),
        ]

        result = validate_mapping(checklist, status)

        self.assertEqual(len(result.unmapped_checklist), 0)
        self.assertEqual(len(result.orphan_status_items), 0)
        self.assertEqual(result.done_count, 1)
        self.assertEqual(result.total_count, 2)

    def test_validate_mapping_accepts_checklist_key_override(self) -> None:
        checklist = [
            ChecklistGate(phase=3, description="`TelemetryController` remains orchestration-thin."),
        ]
        status = [
            PhaseStatusItem(
                phase=3,
                item_id="phase3.controller",
                description="TelemetryController remains orchestration-thin.",
                status="in_progress",
                checklist_key_override=checklist[0].key,
            )
        ]

        result = validate_mapping(checklist, status)
        self.assertEqual(len(result.unmapped_checklist), 0)
        self.assertEqual(len(result.orphan_status_items), 0)

    def test_build_validation_result_surfaces_unmapped_items(self) -> None:
        audit = """
        ### Phase 4 closure gate
        - Typed `source_runtime` remains preferred when present.
        - Legacy payload/runtime/source compatibility mapping remains functional and covered.
        """
        status = """
        {
          "phases": [
            {
              "phase": 4,
              "status": "in_progress",
              "items": [
                {
                  "id": "phase4.typed",
                  "description": "Typed source_runtime remains preferred when present.",
                  "status": "in_progress"
                }
              ]
            }
          ]
        }
        """

        result, load_errors = build_validation_result(audit_text=audit, status_text=status)

        self.assertEqual(len(load_errors), 0)
        self.assertEqual(len(result.unmapped_checklist), 1)
        self.assertEqual(result.unmapped_checklist[0].phase, 4)

    def test_determine_exit_code_behavior(self) -> None:
        checklist = [ChecklistGate(phase=5, description="Bootstrap validation behavior is deterministic and documented.")]
        status = [
            PhaseStatusItem(
                phase=5,
                item_id="phase5.bootstrap",
                description="Bootstrap validation behavior is deterministic and documented.",
                status="done",
            )
        ]
        result = validate_mapping(checklist, status)

        self.assertEqual(determine_exit_code(result, require_closed=False, structural_errors=[]), 0)
        self.assertEqual(determine_exit_code(result, require_closed=True, structural_errors=[]), 0)

        open_status = [
            PhaseStatusItem(
                phase=5,
                item_id="phase5.bootstrap",
                description="Bootstrap validation behavior is deterministic and documented.",
                status="in_progress",
            )
        ]
        open_result = validate_mapping(checklist, open_status)

        self.assertEqual(determine_exit_code(open_result, require_closed=False, structural_errors=[]), 0)
        self.assertEqual(determine_exit_code(open_result, require_closed=True, structural_errors=[]), 1)


if __name__ == "__main__":
    unittest.main()
