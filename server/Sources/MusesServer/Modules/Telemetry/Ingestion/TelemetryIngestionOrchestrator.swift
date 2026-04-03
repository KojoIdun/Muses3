import Foundation
import Vapor

struct TelemetryIngestionOrchestrator {
    struct Outcome: Sendable {
        let errorReason: String?
        let status: HTTPStatus

        static var accepted: Outcome {
            Outcome(errorReason: nil, status: .accepted)
        }

        static func rejected(reason: String, status: HTTPStatus) -> Outcome {
            Outcome(errorReason: reason, status: status)
        }

        static func failed(error: any Error) -> Outcome {
            Outcome(errorReason: String(describing: error), status: .internalServerError)
        }
    }

    private let ingestionPipeline: TelemetryIngestionPipeline
    private let eventSupplementalPersistenceStage: TelemetryEventSupplementalPersistenceStage
    private let errorSupplementalPersistenceStage: TelemetryErrorSupplementalPersistenceStage
    private let performanceSupplementalPersistenceStage: TelemetryPerformanceSupplementalPersistenceStage

    init(
        ingestionPipeline: TelemetryIngestionPipeline,
        eventSupplementalPersistenceStage: TelemetryEventSupplementalPersistenceStage,
        errorSupplementalPersistenceStage: TelemetryErrorSupplementalPersistenceStage,
        performanceSupplementalPersistenceStage: TelemetryPerformanceSupplementalPersistenceStage
    ) {
        self.ingestionPipeline = ingestionPipeline
        self.eventSupplementalPersistenceStage = eventSupplementalPersistenceStage
        self.errorSupplementalPersistenceStage = errorSupplementalPersistenceStage
        self.performanceSupplementalPersistenceStage = performanceSupplementalPersistenceStage
    }

    func ingestEvent(_ event: IncomingTelemetryEvent, on app: Application) async -> Outcome {
        let request = TelemetryIngestionRequestFactory.makeEventIngestionRequest(event: event)
        if let failure = ingestionPipeline.validateEvent(event) {
            await attemptRecorder.recordValidationFailure(
                on: app,
                context: request.attemptContext,
                httpStatus: Int(failure.status.code),
                validationResult: failure.validationResult,
                retryable: failure.retryable
            )
            return .rejected(reason: failure.reason, status: failure.status)
        }

        return await processEventIngestion(on: app, request: request) {
            await runBestEffort(
                "analytics event fact persistence failed for \(event.id)",
                on: app
            ) {
                try await eventSupplementalPersistenceStage.persistEventSupplements(event, on: app)
            }
        }
    }

    func ingestError(_ event: IncomingTelemetryEvent, on app: Application) async -> Outcome {
        let initialAttemptContext = TelemetryAttemptContextFactory.makeEventContext(
            event: event,
            fallback: "error"
        )
        if let failure = ingestionPipeline.validateError(event) {
            await attemptRecorder.recordValidationFailure(
                on: app,
                context: initialAttemptContext,
                httpStatus: Int(failure.status.code),
                validationResult: failure.validationResult,
                retryable: failure.retryable,
                errorCode: failure.errorCode
            )
            return .rejected(reason: failure.reason, status: failure.status)
        }

        let request = TelemetryIngestionRequestFactory.makeErrorIngestionRequest(
            event: event,
            pipeline: ingestionPipeline
        )

        return await processEventIngestion(on: app, request: request) {
            await runBestEffort(
                "error supplemental persistence failed for \(request.event.id)",
                on: app
            ) {
                try await errorSupplementalPersistenceStage.persistErrorSupplements(request.event, on: app)
            }
        }
    }

    func ingestPerformance(_ metric: PerformanceMetric, on app: Application) async throws -> HTTPStatus {
        let request = TelemetryIngestionRequestFactory.makeMetricIngestionRequest(metric: metric)
        if let failure = ingestionPipeline.validatePerformanceMetric(metric) {
            await attemptRecorder.recordValidationFailure(
                on: app,
                context: request.rejectedAttemptContext,
                httpStatus: Int(failure.status.code),
                validationResult: failure.validationResult,
                retryable: failure.retryable
            )
            throw Abort(failure.status, reason: failure.reason)
        }

        do {
            try await ingestionPipeline.ingest(request.analyticsEvent, on: app)
            await runBestEffort(
                "performance metric supplemental persistence failed for \(request.analyticsEvent.id)",
                on: app
            ) {
                try await performanceSupplementalPersistenceStage.persistPerformanceSupplements(
                    TelemetryPerformanceSupplementalPersistenceStage.PersistRequest(
                        metric: metric,
                        eventID: request.analyticsEvent.id,
                        occurredAt: request.analyticsEvent.occurredAt
                    ),
                    on: app
                )
            }
            await attemptRecorder.recordAccepted(
                on: app,
                context: request.acceptedAttemptContext(eventID: request.analyticsEvent.id)
            )
            return .accepted
        } catch {
            await attemptRecorder.recordIngestionWriteFailure(
                on: app,
                context: request.rejectedAttemptContext
            )
            throw error
        }
    }

    private var attemptRecorder: TelemetryAttemptRecorder {
        TelemetryAttemptRecorder(pipeline: ingestionPipeline)
    }

    private func processEventIngestion(
        on app: Application,
        request: TelemetryEventIngestionRequest,
        supplementalPersistence: () async -> Void
    ) async -> Outcome {
        do {
            try await ingestionPipeline.ingest(request.analyticsEvent, on: app)
            await supplementalPersistence()
            await attemptRecorder.recordAccepted(on: app, context: request.attemptContext)
            return .accepted
        } catch {
            await attemptRecorder.recordIngestionWriteFailure(on: app, context: request.attemptContext)
            return .failed(error: error)
        }
    }

    private func runBestEffort(
        _ warningPrefix: String,
        on app: Application,
        operation: () async throws -> Void
    ) async {
        do {
            try await operation()
        } catch {
            app.logger.warning("\(warningPrefix): \(error)")
        }
    }
}
