#!/usr/bin/env python3
"""Validate concrete file-level evidence expectations for phase closure items."""

from __future__ import annotations

import argparse
import pathlib
import sys

try:
    from phase_closure_contract import DEFAULT_STATUS_PATH, read_status_payload
except ModuleNotFoundError:
    from tools.observability.phase_closure_contract import DEFAULT_STATUS_PATH, read_status_payload


EXPECTATIONS: dict[str, tuple[tuple[str, tuple[str, ...]], ...]] = {
    "phase2.default_equivalent_delivery_behavior": (
        (
            "ios-app/Muses3Tests/PlatformCore/LoggingTracking/AnalyticsEngineTests.swift",
            (
                "testDeliveryConfigurationUsesExpectedSafeDefaults",
                "testDeliveryConfigurationPreservesExplicitValidOverrides",
            ),
        ),
    ),
    "phase2.snapshot_and_flush_outcome_diagnostics": (
        (
            "docs/telemetry-scalability-extendability-audit.md",
            (
                "queue snapshot diagnostics",
                "flush outcome diagnostics",
            ),
        ),
    ),
    "phase2.compatibility_parity_checks": (
        ("ios-app/Muses3Tests/PlatformCore/LoggingTracking/TelemetryCatalogParityTests.swift", ("XCTAssert",)),
        ("tools/observability/check_catalog_parity.py", ("Catalog parity",)),
    ),
    "phase3.controller_orchestration_thinness": (
        (
            "server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift",
            (
                "ingestionPipeline",
                "validateEvent",
                "TelemetryAttemptRecorder",
            ),
        ),
    ),
    "phase3.validation_metadata_from_stages": (
        (
            "server/Sources/MusesServer/Modules/Telemetry/Ingestion/Stages/TelemetryValidationStage.swift",
            (
                "TelemetryValidationResultCode",
                "rejectedUncatalogedMetricName",
            ),
        ),
    ),
    "phase3.compatibility_parity_checks": (
        ("server/Tests/MusesServerTests/Telemetry/TelemetryIngestionPipelineTests.swift", ("validatePerformanceMetricName",)),
        ("server/Tests/MusesServerTests/Telemetry/TelemetryControllerTests.swift", ("TelemetryController",)),
    ),
    "phase4.typed_source_runtime_preferred": (
        (
            "server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryIngressSupport.swift",
            (
                "explicitSourceRuntime",
                "TelemetryIngressRuntimeClassifier.resolve",
            ),
        ),
    ),
    "phase4.legacy_mapping_covered": (
        (
            "server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetrySourceRuntimeAliasRegistry.swift",
            (
                "mobile_app",
                "ios_app",
                "backend",
            ),
        ),
    ),
    "phase4.classification_heuristics_centralized_or_documented": (
        (
            "server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryIngressRuntimeClassifier.swift",
            (
                "isClientCrashReport",
                "isClientDiagnosticSnapshot",
                "fingerprint",
            ),
        ),
        (
            "docs/telemetry-scalability-extendability-audit.md",
            ("classification heuristics",),
        ),
    ),
    "phase5.fail_fast_non_dev_test": (
        (
            "server/Sources/MusesServer/Core/Extensions/Application+Services.swift",
            (
                "fatalError(",
                "isLocalOrTestEnvironment",
                "validateObservabilityBootstrapBindings",
            ),
        ),
    ),
    "phase5.explicit_truthy_override_only": (
        (
            "server/Sources/MusesServer/Core/Extensions/Application+Services.swift",
            (
                "truthyOverrideValues",
                "true",
                "yes",
                "on",
            ),
        ),
    ),
    "phase5.bootstrap_validation_deterministic_documented": (
        (
            "server/Sources/MusesServer/Bootstrap/registerServices.swift",
            (
                "validateObservabilityBootstrapBindings",
                "bootstrap bindings validated",
            ),
        ),
        (
            "docs/telemetry-phase-closure-report.md",
            ("Phase 5",),
        ),
    ),
}


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Check concrete phase evidence expectations")
    parser.add_argument("--status-file", default=DEFAULT_STATUS_PATH, help="Path to phase status JSON")
    return parser.parse_args(argv)


def status_item_ids(status_payload: dict) -> set[str]:
    item_ids: set[str] = set()
    phases = status_payload.get("phases")
    if not isinstance(phases, list):
        raise SystemExit("ERROR: status file must contain a 'phases' array")

    for phase in phases:
        if not isinstance(phase, dict):
            continue
        items = phase.get("items")
        if not isinstance(items, list):
            continue
        for item in items:
            if not isinstance(item, dict):
                continue
            item_id = str(item.get("id", "")).strip()
            if item_id:
                item_ids.add(item_id)

    return item_ids


def check_expectation_file(base_dir: pathlib.Path, item_id: str, path: str, snippets: tuple[str, ...]) -> list[str]:
    errors: list[str] = []
    file_path = (base_dir / path).resolve()
    if not file_path.exists():
        return [f"{item_id}: missing evidence file {path}"]

    text = file_path.read_text(encoding="utf-8")
    for snippet in snippets:
        if snippet not in text:
            errors.append(f"{item_id}: {path} missing snippet: {snippet!r}")

    return errors


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    root = pathlib.Path(__file__).resolve().parents[2]
    status_payload = read_status_payload(pathlib.Path(args.status_file).resolve())
    ids = status_item_ids(status_payload)

    errors: list[str] = []
    missing_expectations = sorted(ids - set(EXPECTATIONS))
    extra_expectations = sorted(set(EXPECTATIONS) - ids)

    for missing in missing_expectations:
        errors.append(f"missing expectation mapping for status item: {missing}")

    for extra in extra_expectations:
        errors.append(f"stale expectation mapping for unknown status item: {extra}")

    for item_id, checks in EXPECTATIONS.items():
        for path, snippets in checks:
            errors.extend(check_expectation_file(root, item_id, path, snippets))

    if errors:
        print("Phase evidence expectation check FAILED")
        for error in errors:
            print(f"- {error}")
        return 1

    print("Phase evidence expectation check PASSED")
    print(f"- validated mappings: {len(EXPECTATIONS)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
