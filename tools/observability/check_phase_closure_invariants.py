#!/usr/bin/env python3
"""Validate structural phase-closure invariants directly from source files."""

from __future__ import annotations

import argparse
import pathlib
import sys
from dataclasses import dataclass


@dataclass(frozen=True)
class Invariant:
    id: str
    file_path: str
    required_snippets: tuple[str, ...] = ()
    ordered_snippets: tuple[tuple[str, str], ...] = ()
    forbidden_snippets: tuple[str, ...] = ()


INVARIANTS: tuple[Invariant, ...] = (
    Invariant(
        id="phase2.delivery_defaults_and_runtime_config",
        file_path="ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift",
        required_snippets=(
            "deliveryConfiguration: TelemetryDeliveryConfiguration = .default",
            "flushScheduler = TelemetryFlushScheduler(interval: deliveryConfiguration.flushInterval)",
            "let resolvedMaxBatches = max(1, maxBatches ?? deliveryConfiguration.maxBatchesPerFlush)",
            "let resolvedBatchSize = max(1, batchSize ?? deliveryConfiguration.batchSize)",
            "deliveryConfiguration.maxBackoffSeconds",
        ),
    ),
    Invariant(
        id="phase2.snapshot_diagnostics_best_effort",
        file_path="ios-app/Muses3/PlatformCore/LoggingTracking/Analytics/AnalyticsEngine.swift",
        required_snippets=(
            "await recordQueueSnapshot(asOf: asOf)",
            "recordTelemetryQueueSnapshot(",
            "Telemetry outbox snapshot failed; continuing flush without snapshot diagnostics",
            "Telemetry outbox snapshot diagnostics recovered",
        ),
        ordered_snippets=(
            ("await recordQueueSnapshot(asOf: asOf)", "batch = try await outbox.nextBatch"),
        ),
    ),
    Invariant(
        id="phase3.controller_delegates_to_pipeline",
        file_path="server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift",
        required_snippets=(
            "private let ingestionPipeline = TelemetryIngestionPipeline()",
            "ingestionPipeline.validateEvent(event)",
            "ingestionPipeline.validateError(event)",
            "ingestionPipeline.validatePerformanceMetric(metric)",
            "TelemetryAttemptRecorder(pipeline: ingestionPipeline)",
        ),
    ),
    Invariant(
        id="phase3.validation_result_codes_centralized",
        file_path="server/Sources/MusesServer/Modules/Telemetry/Ingestion/Stages/TelemetryValidationStage.swift",
        required_snippets=(
            "TelemetryValidationResultCode.rejectedUncatalogedEventName",
            "TelemetryValidationResultCode.rejectedUncatalogedMetricName",
            "TelemetryValidationResultCode.rejectedUncatalogedErrorCode",
        ),
    ),
    Invariant(
        id="phase4.explicit_runtime_precedence",
        file_path="server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryIngressRuntimeClassifier.swift",
        required_snippets=(
            "if let explicitSourceRuntime = request.explicitSourceRuntime",
            "if let inferredRuntime = TelemetrySourceRuntime.infer(",
            "if let runtime = nonEmptyPayloadValue(request.payload, key: \"runtime\")",
            "if request.allowRawSourceFallback",
        ),
        ordered_snippets=(
            (
                "if let explicitSourceRuntime = request.explicitSourceRuntime",
                "if let inferredRuntime = TelemetrySourceRuntime.infer(",
            ),
            (
                "if let inferredRuntime = TelemetrySourceRuntime.infer(",
                "if let runtime = nonEmptyPayloadValue(request.payload, key: \"runtime\")",
            ),
        ),
    ),
    Invariant(
        id="phase4.decode_compatibility_mapping",
        file_path="server/Sources/MusesServer/Modules/Telemetry/Controllers/TelemetryController.swift",
        required_snippets=(
            "case sourceRuntime = \"source_runtime\"",
            "TelemetrySourceRuntime.infer(",
            "runtimeHint: payload[\"runtime\"]",
            "sourceHint: payload[\"source\"]",
        ),
    ),
    Invariant(
        id="phase5.fail_fast_guardrails",
        file_path="server/Sources/MusesServer/Core/Extensions/Application+Services.swift",
        required_snippets=(
            "static let overrideEnvironmentVariable = \"ALLOW_NOOP_OBSERVABILITY_SERVICES\"",
            "static let truthyOverrideValues: Set<String> = [\"1\", \"true\", \"yes\", \"on\"]",
            "func validateObservabilityBootstrapBindings()",
            "fatalError(",
            "_ = telemetryService",
            "_ = auditService",
            "_ = alertNotificationDeliverer",
        ),
    ),
)


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Check phase closure source invariants")
    parser.add_argument(
        "--repo-root",
        default=str(pathlib.Path(__file__).resolve().parents[2]),
        help="Repository root path",
    )
    return parser.parse_args(argv)


def find_missing_snippets(text: str, snippets: tuple[str, ...]) -> list[str]:
    return [snippet for snippet in snippets if snippet not in text]


def find_order_violations(text: str, pairs: tuple[tuple[str, str], ...]) -> list[str]:
    violations: list[str] = []
    for before, after in pairs:
        before_idx = text.find(before)
        after_idx = text.find(after)
        if before_idx == -1 or after_idx == -1:
            # Missing snippets are reported separately.
            continue
        if before_idx >= after_idx:
            violations.append(f"expected ordering violation: {before!r} should appear before {after!r}")
    return violations


def find_forbidden_hits(text: str, snippets: tuple[str, ...]) -> list[str]:
    return [snippet for snippet in snippets if snippet in text]


def evaluate_invariant(repo_root: pathlib.Path, invariant: Invariant) -> list[str]:
    full_path = repo_root / invariant.file_path
    if not full_path.exists():
        return [f"{invariant.id}: missing file {invariant.file_path}"]

    text = full_path.read_text(encoding="utf-8")
    errors: list[str] = []

    for snippet in find_missing_snippets(text, invariant.required_snippets):
        errors.append(f"{invariant.id}: missing required snippet {snippet!r} in {invariant.file_path}")

    for violation in find_order_violations(text, invariant.ordered_snippets):
        errors.append(f"{invariant.id}: {violation} in {invariant.file_path}")

    for snippet in find_forbidden_hits(text, invariant.forbidden_snippets):
        errors.append(f"{invariant.id}: forbidden snippet present {snippet!r} in {invariant.file_path}")

    return errors


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    repo_root = pathlib.Path(args.repo_root).resolve()

    errors: list[str] = []
    for invariant in INVARIANTS:
        errors.extend(evaluate_invariant(repo_root, invariant))

    if errors:
        print("Phase closure invariant check FAILED")
        for error in errors:
            print(f"- {error}")
        return 1

    print("Phase closure invariant check PASSED")
    print(f"- invariants validated: {len(INVARIANTS)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
