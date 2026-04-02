#!/usr/bin/env python3
"""Validate telemetry DB schema parity and frontend user-error output integrity."""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]

TELEMETRY_MODEL_SOURCES: dict[str, str] = {
    "telemetry_event_stream": "server/Sources/MusesServer/Core/LoggingTracking/Persistence/TelemetryEventRecord.swift",
    "telemetry_ingestion_attempt": "server/Sources/MusesServer/Core/LoggingTracking/Persistence/TelemetryIngestionAttemptRecord.swift",
}

TELEMETRY_MIGRATION_SOURCES: dict[str, tuple[str, ...]] = {
    "telemetry_event_stream": (
        "server/Sources/MusesServer/Core/LoggingTracking/Migrations/CreateTelemetryEventStream.swift",
    ),
    "telemetry_ingestion_attempt": (
        "server/Sources/MusesServer/Core/LoggingTracking/Migrations/CreateTelemetryIngestionAttempt.swift",
        "server/Sources/MusesServer/Core/LoggingTracking/Migrations/AddClientCatalogVersionToTelemetryIngestionAttempt.swift",
        "server/Sources/MusesServer/Core/LoggingTracking/Migrations/AddCatalogVersionStatusToTelemetryIngestionAttempt.swift",
        "server/Sources/MusesServer/Core/LoggingTracking/Migrations/AddServerCatalogVersionToTelemetryIngestionAttempt.swift",
    ),
}

REQUIRED_TELEMETRY_MIGRATIONS: tuple[str, ...] = (
    "CreateTelemetryEventStream",
    "CreateTelemetryIngestionAttempt",
    "AddClientCatalogVersionToTelemetryIngestionAttempt",
    "AddCatalogVersionStatusToTelemetryIngestionAttempt",
    "AddServerCatalogVersionToTelemetryIngestionAttempt",
    "CreateTelemetryCatalogTables",
    "CreateAuditLog",
    "CreateRequestTrace",
    "CreateErrorEvent",
)

FRONTEND_ERROR_EXPECTATIONS: dict[str, tuple[str, ...]] = {
    "ios-app/Muses3/Features/Authentication/Login/LoginView.swift": (
        "if let banner = presenter.bannerErrorText",
        "Text(banner)",
        "if let usernameError = presenter.usernameErrorText",
        "if let passwordError = presenter.passwordErrorText",
    ),
    "ios-app/Muses3/Features/Authentication/Login/LoginPresenter.swift": (
        "@Published private(set) var bannerErrorText: String?",
        "telemetry.presenterUserVisibleErrorShown(flow: \"login\"",
        "bannerErrorText = \"Unable to login right now. Please try again.\"",
    ),
    "ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupPresenter.swift": (
        "@Published var errorMessage: String?",
        "errorMessage = map(error: error)",
    ),
    "ios-app/Muses3/Features/Authentication/Signup/Views/SignupMethod/SignupMethodView.swift": (
        "if let errorMessage = presenter.errorMessage",
        "Text(errorMessage)",
    ),
    "ios-app/Muses3/Features/Authentication/Signup/Views/VerifyIdentifier/SignupVerifyIdentifierView.swift": (
        "if let errorMessage = presenter.errorMessage",
        "Text(errorMessage)",
    ),
    "ios-app/Muses3/Features/Authentication/VerificationMethodSelection/VerificationMethodSelectionView.swift": (
        "if let error = presenter.errorMessage",
        "Text(error)",
    ),
}


@dataclass(frozen=True)
class SchemaParityReport:
    schema: str
    model_fields: set[str]
    migration_fields: set[str]

    @property
    def missing_in_migrations(self) -> list[str]:
        return sorted(self.model_fields - self.migration_fields)


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Check telemetry DB schema parity and frontend error output invariants"
    )
    return parser.parse_args(argv)


def parse_model_fields(text: str) -> set[str]:
    pattern = re.compile(r'@(?:Optional)?Field\(key:\s*"([a-zA-Z0-9_]+)"\)')
    return set(pattern.findall(text))


def parse_migration_fields(text: str) -> set[str]:
    fields = {"id"}
    pattern = re.compile(r'\.field\("([a-zA-Z0-9_]+)",')
    fields.update(pattern.findall(text))
    return fields


def parse_registered_migrations(configure_text: str) -> set[str]:
    pattern = re.compile(r"app\.migrations\.add\((\w+)\(\)\)")
    return set(pattern.findall(configure_text))


def build_schema_report(root: pathlib.Path, schema: str) -> SchemaParityReport:
    model_path = root / TELEMETRY_MODEL_SOURCES[schema]
    model_fields = parse_model_fields(model_path.read_text(encoding="utf-8"))

    migration_fields: set[str] = set()
    for relative_path in TELEMETRY_MIGRATION_SOURCES[schema]:
        migration_path = root / relative_path
        migration_fields.update(parse_migration_fields(migration_path.read_text(encoding="utf-8")))

    return SchemaParityReport(schema=schema, model_fields=model_fields, migration_fields=migration_fields)


def check_frontend_error_expectations(root: pathlib.Path) -> list[str]:
    errors: list[str] = []
    for relative_path, snippets in FRONTEND_ERROR_EXPECTATIONS.items():
        file_path = root / relative_path
        if not file_path.exists():
            errors.append(f"missing frontend file: {relative_path}")
            continue
        text = file_path.read_text(encoding="utf-8")
        for snippet in snippets:
            if snippet not in text:
                errors.append(f"{relative_path} missing snippet: {snippet!r}")
    return errors


def main(argv: list[str] | None = None) -> int:
    parse_args(argv)

    errors: list[str] = []

    print("== Telemetry DB schema parity ==")
    for schema in TELEMETRY_MODEL_SOURCES:
        report = build_schema_report(ROOT, schema)
        if report.missing_in_migrations:
            errors.extend(
                [f"{schema}: model field missing in migrations: {field}" for field in report.missing_in_migrations]
            )
            print(f"[FAIL] {schema} has model fields missing from migrations")
        else:
            print(f"[PASS] {schema} model fields are fully represented in migration files")

    configure_path = ROOT / "server/Sources/MusesServer/Bootstrap/configure.swift"
    registered_migrations = parse_registered_migrations(configure_path.read_text(encoding="utf-8"))
    missing_registrations = sorted(set(REQUIRED_TELEMETRY_MIGRATIONS) - registered_migrations)
    if missing_registrations:
        errors.extend(
            [f"configure.swift missing telemetry migration registration: {item}" for item in missing_registrations]
        )
        print("[FAIL] configure.swift is missing required telemetry migration registrations")
    else:
        print("[PASS] configure.swift registers required telemetry migration chain")

    print("\n== Frontend user-visible error outputs ==")
    frontend_errors = check_frontend_error_expectations(ROOT)
    if frontend_errors:
        errors.extend(frontend_errors)
        print("[FAIL] One or more frontend user-visible error invariants are missing")
    else:
        print("[PASS] Frontend error output snippets remain intact across login/signup flows")

    if errors:
        print("\nTelemetry schema/frontend integrity check FAILED")
        for error in errors:
            print(f"- {error}")
        return 1

    print("\nTelemetry schema/frontend integrity check PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
