import unittest
from unittest import mock

from tools.observability.assess_phase_closure_evidence import (
    RuleRunResult,
    apply_results_to_status,
    run_all_rules,
)


class PhaseClosureAssessmentTests(unittest.TestCase):
    def _payload(self) -> dict:
        return {
            "metadata": {
                "document": "docs/telemetry-scalability-extendability-audit.md",
                "updated_at": "2026-04-02",
                "owner": "Platform Observability",
            },
            "phases": [
                {
                    "phase": 2,
                    "title": "Client telemetry delivery configurability",
                    "status": "in_progress",
                    "items": [
                        {
                            "id": "phase2.compatibility_parity_checks",
                            "description": "Relevant compatibility/parity checks pass.",
                            "status": "in_progress",
                            "evidence": [],
                        }
                    ],
                },
                {
                    "phase": 3,
                    "title": "Server ingestion pipeline extraction",
                    "status": "in_progress",
                    "items": [
                        {
                            "id": "phase3.compatibility_parity_checks",
                            "description": "Relevant compatibility/parity checks pass.",
                            "status": "in_progress",
                            "evidence": [],
                        }
                    ],
                },
                {
                    "phase": 5,
                    "title": "Startup safety guardrails",
                    "status": "in_progress",
                    "items": [
                        {
                            "id": "phase5.bootstrap_validation_deterministic_documented",
                            "description": "Bootstrap validation behavior is deterministic and documented.",
                            "status": "in_progress",
                            "evidence": [],
                        }
                    ],
                },
            ],
        }

    @mock.patch("tools.observability.assess_phase_closure_evidence.run_command")
    def test_run_all_rules_deduplicates_shared_commands(self, mocked_run_command: mock.Mock) -> None:
        mocked_run_command.return_value = (True, "ok")

        results = run_all_rules(timeout_seconds=5, verbose=False)

        # New rule mapping should evaluate all status items.
        self.assertEqual(len(results), 12)

        referenced_ids = {
            command_result.command_id
            for rule_result in results
            for command_result in rule_result.command_results
        }
        self.assertEqual(mocked_run_command.call_count, len(referenced_ids))

    @mock.patch("tools.observability.assess_phase_closure_evidence.run_command")
    def test_run_all_rules_respects_multi_command_gate_pass_fail(self, mocked_run_command: mock.Mock) -> None:
        # Fail manifest reconciliation, pass all other commands.
        def command_side_effect(command: str, timeout_seconds: int) -> tuple[bool, str]:
            if "check_phase_manifest_reconciliation" in command:
                return False, "manifest failed"
            return True, "ok"

        mocked_run_command.side_effect = command_side_effect

        results = run_all_rules(timeout_seconds=5, verbose=False)
        by_item = {result.item_id: result for result in results}

        self.assertFalse(by_item["phase3.compatibility_parity_checks"].passed)
        self.assertTrue(by_item["phase2.compatibility_parity_checks"].passed)

    def test_apply_results_marks_done_for_passing_rules(self) -> None:
        payload = self._payload()
        results = [
            RuleRunResult(
                item_id="phase2.compatibility_parity_checks",
                command_ids=("catalog_parity",),
                passed=True,
                command_results=(),
            ),
            RuleRunResult(
                item_id="phase3.compatibility_parity_checks",
                command_ids=("manifest_reconciliation",),
                passed=False,
                command_results=(),
            ),
            RuleRunResult(
                item_id="phase5.bootstrap_validation_deterministic_documented",
                command_ids=("phase_closure_contract",),
                passed=True,
                command_results=(),
            ),
        ]

        updated = apply_results_to_status(payload, results)

        self.assertIn("phase2.compatibility_parity_checks", updated)
        self.assertIn("phase5.bootstrap_validation_deterministic_documented", updated)
        self.assertNotIn("phase3.compatibility_parity_checks", updated)

        phase2_item = payload["phases"][0]["items"][0]
        phase3_item = payload["phases"][1]["items"][0]
        phase5_item = payload["phases"][2]["items"][0]

        self.assertEqual(phase2_item["status"], "done")
        self.assertEqual(phase5_item["status"], "done")
        self.assertEqual(phase3_item["status"], "in_progress")

    def test_apply_results_ignores_unknown_item_ids(self) -> None:
        payload = self._payload()
        results = [
            RuleRunResult(
                item_id="phase9.does_not_exist",
                command_ids=("fake",),
                passed=True,
                command_results=(),
            )
        ]

        updated = apply_results_to_status(payload, results)

        self.assertEqual(updated, [])
        for phase in payload["phases"]:
            for item in phase["items"]:
                self.assertEqual(item["status"], "in_progress")


if __name__ == "__main__":
    unittest.main()
