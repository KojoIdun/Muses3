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

extension Application {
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

            let created = TelemetryIngestionService(
                writer: InMemoryEventWriter(),
                logger: appLogger,
                samplingPolicy: .always
            )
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

            let created = AuditTrailService(writer: InMemoryAuditWriter())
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

    var eventWriter: any EventWriter {
        get {
            if let existing = storage[EventWriterStorageKey.self] {
                return existing
            }

            let created = InMemoryEventWriter()
            storage[EventWriterStorageKey.self] = created
            return created
        }
        set {
            storage[EventWriterStorageKey.self] = newValue
        }
    }

    var auditWriter: any AuditWriter {
        get {
            if let existing = storage[AuditWriterStorageKey.self] {
                return existing
            }

            let created = InMemoryAuditWriter()
            storage[AuditWriterStorageKey.self] = created
            return created
        }
        set {
            storage[AuditWriterStorageKey.self] = newValue
        }
    }
}
