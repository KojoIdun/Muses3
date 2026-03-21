import Vapor // Needed because these computed properties hang off Vapor's Application type.

private enum AppLoggerStorageKey: StorageKey {
    typealias Value = AppLogger
}

private enum ErrorMapperStorageKey: StorageKey {
    typealias Value = ErrorMapper
}

extension Application {
    var appLogger: AppLogger {
        get {
            if let existing = storage[AppLoggerStorageKey.self] {
                return existing
            }

            let created = AppLogger(base: logger)
            storage[AppLoggerStorageKey.self] = created
            return created
        }
        set {
            storage[AppLoggerStorageKey.self] = newValue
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
}
