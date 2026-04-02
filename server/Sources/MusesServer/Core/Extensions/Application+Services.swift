import Vapor // Needed because these computed properties hang off Vapor's Application type.

private enum LoggerServiceKey: StorageKey {
    typealias Value = AppLogger
}

private enum TelemetryServiceKey: StorageKey {
    typealias Value = TelemetryIngestionService
}

private enum AuditServiceKey: StorageKey {
    typealias Value = AuditTrailService
}

private enum ErrorMapperStorageKey: StorageKey {
    typealias Value = ErrorMapper
}

private enum EventWriterStorageKey: StorageKey {
    typealias Value = any EventWriter
}

private enum AuditWriterStorageKey: StorageKey {
    typealias Value = any AuditWriter
}

private enum RequestTraceWriterStorageKey: StorageKey {
    typealias Value = any RequestTraceWriter
}

private enum ErrorEventWriterStorageKey: StorageKey {
    typealias Value = any ErrorEventWriter
}

private enum TelemetryIngestionAttemptWriterStorageKey: StorageKey {
    typealias Value = any TelemetryIngestionAttemptWriter
}

private enum TelemetryOperationsReporterStorageKey: StorageKey {
    typealias Value = any TelemetryOperationsReporting
}

private enum AlertNotificationDelivererStorageKey: StorageKey {
    typealias Value = any AlertNotificationDelivering
}


private enum ObservabilityFallbackPolicy {
    static let overrideEnvironmentVariable = "ALLOW_NOOP_OBSERVABILITY_SERVICES"
    static let truthyOverrideValues: Set<String> = ["1", "true", "yes", "on"]

    static func isLocalOrTestEnvironment(_ environmentName: String) -> Bool {
        switch environmentName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "testing", "development", "dev":
            return true
        default:
            return false
        }
    }

    static func allowsNoOpObservabilityFallback(environmentName: String, overrideValue: String?) -> Bool {
        if isLocalOrTestEnvironment(environmentName) {
            return true
        }
        return overrideValueIsTruthy(overrideValue)
    }

    static func overrideValueIsTruthy(_ overrideValue: String?) -> Bool {
        guard let overrideValue else { return false }
        return truthyOverrideValues.contains(overrideValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }

    static var truthyOverrideValuesDescription: String {
        truthyOverrideValues.sorted().joined(separator: "/")
    }
}

extension Application {
    private static let requiredOptionalObservabilityBindings: [(name: String, keyPath: KeyPath<Application, Any?>)] = [
        ("eventWriter", \Application.eventWriterAnyValue),
        ("auditWriter", \Application.auditWriterAnyValue),
        ("requestTraceWriter", \Application.requestTraceWriterAnyValue),
        ("errorEventWriter", \Application.errorEventWriterAnyValue),
        ("telemetryIngestionAttemptWriter", \Application.telemetryIngestionAttemptWriterAnyValue),
        ("telemetryOperationsReporter", \Application.telemetryOperationsReporterAnyValue)
    ]

    private var eventWriterAnyValue: Any? { eventWriter }
    private var auditWriterAnyValue: Any? { auditWriter }
    private var requestTraceWriterAnyValue: Any? { requestTraceWriter }
    private var errorEventWriterAnyValue: Any? { errorEventWriter }
    private var telemetryIngestionAttemptWriterAnyValue: Any? { telemetryIngestionAttemptWriter }
    private var telemetryOperationsReporterAnyValue: Any? { telemetryOperationsReporter }

    private var allowsNoOpObservabilityFallbacks: Bool {
        ObservabilityFallbackPolicy.allowsNoOpObservabilityFallback(
            environmentName: environment.name,
            overrideValue: Environment.get(ObservabilityFallbackPolicy.overrideEnvironmentVariable)
        )
    }

    private func disallowNoOpFallback(_ serviceName: String) {
        guard allowsNoOpObservabilityFallbacks == false else { return }
        fatalError(
            "No-op observability fallback for \(serviceName) is not allowed in \(environment.name). " +
                "Configure concrete services in registerServices or set \(ObservabilityFallbackPolicy.overrideEnvironmentVariable) " +
                "to a truthy value (\(ObservabilityFallbackPolicy.truthyOverrideValuesDescription)) for emergency override."
        )
    }

    func validateObservabilityBootstrapBindings() {
        guard allowsNoOpObservabilityFallbacks == false else { return }

        let missingBindings = missingObservabilityBootstrapBindings()

        guard missingBindings.isEmpty else {
            fatalError(
                "Observability bootstrap is missing required bindings in \(environment.name): \(missingBindings.joined(separator: \", \")). " +
                    "Register concrete services in registerServices or set \(ObservabilityFallbackPolicy.overrideEnvironmentVariable) " +
                    "to a truthy value (\(ObservabilityFallbackPolicy.truthyOverrideValuesDescription)) for emergency override."
            )
        }

        // Force eager evaluation of fallback-guarded services at bootstrap so misconfigured no-op
        // fallbacks are detected during startup instead of on first runtime use.
        _ = telemetryService
        _ = auditService
        _ = alertNotificationDeliverer
    }

    func missingObservabilityBootstrapBindings() -> [String] {
        Self.requiredOptionalObservabilityBindings.compactMap { binding in
            self[keyPath: binding.keyPath] == nil ? binding.name : nil
        }.sorted()
    }

    var appLogger: AppLogger {
        get {
            if let existing = storage[LoggerServiceKey.self] {
                return existing
            }

            let created = AppLogger(logger: logger)
            storage[LoggerServiceKey.self] = created
            return created
        }
        set {
            storage[LoggerServiceKey.self] = newValue
        }
    }

    var telemetryService: TelemetryIngestionService {
        get {
            if let existing = storage[TelemetryServiceKey.self] {
                return existing
            }

            disallowNoOpFallback("telemetryService")
            let created = TelemetryIngestionService(writer: NoOpEventWriter())
            storage[TelemetryServiceKey.self] = created
            return created
        }
        set {
            storage[TelemetryServiceKey.self] = newValue
        }
    }

    var auditService: AuditTrailService {
        get {
            if let existing = storage[AuditServiceKey.self] {
                return existing
            }

            disallowNoOpFallback("auditService")
            let created = AuditTrailService(writer: NoOpAuditWriter())
            storage[AuditServiceKey.self] = created
            return created
        }
        set {
            storage[AuditServiceKey.self] = newValue
        }
    }

    var errorMapper: ErrorMapper {
        get {
            if let existing = storage[ErrorMapperStorageKey.self] {
                return existing
            }

            let created = ErrorMapper()
            storage[ErrorMapperStorageKey.self] = created
            return created
        }
        set {
            storage[ErrorMapperStorageKey.self] = newValue
        }
    }

    var eventWriter: (any EventWriter)? {
        get {
            storage[EventWriterStorageKey.self]
        }
        set {
            storage[EventWriterStorageKey.self] = newValue
        }
    }

    var auditWriter: (any AuditWriter)? {
        get {
            storage[AuditWriterStorageKey.self]
        }
        set {
            storage[AuditWriterStorageKey.self] = newValue
        }
    }

    var requestTraceWriter: (any RequestTraceWriter)? {
        get {
            storage[RequestTraceWriterStorageKey.self]
        }
        set {
            storage[RequestTraceWriterStorageKey.self] = newValue
        }
    }

    var errorEventWriter: (any ErrorEventWriter)? {
        get {
            storage[ErrorEventWriterStorageKey.self]
        }
        set {
            storage[ErrorEventWriterStorageKey.self] = newValue
        }
    }

    var telemetryIngestionAttemptWriter: (any TelemetryIngestionAttemptWriter)? {
        get {
            storage[TelemetryIngestionAttemptWriterStorageKey.self]
        }
        set {
            storage[TelemetryIngestionAttemptWriterStorageKey.self] = newValue
        }
    }

    var telemetryOperationsReporter: (any TelemetryOperationsReporting)? {
        get {
            storage[TelemetryOperationsReporterStorageKey.self]
        }
        set {
            storage[TelemetryOperationsReporterStorageKey.self] = newValue
        }
    }

    var alertNotificationDeliverer: (any AlertNotificationDelivering) {
        get {
            if let existing = storage[AlertNotificationDelivererStorageKey.self] {
                return existing
            }

            disallowNoOpFallback("alertNotificationDeliverer")
            let created = NoOpAlertNotificationDeliverer()
            storage[AlertNotificationDelivererStorageKey.self] = created
            return created
        }
        set {
            storage[AlertNotificationDelivererStorageKey.self] = newValue
        }
    }
}
