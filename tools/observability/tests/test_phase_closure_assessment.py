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

    @mock.patch("tools.observability.assess_phase_closure_evidence.run_rule")
    def test_run_all_rules_returns_result_per_rule(self, mocked_run_rule: mock.Mock) -> None:
        mocked_run_rule.side_effect = [
            (True, "ok-1"),
            (False, "bad-2"),
            (True, "ok-3"),
        ]

        results = run_all_rules(timeout_seconds=5, verbose=False)

        self.assertEqual(len(results), 3)
        self.assertTrue(results[0].passed)
        self.assertFalse(results[1].passed)
        self.assertTrue(results[2].passed)
        self.assertEqual(results[0].output, "ok-1")

    def test_apply_results_marks_done_for_passing_rules(self) -> None:
        payload = self._payload()
        results = [
            RuleRunResult(
                item_id="phase2.compatibility_parity_checks",
                command="python3 tools/observability/check_catalog_parity.py",
                passed=True,
                output="Catalog parity check PASSED",
            ),
            RuleRunResult(
                item_id="phase3.compatibility_parity_checks",
                command="python3 tools/observability/check_phase_manifest_reconciliation.py",
                passed=False,
                output="FAIL",
            ),
            RuleRunResult(
                item_id="phase5.bootstrap_validation_deterministic_documented",
                command="python3 tools/observability/check_phase_closure_status.py",
                passed=True,
                output="PASS",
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

        self.assertGreaterEqual(len(phase2_item["evidence"]), 1)
        self.assertGreaterEqual(len(phase5_item["evidence"]), 1)
        self.assertEqual(len(phase3_item["evidence"]), 0)

    def test_apply_results_ignores_unknown_item_ids(self) -> None:
        payload = self._payload()
        results = [
            RuleRunResult(
                item_id="phase9.does_not_exist",
                command="python3 does_not_exist.py",
                passed=True,
                output="PASS",
            )
        ]

        updated = apply_results_to_status(payload, results)

        self.assertEqual(updated, [])
        for phase in payload["phases"]:
            for item in phase["items"]:
                self.assertEqual(item["status"], "in_progress")

    def test_apply_results_handles_preexisting_evidence(self) -> None:
        payload = self._payload()
        payload["phases"][0]["items"][0]["evidence"] = ["existing-evidence"]

        results = [
            RuleRunResult(
                item_id="phase2.compatibility_parity_checks",
                command="python3 tools/observability/check_catalog_parity.py",
                passed=True,
                output="PASS",
            )
        ]

        apply_results_to_status(payload, results)
        evidence = payload["phases"][0]["items"][0]["evidence"]

        self.assertIn("existing-evidence", evidence)
        self.assertGreaterEqual(len(evidence), 2)


if __name__ == "__main__":
    unittest.main()
