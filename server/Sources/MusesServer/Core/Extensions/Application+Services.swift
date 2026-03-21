<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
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

    var telemetryService: TelemetryIngestionService? {
        get {
            storage[TelemetryServiceKey.self]
        }
        set {
            storage[TelemetryServiceKey.self] = newValue
        }
    }

    var auditService: AuditTrailService? {
        get {
            storage[AuditServiceKey.self]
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
=======
import Vapor

private struct LoggerServiceKey: StorageKey { typealias Value = AppLogger }
private struct TelemetryServiceKey: StorageKey { typealias Value = TelemetryIngestionService }
private struct AuditServiceKey: StorageKey { typealias Value = AuditTrailService }
private struct ErrorMapperKey: StorageKey { typealias Value = ErrorMapper }
private struct EventWriterKey: StorageKey { typealias Value = any EventWriter }
private struct AuditWriterKey: StorageKey { typealias Value = any AuditWriter }

extension Application {
    var appLogger: AppLogger {
        get { storage[LoggerServiceKey.self]! }
        set { storage[LoggerServiceKey.self] = newValue }
    }

    var telemetryService: TelemetryIngestionService {
        get { storage[TelemetryServiceKey.self]! }
        set { storage[TelemetryServiceKey.self] = newValue }
    }

    var auditService: AuditTrailService {
        get { storage[AuditServiceKey.self]! }
        set { storage[AuditServiceKey.self] = newValue }
    }

    var errorMapper: ErrorMapper {
        get { storage[ErrorMapperKey.self]! }
        set { storage[ErrorMapperKey.self] = newValue }
    }

    var eventWriter: any EventWriter {
        get { storage[EventWriterKey.self]! }
        set { storage[EventWriterKey.self] = newValue }
    }

    var auditWriter: any AuditWriter {
        get { storage[AuditWriterKey.self]! }
        set { storage[AuditWriterKey.self] = newValue }
>>>>>>> ArchitectureRestructuring
    }
}
