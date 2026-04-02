import pathlib
import tempfile
import unittest

from tools.observability.check_phase_closure_rule_coverage import main as coverage_main
from tools.observability.check_phase_evidence_expectations import (
    EXPECTATIONS,
    check_expectation_file,
    main as expectation_main,
)
from tools.observability.phase_closure_contract import read_status_payload
from tools.observability.phase_closure_rules import commands_by_id, rules_by_item_id


class PhaseClosureRuleCoverageTests(unittest.TestCase):
    def test_all_status_items_have_rules_and_rules_have_known_commands(self) -> None:
        payload = read_status_payload(
            pathlib.Path("observability/catalog/telemetry-phase-closure-status.json").resolve()
        )
        status_item_ids = {
            str(item.get("id", "")).strip()
            for phase in payload.get("phases", [])
            if isinstance(phase, dict)
            for item in phase.get("items", [])
            if isinstance(item, dict)
        }

        self.assertEqual(set(rules_by_item_id()), status_item_ids)

        command_ids = set(commands_by_id())
        for rule in rules_by_item_id().values():
            for command_id in rule.command_ids:
                self.assertIn(command_id, command_ids)

    def test_coverage_script_passes_with_repo_status(self) -> None:
        exit_code = coverage_main([])
        self.assertEqual(exit_code, 0)

    def test_expectation_script_passes_with_repo_status(self) -> None:
        exit_code = expectation_main([])
        self.assertEqual(exit_code, 0)

    def test_expectation_checker_reports_missing_snippets(self) -> None:
        with tempfile.TemporaryDirectory() as tmp_dir:
            base = pathlib.Path(tmp_dir)
            file_path = base / "sample.txt"
            file_path.write_text("hello world\n", encoding="utf-8")

            errors = check_expectation_file(
                base,
                "phaseX.fake",
                "sample.txt",
                ("hello", "missing-token"),
            )
            self.assertEqual(len(errors), 1)
            self.assertIn("missing-token", errors[0])

    def test_expectation_map_count_matches_status_items(self) -> None:
        payload = read_status_payload(
            pathlib.Path("observability/catalog/telemetry-phase-closure-status.json").resolve()
        )
        status_item_count = sum(
            len(phase.get("items", []))
            for phase in payload.get("phases", [])
            if isinstance(phase, dict)
        )
        self.assertEqual(len(EXPECTATIONS), status_item_count)


if __name__ == "__main__":
    unittest.main()
