import json
import pathlib
import tempfile
import unittest

from tools.observability.phase_closure_contract import read_status_payload
from tools.observability.render_phase_closure_report import render
from tools.observability.update_phase_closure_status import update_item, update_metadata


class PhaseClosureToolsTests(unittest.TestCase):
    def _sample_payload(self) -> dict:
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
                            "checklist_key": "phase2:relevant compatibility/parity checks pass.",
                        },
                        {
                            "id": "phase2.snapshot_and_flush_outcome_diagnostics",
                            "description": "Queue snapshot diagnostics and flush outcome diagnostics are still emitted in expected paths.",
                            "status": "in_progress",
                            "evidence": [],
                            "checklist_key": "phase2:queue snapshot diagnostics and flush outcome diagnostics are still emitted in expected paths.",
                        },
                    ],
                }
            ],
        }

    def test_update_item_can_mark_done_with_evidence(self) -> None:
        payload = self._sample_payload()

        phase, item = update_item(
            payload=payload,
            item_id="phase2.compatibility_parity_checks",
            status="done",
            evidence=["python3 tools/observability/check_catalog_parity.py (PASS)"],
            replace_evidence=False,
        )

        self.assertEqual(item["status"], "done")
        self.assertEqual(len(item["evidence"]), 1)
        self.assertEqual(phase["phase"], 2)
        self.assertEqual(phase["status"], "in_progress")

    def test_update_item_requires_evidence_for_done(self) -> None:
        payload = self._sample_payload()

        with self.assertRaises(SystemExit):
            update_item(
                payload=payload,
                item_id="phase2.compatibility_parity_checks",
                status="done",
                evidence=[],
                replace_evidence=True,
            )

    def test_update_item_recalculates_phase_to_done_when_all_items_done(self) -> None:
        payload = self._sample_payload()

        update_item(
            payload=payload,
            item_id="phase2.compatibility_parity_checks",
            status="done",
            evidence=["A"],
            replace_evidence=False,
        )
        phase, _ = update_item(
            payload=payload,
            item_id="phase2.snapshot_and_flush_outcome_diagnostics",
            status="done",
            evidence=["B"],
            replace_evidence=False,
        )

        self.assertEqual(phase["status"], "done")

    def test_update_metadata_sets_owner_and_date(self) -> None:
        payload = self._sample_payload()
        update_metadata(payload, owner="Telemetry Team")

        self.assertEqual(payload["metadata"]["owner"], "Telemetry Team")
        self.assertRegex(payload["metadata"]["updated_at"], r"^\d{4}-\d{2}-\d{2}$")

    def test_render_outputs_expected_sections(self) -> None:
        payload = self._sample_payload()
        markdown = render(payload)

        self.assertIn("# Telemetry phase closure report", markdown)
        self.assertIn("Phase 2", markdown)
        self.assertIn("phase2.compatibility_parity_checks", markdown)

    def test_read_status_payload_reads_json_file(self) -> None:
        payload = self._sample_payload()

        with tempfile.TemporaryDirectory() as tmp:
            path = pathlib.Path(tmp) / "status.json"
            path.write_text(json.dumps(payload), encoding="utf-8")

            loaded = read_status_payload(path)
            self.assertEqual(loaded["phases"][0]["phase"], 2)


if __name__ == "__main__":
    unittest.main()
