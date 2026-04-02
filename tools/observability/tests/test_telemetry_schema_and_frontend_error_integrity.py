import pathlib
import tempfile
import unittest

from tools.observability.check_telemetry_schema_and_frontend_error_integrity import (
    FRONTEND_ERROR_EXPECTATIONS,
    REQUIRED_TELEMETRY_MIGRATIONS,
    TELEMETRY_MIGRATION_SOURCES,
    TELEMETRY_MODEL_SOURCES,
    build_schema_report,
    check_frontend_error_expectations,
    main,
    parse_migration_fields,
    parse_model_fields,
    parse_registered_migrations,
)


class ParserTests(unittest.TestCase):
    def test_parse_model_fields_finds_required_and_optional_fields(self) -> None:
        text = '''
        @Field(key: "required_value")
        var requiredValue: String
        @OptionalField(key: "optional_value")
        var optionalValue: String?
        '''
        fields = parse_model_fields(text)
        self.assertEqual(fields, {"required_value", "optional_value"})

    def test_parse_migration_fields_includes_id(self) -> None:
        text = '''
        database.schema("example")
            .id()
            .field("name", .string, .required)
            .field("status", .string)
        '''
        fields = parse_migration_fields(text)
        self.assertEqual(fields, {"id", "name", "status"})

    def test_parse_registered_migrations(self) -> None:
        text = "\n".join(
            [
                "app.migrations.add(CreateTelemetryEventStream())",
                "app.migrations.add(CreateTelemetryIngestionAttempt())",
            ]
        )
        migrations = parse_registered_migrations(text)
        self.assertEqual(migrations, {"CreateTelemetryEventStream", "CreateTelemetryIngestionAttempt"})


class RepoContractTests(unittest.TestCase):
    def test_schema_reports_have_no_missing_fields(self) -> None:
        root = pathlib.Path(__file__).resolve().parents[3]
        for schema in TELEMETRY_MODEL_SOURCES:
            with self.subTest(schema=schema):
                report = build_schema_report(root, schema)
                self.assertEqual(
                    report.missing_in_migrations,
                    [],
                    f"{schema} has fields not represented in migration files",
                )

    def test_frontend_error_expectations_hold(self) -> None:
        root = pathlib.Path(__file__).resolve().parents[3]
        errors = check_frontend_error_expectations(root)
        self.assertEqual(errors, [])

    def test_migration_expectation_map_is_aligned(self) -> None:
        self.assertEqual(set(TELEMETRY_MODEL_SOURCES), set(TELEMETRY_MIGRATION_SOURCES))

    def test_required_migration_registrations_present(self) -> None:
        root = pathlib.Path(__file__).resolve().parents[3]
        configure = (root / "server/Sources/MusesServer/Bootstrap/configure.swift").read_text(encoding="utf-8")
        registered = parse_registered_migrations(configure)
        missing = sorted(set(REQUIRED_TELEMETRY_MIGRATIONS) - registered)
        self.assertEqual(missing, [])


class FrontendExpectationFileTests(unittest.TestCase):
    def test_frontend_checker_reports_missing_snippet(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            root = pathlib.Path(temp_dir)
            relative_path = next(iter(FRONTEND_ERROR_EXPECTATIONS))
            snippets = FRONTEND_ERROR_EXPECTATIONS[relative_path]
            file_path = root / relative_path
            file_path.parent.mkdir(parents=True, exist_ok=True)
            file_path.write_text(snippets[0], encoding="utf-8")

            errors = check_frontend_error_expectations(root)
            self.assertGreaterEqual(len(errors), 1)
            self.assertIn("missing snippet", errors[0])

    def test_main_returns_zero_for_repo_contract(self) -> None:
        result = main([])
        self.assertEqual(result, 0)


if __name__ == "__main__":
    unittest.main()
