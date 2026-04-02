import pathlib
import unittest

from tools.observability.check_telemetry_audit_completion import (
    CommandResult,
    CommandSpec,
    build_command_specs,
    determine_exit_code,
    execute_checks,
)


class CheckTelemetryAuditCompletionTests(unittest.TestCase):
    def test_build_command_specs_includes_expected_checks(self) -> None:
        specs = build_command_specs("observability/catalog/telemetry-manifest-deferred.txt")

        self.assertEqual(len(specs), 7)
        self.assertEqual(specs[0].name, "manifest_reconciliation")
        self.assertIn("--deferred-file", specs[0].argv)
        self.assertEqual(specs[2].name, "phase_status_closed")
        self.assertIn("--require-closed", specs[2].argv)
        self.assertEqual(specs[6].name, "schema_frontend_integrity")

    def test_execute_checks_uses_runner_for_each_spec(self) -> None:
        specs = (
            CommandSpec(name="a", argv=("python3", "a.py")),
            CommandSpec(name="b", argv=("python3", "b.py")),
        )
        calls: list[str] = []

        def fake_runner(spec: CommandSpec, cwd: pathlib.Path) -> CommandResult:
            calls.append(f"{spec.name}@{cwd}")
            return CommandResult(
                name=spec.name,
                argv=spec.argv,
                returncode=0,
                stdout="ok",
                stderr="",
            )

        cwd = pathlib.Path("/tmp")
        results = execute_checks(specs=specs, cwd=cwd, runner=fake_runner)

        self.assertEqual(len(results), 2)
        self.assertEqual(calls, ["a@/tmp", "b@/tmp"])
        self.assertTrue(all(result.passed for result in results))

    def test_determine_exit_code_fails_when_any_check_fails(self) -> None:
        results = [
            CommandResult(
                name="ok",
                argv=("python3", "ok.py"),
                returncode=0,
                stdout="",
                stderr="",
            ),
            CommandResult(
                name="bad",
                argv=("python3", "bad.py"),
                returncode=1,
                stdout="",
                stderr="error",
            ),
        ]

        self.assertEqual(determine_exit_code(results), 1)

    def test_determine_exit_code_passes_when_all_checks_pass(self) -> None:
        results = [
            CommandResult(
                name="one",
                argv=("python3", "one.py"),
                returncode=0,
                stdout="",
                stderr="",
            ),
            CommandResult(
                name="two",
                argv=("python3", "two.py"),
                returncode=0,
                stdout="",
                stderr="",
            ),
        ]

        self.assertEqual(determine_exit_code(results), 0)


if __name__ == "__main__":
    unittest.main()
