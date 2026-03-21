import Foundation

public enum AppErrorCode: String, Codable, CaseIterable, Sendable {
    case authSessionExpired = "AUTH_SESSION_EXPIRED"
    case authVerificationFailed = "AUTH_VERIFICATION_FAILED"
    case feedLoadFailed = "FEED_LOAD_FAILED"
    case searchQueryInvalid = "SEARCH_QUERY_INVALID"
    case messageSendFailed = "MESSAGE_SEND_FAILED"
    case mediaUploadFailed = "MEDIA_UPLOAD_FAILED"
    case paymentDeclined = "PAYMENT_DECLINED"
    case notificationDeliveryFailed = "NOTIFICATION_DELIVERY_FAILED"
    case moderationBlocked = "MODERATION_BLOCKED"
    case backgroundJobTimedOut = "BACKGROUND_JOB_TIMED_OUT"
    case networkUnavailable = "NETWORK_UNAVAILABLE"
    case persistenceWriteFailed = "PERSISTENCE_WRITE_FAILED"
    case validationFailed = "VALIDATION_FAILED"
    case unknown = "UNKNOWN"
    case realtimeConnectionFailed = "REALTIME_CONNECTION_FAILED"
    case offlineQueueReplayFailed = "OFFLINE_QUEUE_REPLAY_FAILED"
    case routeResolutionFailed = "ROUTE_RESOLUTION_FAILED"
}


public enum ErrorCategory: String, Codable, CaseIterable, Sendable {
    case authentication
    case authorization
    case validation
    case network
    case persistence
    case dependency
    case businessRule = "business_rule"
    case moderationSafety = "moderation_safety"
    case performance
    case system
}

public enum RetryPolicy: String, Codable, CaseIterable, Sendable {
    case never
    case immediate
    case afterBackoff = "after_backoff"
    case requiresUserAction = "requires_user_action"
}

public enum UserVisibilityPolicy: String, Codable, CaseIterable, Sendable {
    case silent
    case inline
    case banner
    case blocking
}

public nonisolated struct AppError: Codable, Sendable, Error {
    public let code: AppErrorCode
    public let category: ErrorCategory
    public let severity: TelemetrySeverity
    public let retryPolicy: RetryPolicy
    public let userVisibility: UserVisibilityPolicy
    public let retryable: Bool
    public let correlation: CorrelationContext
    public let message: String
    public let metadata: [String: String]

    public init(
        code: AppErrorCode,
        category: ErrorCategory,
        severity: TelemetrySeverity,
        retryPolicy: RetryPolicy,
        userVisibility: UserVisibilityPolicy,
        retryable: Bool,
        correlation: CorrelationContext = CorrelationContext(),
        message: String,
        metadata: [String: String] = [:]
    ) {
        self.code = code
        self.category = category
        self.severity = severity
        self.retryPolicy = retryPolicy
        self.userVisibility = userVisibility
        self.retryable = retryable
        self.correlation = correlation
        self.message = message
        self.metadata = metadata
    }
}

public nonisolated struct AppErrorClassifier: Sendable {
    public init() {}

    public func classify(_ error: Error, correlation: CorrelationContext = CorrelationContext()) -> AppError {
        if let appError = error as? AppError { return appError }
        if let convertible = error as? any AppErrorConvertible {
            return convertible.asAppError(correlation: correlation)
        }
        if error is URLError {
            return AppError(code: .networkUnavailable, category: .network, severity: .error, retryPolicy: .afterBackoff, userVisibility: .banner, retryable: true, correlation: correlation, message: "Network unavailable")
        }
        if error is DecodingError || error is EncodingError {
            return AppError(code: .persistenceWriteFailed, category: .persistence, severity: .error, retryPolicy: .never, userVisibility: .inline, retryable: false, correlation: correlation, message: "Persistence operation failed")
        }
        return AppError(code: .unknown, category: .system, severity: .error, retryPolicy: .never, userVisibility: .banner, retryable: false, correlation: correlation, message: String(describing: error))
    }
}

public actor ErrorReporter {
    private let classifier: AppErrorClassifier
    private let crashStore: CrashStagingReportStoring
    private let breadcrumbs: BreadcrumbRingBufferStoring
    private let deliverer: CrashReportDelivering
    private let deliveryDiagnostics: any ObservabilityDeliveryDiagnosing
    private let redactor: SecretRedactor

    public init(
        classifier: AppErrorClassifier = AppErrorClassifier(),
        crashStore: CrashStagingReportStoring,
        breadcrumbs: BreadcrumbRingBufferStoring,
        deliverer: CrashReportDelivering = HTTPCrashReportDeliverer(),
        deliveryDiagnostics: any ObservabilityDeliveryDiagnosing = NoOpObservabilityDeliveryDiagnostics(),
        redactor: SecretRedactor = SecretRedactor()
    ) {
        self.classifier = classifier
        self.crashStore = crashStore
        self.breadcrumbs = breadcrumbs
        self.deliverer = deliverer
        self.deliveryDiagnostics = deliveryDiagnostics
        self.redactor = redactor
    }

    public func report(_ error: Error, correlation: CorrelationContext = CorrelationContext(), attachments: [String: Data] = [:]) async -> AppError {
        let classified = classifier.classify(error, correlation: correlation)
        if ObservabilityCatalog.contains(errorCode: classified.code.rawValue) == false {
            let breadcrumb = BreadcrumbRecord(
                category: "observability_catalog",
                message: "uncataloged_error_code",
                metadata: [
                    "error_code": classified.code.rawValue,
                    "category": classified.category.rawValue
                ]
            )
            try? await breadcrumbs.append(breadcrumb)
        }
        let sanitized = AppError(
            code: classified.code,
            category: classified.category,
            severity: classified.severity,
            retryPolicy: classified.retryPolicy,
            userVisibility: classified.userVisibility,
            retryable: classified.retryable,
            correlation: redactor.redact(correlation: classified.correlation),
            message: redactor.redact(classified.message),
            metadata: redactor.redact(metadata: classified.metadata)
        )
        let recentBreadcrumbs = (try? await breadcrumbs.recent(limit: 25)) ?? []
        try? await crashStore.stage(CrashStagingReportRecord(error: sanitized, breadcrumbs: recentBreadcrumbs, attachmentPayloads: attachments))
        return sanitized
    }

    public func uploadPendingReports(limit: Int = 10, maxBatches: Int = 5) async {
        guard limit > 0, maxBatches > 0 else { return }

        for _ in 0..<maxBatches {
            let reports: [CrashStagingReportRecord]
            do {
                reports = try await crashStore.pendingReports(asOf: Date(), limit: limit)
            } catch {
                return
            }

            guard reports.isEmpty == false else { return }

            do {
                await deliveryDiagnostics.recordCrashUploadStarted(reportCount: reports.count)
                let failuresByReportID = try await deliverer.deliver(reports)
                let failedIDs = Set(failuresByReportID.keys)
                let deliveredIDs = reports.map(\.reportID).filter { failedIDs.contains($0) == false }

                if deliveredIDs.isEmpty == false {
                    try await crashStore.markUploaded(reportIDs: deliveredIDs)
                }

                if failuresByReportID.isEmpty == false {
                    let nextUploadAt = nextRetryDate(for: reports)
                    let groupedFailures = Dictionary(grouping: failuresByReportID, by: \.value)
                    for (reason, failures) in groupedFailures {
                        try await crashStore.markUploadScheduled(
                            reportIDs: failures.map(\.key),
                            nextUploadAt: nextUploadAt,
                            reason: reason
                        )
                    }
                }

                await deliveryDiagnostics.recordCrashUploadSucceeded(
                    reportCount: reports.count,
                    deliveredCount: deliveredIDs.count,
                    failedCount: failuresByReportID.count
                )
            } catch {
                let reason = String(describing: error)
                let nextUploadAt = nextRetryDate(for: reports)
                try? await crashStore.markUploadScheduled(
                    reportIDs: reports.map(\.reportID),
                    nextUploadAt: nextUploadAt,
                    reason: reason
                )
                await deliveryDiagnostics.recordCrashUploadFailed(reportCount: reports.count, reason: reason)
                return
            }
        }
    }

    private func nextRetryDate(for reports: [CrashStagingReportRecord]) -> Date {
        let attemptCount = reports.map(\.uploadAttemptCount).max() ?? 0
        let backoffSeconds = min(pow(2.0, Double(attemptCount + 1)), 300)
        return Date().addingTimeInterval(backoffSeconds)
    }
}
