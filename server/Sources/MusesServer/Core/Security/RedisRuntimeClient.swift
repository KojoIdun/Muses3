import Foundation

struct RedisRuntimeEndpoint: Hashable, Sendable {
    let host: String
    let port: Int
    let username: String?
    let password: String?
    let database: Int
    let connectTimeout: TimeInterval
    let readTimeout: TimeInterval
    let writeTimeout: TimeInterval

    static let defaultConnectTimeout: TimeInterval = 2
    static let defaultReadTimeout: TimeInterval = 2
    static let defaultWriteTimeout: TimeInterval = 2

    init(
        host: String,
        port: Int,
        username: String?,
        password: String?,
        database: Int,
        connectTimeout: TimeInterval = defaultConnectTimeout,
        readTimeout: TimeInterval = defaultReadTimeout,
        writeTimeout: TimeInterval = defaultWriteTimeout
    ) {
        self.host = host
        self.port = port
        self.username = username
        self.password = password
        self.database = database
        self.connectTimeout = max(0.1, connectTimeout)
        self.readTimeout = max(0.1, readTimeout)
        self.writeTimeout = max(0.1, writeTimeout)
    }

    static func parse(
        url rawURL: String,
        connectTimeout: TimeInterval = defaultConnectTimeout,
        readTimeout: TimeInterval = defaultReadTimeout,
        writeTimeout: TimeInterval = defaultWriteTimeout
    ) throws -> RedisRuntimeEndpoint {
        guard let components = URLComponents(string: rawURL) else {
            throw RedisRuntimeClientError.invalidURL(rawURL)
        }

        let scheme = components.scheme?.lowercased() ?? ""
        guard scheme == "redis" else {
            throw RedisRuntimeClientError.unsupportedScheme(scheme)
        }

        guard let host = components.host, host.isEmpty == false else {
            throw RedisRuntimeClientError.missingHost
        }

        let port = components.port ?? 6379
        if port <= 0 {
            throw RedisRuntimeClientError.invalidPort(port)
        }

        let user = components.user?.trimmingCharacters(in: .whitespacesAndNewlines)
        let password = components.password?.trimmingCharacters(in: .whitespacesAndNewlines)

        let path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let database = Int(path) ?? 0
        if database < 0 {
            throw RedisRuntimeClientError.invalidDatabase(database)
        }

        return RedisRuntimeEndpoint(
            host: host,
            port: port,
            username: user?.isEmpty == true ? nil : user,
            password: password?.isEmpty == true ? nil : password,
            database: database,
            connectTimeout: connectTimeout,
            readTimeout: readTimeout,
            writeTimeout: writeTimeout
        )
    }
}

enum RedisRuntimeClientError: Error, Equatable, Sendable {
    case invalidURL(String)
    case unsupportedScheme(String)
    case missingHost
    case invalidPort(Int)
    case invalidDatabase(Int)
    case connectionFailed(String)
    case readFailed
    case writeFailed
    case protocolError(String)
    case serverError(String)
    case invalidInteger(String)
    case endpointCoolingDown(Int)
}

enum RedisRESPValue: Sendable, Equatable {
    case simpleString(String)
    case error(String)
    case integer(Int)
    case bulkString(String?)
    case array([RedisRESPValue]?)
}

final class RedisSocket {
    private var inputStream: InputStream?
    private var outputStream: OutputStream?

    private let host: String
    private let port: Int
    private let connectTimeout: TimeInterval
    private let readTimeout: TimeInterval
    private let writeTimeout: TimeInterval

    init(
        host: String,
        port: Int,
        connectTimeout: TimeInterval,
        readTimeout: TimeInterval,
        writeTimeout: TimeInterval
    ) {
        self.host = host
        self.port = port
        self.connectTimeout = connectTimeout
        self.readTimeout = readTimeout
        self.writeTimeout = writeTimeout
    }

    var isConnected: Bool {
        guard let inputStream, let outputStream else {
            return false
        }
        return inputStream.streamStatus == .open && outputStream.streamStatus == .open
    }

    func connect() throws {
        if isConnected {
            return
        }

        closeConnection()

        var read: Unmanaged<CFReadStream>?
        var write: Unmanaged<CFWriteStream>?
        CFStreamCreatePairWithSocketToHost(
            nil,
            host as CFString,
            UInt32(port),
            &read,
            &write
        )

        guard let readStream = read?.takeRetainedValue(),
              let writeStream = write?.takeRetainedValue()
        else {
            throw RedisRuntimeClientError.connectionFailed("stream_create_failed")
        }

        let input = readStream as InputStream
        let output = writeStream as OutputStream

        input.open()
        output.open()

        let deadline = Date().addingTimeInterval(connectTimeout)
        while Date() < deadline {
            if input.streamStatus == .open && output.streamStatus == .open {
                inputStream = input
                outputStream = output
                return
            }
            if input.streamStatus == .error || output.streamStatus == .error {
                closeConnection()
                throw RedisRuntimeClientError.connectionFailed("stream_open_failed")
            }
            Thread.sleep(forTimeInterval: 0.01)
        }

        closeConnection()
        throw RedisRuntimeClientError.connectionFailed("connect_timeout")
    }

    func closeConnection() {
        inputStream?.close()
        outputStream?.close()
        inputStream = nil
        outputStream = nil
    }

    func send(command: [String]) throws {
        guard let outputStream else {
            throw RedisRuntimeClientError.writeFailed
        }

        let data = try RedisSocket.encode(command: command)
        try data.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.bindMemory(to: UInt8.self).baseAddress else {
                throw RedisRuntimeClientError.writeFailed
            }

            var sent = 0
            let deadline = Date().addingTimeInterval(writeTimeout)
            while sent < data.count {
                if Date() > deadline {
                    throw RedisRuntimeClientError.writeFailed
                }

                let result = outputStream.write(baseAddress + sent, maxLength: data.count - sent)
                if result < 0 {
                    throw RedisRuntimeClientError.writeFailed
                }
                if result == 0 {
                    Thread.sleep(forTimeInterval: 0.005)
                    continue
                }
                sent += result
            }
        }
    }

    func readRESP() throws -> RedisRESPValue {
        let typeByte = try readByte()
        switch Character(UnicodeScalar(typeByte)) {
        case "+":
            return .simpleString(try readLine())
        case "-":
            return .error(try readLine())
        case ":":
            let raw = try readLine()
            guard let value = Int(raw) else {
                throw RedisRuntimeClientError.invalidInteger(raw)
            }
            return .integer(value)
        case "$":
            let rawLength = try readLine()
            guard let length = Int(rawLength) else {
                throw RedisRuntimeClientError.invalidInteger(rawLength)
            }
            if length == -1 {
                return .bulkString(nil)
            }
            let bytes = try readExact(length)
            _ = try readExact(2)
            let value = String(decoding: bytes, as: UTF8.self)
            return .bulkString(value)
        case "*":
            let rawLength = try readLine()
            guard let length = Int(rawLength) else {
                throw RedisRuntimeClientError.invalidInteger(rawLength)
            }
            if length == -1 {
                return .array(nil)
            }

            var values: [RedisRESPValue] = []
            values.reserveCapacity(length)
            for _ in 0..<length {
                values.append(try readRESP())
            }
            return .array(values)
        default:
            throw RedisRuntimeClientError.protocolError("unsupported_resp_type")
        }
    }

    private func readByte() throws -> UInt8 {
        let bytes = try readExact(1)
        guard let byte = bytes.first else {
            throw RedisRuntimeClientError.readFailed
        }
        return byte
    }

    private func readLine() throws -> String {
        var bytes: [UInt8] = []
        let deadline = Date().addingTimeInterval(readTimeout)

        while Date() <= deadline {
            let byte = try readByteWithDeadline(deadline: deadline)
            bytes.append(byte)
            if bytes.count >= 2,
               bytes[bytes.count - 2] == 13,
               bytes[bytes.count - 1] == 10
            {
                bytes.removeLast(2)
                return String(decoding: bytes, as: UTF8.self)
            }
        }

        throw RedisRuntimeClientError.readFailed
    }

    private func readExact(_ length: Int) throws -> [UInt8] {
        var buffer = [UInt8](repeating: 0, count: length)
        var offset = 0
        let deadline = Date().addingTimeInterval(readTimeout)

        while offset < length {
            if Date() > deadline {
                throw RedisRuntimeClientError.readFailed
            }

            let count = try readIntoBuffer(
                buffer: &buffer,
                offset: offset,
                length: length - offset,
                deadline: deadline
            )
            if count == 0 {
                Thread.sleep(forTimeInterval: 0.005)
                continue
            }
            offset += count
        }

        return buffer
    }

    private func readByteWithDeadline(deadline: Date) throws -> UInt8 {
        var byte: UInt8 = 0
        while Date() <= deadline {
            var single = [UInt8](repeating: 0, count: 1)
            let count = try readIntoBuffer(buffer: &single, offset: 0, length: 1, deadline: deadline)
            if count == 1 {
                byte = single[0]
                return byte
            }
            Thread.sleep(forTimeInterval: 0.005)
        }
        throw RedisRuntimeClientError.readFailed
    }

    private func readIntoBuffer(
        buffer: inout [UInt8],
        offset: Int,
        length: Int,
        deadline: Date
    ) throws -> Int {
        guard let inputStream else {
            throw RedisRuntimeClientError.readFailed
        }

        while inputStream.hasBytesAvailable == false {
            if Date() > deadline {
                throw RedisRuntimeClientError.readFailed
            }
            if inputStream.streamStatus == .atEnd {
                throw RedisRuntimeClientError.readFailed
            }
            if inputStream.streamStatus == .error {
                throw RedisRuntimeClientError.readFailed
            }
            Thread.sleep(forTimeInterval: 0.005)
        }

        let count = buffer.withUnsafeMutableBufferPointer { pointer -> Int in
            guard let base = pointer.baseAddress else {
                return -1
            }
            return inputStream.read(base.advanced(by: offset), maxLength: length)
        }
        if count < 0 {
            throw RedisRuntimeClientError.readFailed
        }
        return count
    }

    private static func encode(command: [String]) throws -> Data {
        var payload = "*\(command.count)\r\n"
        for part in command {
            let bytes = Array(part.utf8)
            payload += "$\(bytes.count)\r\n"
            payload += part
            payload += "\r\n"
        }

        guard let data = payload.data(using: .utf8) else {
            throw RedisRuntimeClientError.writeFailed
        }
        return data
    }
}

actor RedisRuntimeClient {
    static let shared = RedisRuntimeClient()

    struct FailurePolicy: Equatable, Sendable {
        let consecutiveFailureThreshold: Int
        let cooldownSeconds: TimeInterval
        let maxCooldownSeconds: TimeInterval
        let cooldownBackoffMultiplier: Double
        let cooldownJitterRatio: Double

        static let `default` = FailurePolicy(
            consecutiveFailureThreshold: 3,
            cooldownSeconds: 5,
            maxCooldownSeconds: 60,
            cooldownBackoffMultiplier: 1.8,
            cooldownJitterRatio: 0.15
        )

        init(
            consecutiveFailureThreshold: Int,
            cooldownSeconds: TimeInterval,
            maxCooldownSeconds: TimeInterval = 60,
            cooldownBackoffMultiplier: Double = 1.8,
            cooldownJitterRatio: Double = 0.15
        ) {
            self.consecutiveFailureThreshold = max(0, consecutiveFailureThreshold)
            self.cooldownSeconds = max(0, cooldownSeconds)
            self.maxCooldownSeconds = max(cooldownSeconds, maxCooldownSeconds)
            self.cooldownBackoffMultiplier = max(1, cooldownBackoffMultiplier)
            self.cooldownJitterRatio = max(0, min(1, cooldownJitterRatio))
        }

        var isEnabled: Bool {
            consecutiveFailureThreshold > 0 && cooldownSeconds > 0
        }
    }

    struct EndpointHealthSnapshot: Equatable, Sendable {
        let consecutiveFailures: Int
        let totalFailures: Int
        let totalSuccesses: Int
        let cooldownActivationCount: Int
        let lastCooldownSeconds: Int
        let cooldownUntil: Date?
    }

    struct MaintenancePolicy: Equatable, Sendable {
        let idleSocketTTLSeconds: TimeInterval
        let healthRetentionTTLSeconds: TimeInterval
        let maxTrackedEndpoints: Int
        let eventHistoryLimit: Int

        static let `default` = MaintenancePolicy(
            idleSocketTTLSeconds: 120,
            healthRetentionTTLSeconds: 600,
            maxTrackedEndpoints: 5_000,
            eventHistoryLimit: 256
        )
    }

    struct RuntimeEvent: Equatable, Sendable {
        enum Kind: String, Sendable {
            case commandSuccess
            case commandFailure
            case endpointCoolingDown
            case socketPruned
            case healthPruned
            case endpointEvicted
        }

        let date: Date
        let endpointHost: String
        let endpointPort: Int
        let kind: Kind
        let command: String
        let detail: String
    }

    struct RuntimeEventQuery: Sendable {
        let limit: Int
        let kind: RuntimeEvent.Kind?
        let endpointHost: String?
        let endpointPort: Int?

        static let `default` = RuntimeEventQuery(
            limit: 50,
            kind: nil,
            endpointHost: nil,
            endpointPort: nil
        )
    }

    struct RuntimeSnapshot: Equatable, Sendable {
        let activeSocketCount: Int
        let trackedEndpointCount: Int
        let coolingDownEndpointCount: Int
        let totalSuccesses: Int
        let totalFailures: Int
        let totalCooldownActivations: Int
        let eventCount: Int
    }

    struct EndpointScore: Equatable, Sendable {
        let host: String
        let port: Int
        let score: Double
        let totalSuccesses: Int
        let totalFailures: Int
        let cooldownActivationCount: Int
        let coolingDown: Bool
    }

    struct RuntimeStabilityReport: Equatable, Sendable {
        let generatedAt: Date
        let endpointCount: Int
        let unstableEndpointCount: Int
        let coolingDownEndpointCount: Int
        let aggregateRiskScore: Double
        let highestRiskEndpoint: EndpointScore?
        let summaryLine: String
    }

    struct CommandAttemptRecord: Equatable, Sendable {
        let endpointHost: String
        let endpointPort: Int
        let success: Bool
        let errorDescription: String?
        let durationMs: Int
    }

    struct MultiEndpointCommandResult: Equatable, Sendable {
        let command: String
        let succeededEndpointHost: String
        let succeededEndpointPort: Int
        let attempts: [CommandAttemptRecord]
        let totalDurationMs: Int
    }

    private struct EndpointHealth: Sendable {
        var consecutiveFailures: Int
        var totalFailures: Int
        var totalSuccesses: Int
        var cooldownActivationCount: Int
        var lastCooldownDuration: TimeInterval
        var lastFailureAt: Date?
        var cooldownUntil: Date?

        static let empty = EndpointHealth(
            consecutiveFailures: 0,
            totalFailures: 0,
            totalSuccesses: 0,
            cooldownActivationCount: 0,
            lastCooldownDuration: 0,
            lastFailureAt: nil,
            cooldownUntil: nil
        )
    }

    private let failurePolicy: FailurePolicy
    private let maintenancePolicy: MaintenancePolicy
    private var sockets: [RedisRuntimeEndpoint: RedisSocket] = [:]
    private var endpointHealth: [RedisRuntimeEndpoint: EndpointHealth] = [:]
    private var endpointLastUsedAt: [RedisRuntimeEndpoint: Date] = [:]
    private var runtimeEvents: [RuntimeEvent] = []

    init(
        failurePolicy: FailurePolicy = .default,
        maintenancePolicy: MaintenancePolicy = .default
    ) {
        self.failurePolicy = failurePolicy
        self.maintenancePolicy = maintenancePolicy
    }

    func incr(key: String, endpoint: RedisRuntimeEndpoint) async throws -> Int {
        try await integerCommand(["INCR", key], endpoint: endpoint)
    }

    func expire(key: String, seconds: Int, endpoint: RedisRuntimeEndpoint) async throws -> Int {
        try await integerCommand(["EXPIRE", key, String(max(1, seconds))], endpoint: endpoint)
    }

    func ttl(key: String, endpoint: RedisRuntimeEndpoint) async throws -> Int {
        try await integerCommand(["TTL", key], endpoint: endpoint)
    }

    func del(key: String, endpoint: RedisRuntimeEndpoint) async throws -> Int {
        try await integerCommand(["DEL", key], endpoint: endpoint)
    }

    func ping(endpoint: RedisRuntimeEndpoint) async throws -> Bool {
        let response = try await command(["PING"], endpoint: endpoint)
        switch response {
        case .simpleString(let value):
            return value.uppercased() == "PONG"
        case .bulkString(let value):
            return value?.uppercased() == "PONG"
        default:
            return false
        }
    }

    func setEx(key: String, value: String, seconds: Int, endpoint: RedisRuntimeEndpoint) async throws {
        let response = try await command(["SET", key, value, "EX", String(max(1, seconds))], endpoint: endpoint)
        switch response {
        case .simpleString(let value) where value.uppercased() == "OK":
            return
        default:
            throw RedisRuntimeClientError.protocolError("set_failed")
        }
    }

    func eval(
        script: String,
        keys: [String],
        args: [String],
        endpoint: RedisRuntimeEndpoint
    ) async throws -> [Int] {
        let response = try await command(
            ["EVAL", script, String(keys.count)] + keys + args,
            endpoint: endpoint
        )
        return try parseIntegerArrayResponse(response)
    }

    func commandWithFallback(
        _ command: [String],
        endpoints: [RedisRuntimeEndpoint],
        maxAttemptsPerEndpoint: Int = 1
    ) async throws -> (RedisRESPValue, MultiEndpointCommandResult) {
        guard command.isEmpty == false else {
            throw RedisRuntimeClientError.protocolError("empty_command")
        }
        guard endpoints.isEmpty == false else {
            throw RedisRuntimeClientError.protocolError("missing_endpoints")
        }

        let startedAt = Date()
        let boundedAttempts = max(1, min(maxAttemptsPerEndpoint, 3))
        var attempts: [CommandAttemptRecord] = []
        var lastError: Error?

        for endpoint in endpoints {
            for _ in 0..<boundedAttempts {
                let attemptStartedAt = Date()
                do {
                    let response = try await self.command(command, endpoint: endpoint)
                    let durationMs = max(0, Int(Date().timeIntervalSince(attemptStartedAt) * 1_000))
                    attempts.append(
                        CommandAttemptRecord(
                            endpointHost: endpoint.host,
                            endpointPort: endpoint.port,
                            success: true,
                            errorDescription: nil,
                            durationMs: durationMs
                        )
                    )
                    let totalDurationMs = max(0, Int(Date().timeIntervalSince(startedAt) * 1_000))
                    let result = MultiEndpointCommandResult(
                        command: command.first ?? "unknown",
                        succeededEndpointHost: endpoint.host,
                        succeededEndpointPort: endpoint.port,
                        attempts: attempts,
                        totalDurationMs: totalDurationMs
                    )
                    return (response, result)
                } catch {
                    lastError = error
                    let durationMs = max(0, Int(Date().timeIntervalSince(attemptStartedAt) * 1_000))
                    attempts.append(
                        CommandAttemptRecord(
                            endpointHost: endpoint.host,
                            endpointPort: endpoint.port,
                            success: false,
                            errorDescription: String(describing: error),
                            durationMs: durationMs
                        )
                    )

                    if shouldRetryAcrossEndpoints(error: error) == false {
                        break
                    }
                }
            }
        }

        if let lastError {
            throw lastError
        }
        throw RedisRuntimeClientError.connectionFailed("multi_endpoint_command_failed")
    }

    func integerCommandWithFallback(
        _ command: [String],
        endpoints: [RedisRuntimeEndpoint],
        maxAttemptsPerEndpoint: Int = 1
    ) async throws -> (Int, MultiEndpointCommandResult) {
        let (response, result) = try await commandWithFallback(
            command,
            endpoints: endpoints,
            maxAttemptsPerEndpoint: maxAttemptsPerEndpoint
        )

        switch response {
        case .integer(let value):
            return (value, result)
        case .bulkString(let value):
            guard let value, let parsed = Int(value) else {
                throw RedisRuntimeClientError.invalidInteger(value ?? "nil")
            }
            return (parsed, result)
        default:
            throw RedisRuntimeClientError.protocolError("expected_integer")
        }
    }

    func evalShaWithFallback(
        sha: String,
        keys: [String],
        args: [String],
        endpoints: [RedisRuntimeEndpoint],
        maxAttemptsPerEndpoint: Int = 1
    ) async throws -> ([Int], MultiEndpointCommandResult) {
        let command = ["EVALSHA", sha, String(keys.count)] + keys + args
        let (response, result) = try await commandWithFallback(
            command,
            endpoints: endpoints,
            maxAttemptsPerEndpoint: maxAttemptsPerEndpoint
        )
        let parsed = try parseIntegerArrayResponse(response)
        return (parsed, result)
    }

    func commandAttemptMetadata(
        _ result: MultiEndpointCommandResult
    ) -> [String: String] {
        var metadata: [String: String] = [
            "redis_runtime_command": result.command,
            "redis_runtime_command_total_duration_ms": String(result.totalDurationMs),
            "redis_runtime_command_attempt_count": String(result.attempts.count),
            "redis_runtime_command_succeeded_endpoint": "\(result.succeededEndpointHost):\(result.succeededEndpointPort)"
        ]

        for (index, attempt) in result.attempts.prefix(8).enumerated() {
            metadata["redis_runtime_command_attempt_\(index)_endpoint"] = "\(attempt.endpointHost):\(attempt.endpointPort)"
            metadata["redis_runtime_command_attempt_\(index)_success"] = attempt.success ? "true" : "false"
            metadata["redis_runtime_command_attempt_\(index)_duration_ms"] = String(attempt.durationMs)
            if let errorDescription = attempt.errorDescription {
                metadata["redis_runtime_command_attempt_\(index)_error"] = errorDescription
            }
        }

        if result.attempts.count > 8 {
            metadata["redis_runtime_command_attempts_truncated"] = "true"
        }

        return metadata
    }

    func commandAttemptSummary(
        _ result: MultiEndpointCommandResult
    ) -> String {
        let failedAttempts = result.attempts.filter { $0.success == false }.count
        let successfulAttempts = result.attempts.count - failedAttempts
        return """
        command=\(result.command) \
        succeeded_endpoint=\(result.succeededEndpointHost):\(result.succeededEndpointPort) \
        attempts=\(result.attempts.count) \
        successful_attempts=\(successfulAttempts) \
        failed_attempts=\(failedAttempts) \
        total_duration_ms=\(result.totalDurationMs)
        """
    }

    func scriptLoad(
        script: String,
        endpoint: RedisRuntimeEndpoint
    ) async throws -> String {
        let response = try await command(
            ["SCRIPT", "LOAD", script],
            endpoint: endpoint
        )
        return try parseBulkStringResponse(response)
    }

    func evalSha(
        sha: String,
        keys: [String],
        args: [String],
        endpoint: RedisRuntimeEndpoint
    ) async throws -> [Int] {
        let response = try await command(
            ["EVALSHA", sha, String(keys.count)] + keys + args,
            endpoint: endpoint
        )
        return try parseIntegerArrayResponse(response)
    }

    private func integerCommand(_ command: [String], endpoint: RedisRuntimeEndpoint) async throws -> Int {
        let response = try await self.command(command, endpoint: endpoint)
        switch response {
        case .integer(let value):
            return value
        case .bulkString(let value):
            if let value, let intValue = Int(value) {
                return intValue
            }
            throw RedisRuntimeClientError.invalidInteger(value ?? "nil")
        default:
            throw RedisRuntimeClientError.protocolError("expected_integer")
        }
    }

    private func shouldRetryAcrossEndpoints(error: any Error) -> Bool {
        guard let runtimeError = error as? RedisRuntimeClientError else {
            return true
        }

        switch runtimeError {
        case .protocolError:
            return false
        case .invalidInteger:
            return false
        case .unsupportedScheme,
             .invalidURL,
             .missingHost,
             .invalidPort,
             .invalidDatabase:
            return false
        case .endpointCoolingDown,
             .connectionFailed,
             .readFailed,
             .writeFailed,
             .serverError:
            return true
        }
    }

    private func command(_ command: [String], endpoint: RedisRuntimeEndpoint) async throws -> RedisRESPValue {
        performMaintenanceIfNeeded(now: Date())

        if let cooldownRemaining = cooldownRemainingSeconds(endpoint: endpoint) {
            recordEvent(
                endpoint: endpoint,
                kind: .endpointCoolingDown,
                command: command.first ?? "unknown",
                detail: "cooldown_remaining=\(cooldownRemaining)"
            )
            throw RedisRuntimeClientError.endpointCoolingDown(cooldownRemaining)
        }

        let socket = try connection(for: endpoint)
        do {
            try socket.send(command: command)
            let response = try socket.readRESP()
            if case .error(let serverError) = response {
                throw RedisRuntimeClientError.serverError(serverError)
            }
            recordSuccess(endpoint: endpoint)
            touchEndpoint(endpoint)
            recordEvent(
                endpoint: endpoint,
                kind: .commandSuccess,
                command: command.first ?? "unknown",
                detail: "ok"
            )
            return response
        } catch {
            socket.closeConnection()
            sockets[endpoint] = nil
            recordFailure(endpoint: endpoint)
            touchEndpoint(endpoint)
            recordEvent(
                endpoint: endpoint,
                kind: .commandFailure,
                command: command.first ?? "unknown",
                detail: String(describing: error)
            )
            throw error
        }
    }

    private func parseIntegerArrayResponse(
        _ response: RedisRESPValue
    ) throws -> [Int] {
        guard case .array(let payload) = response,
              let payload
        else {
            throw RedisRuntimeClientError.protocolError("expected_array_response")
        }

        var parsed: [Int] = []
        parsed.reserveCapacity(payload.count)
        for value in payload {
            switch value {
            case .integer(let integerValue):
                parsed.append(integerValue)
            case .bulkString(let maybeValue):
                guard let maybeValue, let integerValue = Int(maybeValue) else {
                    throw RedisRuntimeClientError.protocolError("expected_integer_bulk_value")
                }
                parsed.append(integerValue)
            default:
                throw RedisRuntimeClientError.protocolError("expected_integer_array_element")
            }
        }
        return parsed
    }

    private func parseBulkStringResponse(
        _ response: RedisRESPValue
    ) throws -> String {
        switch response {
        case .bulkString(let maybeValue):
            guard let maybeValue, maybeValue.isEmpty == false else {
                throw RedisRuntimeClientError.protocolError("expected_non_empty_bulk_string")
            }
            return maybeValue
        case .simpleString(let value):
            guard value.isEmpty == false else {
                throw RedisRuntimeClientError.protocolError("expected_non_empty_simple_string")
            }
            return value
        default:
            throw RedisRuntimeClientError.protocolError("expected_string_response")
        }
    }

    private func connection(for endpoint: RedisRuntimeEndpoint) throws -> RedisSocket {
        if let cached = sockets[endpoint], cached.isConnected {
            touchEndpoint(endpoint)
            return cached
        }

        let socket = RedisSocket(
            host: endpoint.host,
            port: endpoint.port,
            connectTimeout: endpoint.connectTimeout,
            readTimeout: endpoint.readTimeout,
            writeTimeout: endpoint.writeTimeout
        )
        try socket.connect()
        try performHandshake(on: socket, endpoint: endpoint)
        sockets[endpoint] = socket
        touchEndpoint(endpoint)
        return socket
    }

    func endpointHealthSnapshot(
        endpoint: RedisRuntimeEndpoint
    ) -> EndpointHealthSnapshot {
        performMaintenanceIfNeeded(now: Date())
        let health = normalizedHealth(endpointHealth[endpoint] ?? .empty)
        return EndpointHealthSnapshot(
            consecutiveFailures: health.consecutiveFailures,
            totalFailures: health.totalFailures,
            totalSuccesses: health.totalSuccesses,
            cooldownActivationCount: health.cooldownActivationCount,
            lastCooldownSeconds: max(0, Int(health.lastCooldownDuration.rounded())),
            cooldownUntil: health.cooldownUntil
        )
    }

    func runtimeSnapshot() -> RuntimeSnapshot {
        performMaintenanceIfNeeded(now: Date())

        var totalSuccesses = 0
        var totalFailures = 0
        var coolingDownEndpoints = 0
        var cooldownActivations = 0

        for endpoint in endpointHealth.keys {
            let health = normalizedHealth(endpointHealth[endpoint] ?? .empty)
            endpointHealth[endpoint] = health
            totalSuccesses += health.totalSuccesses
            totalFailures += health.totalFailures
            cooldownActivations += health.cooldownActivationCount
            if let cooldownUntil = health.cooldownUntil, cooldownUntil > Date() {
                coolingDownEndpoints += 1
            }
        }

        return RuntimeSnapshot(
            activeSocketCount: sockets.count,
            trackedEndpointCount: endpointHealth.count,
            coolingDownEndpointCount: coolingDownEndpoints,
            totalSuccesses: totalSuccesses,
            totalFailures: totalFailures,
            totalCooldownActivations: cooldownActivations,
            eventCount: runtimeEvents.count
        )
    }

    func endpointScores(limit: Int = 20) -> [EndpointScore] {
        performMaintenanceIfNeeded(now: Date())
        let bounded = max(1, min(limit, maintenancePolicy.maxTrackedEndpoints))
        let now = Date()

        let scored = endpointHealth.keys.map { endpoint -> EndpointScore in
            let health = normalizedHealth(endpointHealth[endpoint] ?? .empty)
            endpointHealth[endpoint] = health
            let score = computeEndpointScore(health: health)
            let coolingDown = health.cooldownUntil.map { $0 > now } ?? false
            return EndpointScore(
                host: endpoint.host,
                port: endpoint.port,
                score: score,
                totalSuccesses: health.totalSuccesses,
                totalFailures: health.totalFailures,
                cooldownActivationCount: health.cooldownActivationCount,
                coolingDown: coolingDown
            )
        }

        return Array(
            scored.sorted { lhs, rhs in
                if lhs.score != rhs.score {
                    return lhs.score > rhs.score
                }
                if lhs.totalFailures != rhs.totalFailures {
                    return lhs.totalFailures > rhs.totalFailures
                }
                if lhs.host != rhs.host {
                    return lhs.host < rhs.host
                }
                return lhs.port < rhs.port
            }
            .prefix(bounded)
        )
    }

    func runtimeStabilityReport(
        riskThreshold: Double = 0.45,
        limit: Int = 20
    ) -> RuntimeStabilityReport {
        performMaintenanceIfNeeded(now: Date())
        let scores = endpointScores(limit: limit)
        let endpointCount = scores.count
        let unstableCount = scores.filter { $0.score >= riskThreshold }.count
        let coolingDownCount = scores.filter(\.coolingDown).count
        let aggregateRisk = aggregateRiskScore(scores)
        let highestRisk = scores.first
        let summary = buildStabilitySummary(
            endpointCount: endpointCount,
            unstableCount: unstableCount,
            coolingDownCount: coolingDownCount,
            aggregateRisk: aggregateRisk,
            highestRisk: highestRisk
        )

        return RuntimeStabilityReport(
            generatedAt: Date(),
            endpointCount: endpointCount,
            unstableEndpointCount: unstableCount,
            coolingDownEndpointCount: coolingDownCount,
            aggregateRiskScore: aggregateRisk,
            highestRiskEndpoint: highestRisk,
            summaryLine: summary
        )
    }

    func endpointScoreSummary(
        limit: Int = 20,
        minimumScore: Double = 0.0
    ) -> [String] {
        let boundedMinimum = max(0, min(1, minimumScore))
        return endpointScores(limit: limit)
            .filter { $0.score >= boundedMinimum }
            .map { score in
                let percent = Int((score.score * 100).rounded())
                return """
                endpoint=\(score.host):\(score.port) \
                risk=\(percent)% \
                successes=\(score.totalSuccesses) \
                failures=\(score.totalFailures) \
                cooldowns=\(score.cooldownActivationCount) \
                cooling_down=\(score.coolingDown)
                """
            }
    }

    func recentEvents(limit: Int = 50) -> [RuntimeEvent] {
        performMaintenanceIfNeeded(now: Date())
        let bounded = max(1, min(limit, maintenancePolicy.eventHistoryLimit))
        return Array(runtimeEvents.suffix(bounded))
    }

    func queryEvents(
        _ query: RuntimeEventQuery = .default
    ) -> [RuntimeEvent] {
        performMaintenanceIfNeeded(now: Date())
        let bounded = max(1, min(query.limit, maintenancePolicy.eventHistoryLimit))

        let filtered = runtimeEvents.filter { event in
            if let kind = query.kind, event.kind != kind {
                return false
            }
            if let endpointHost = query.endpointHost, event.endpointHost != endpointHost {
                return false
            }
            if let endpointPort = query.endpointPort, event.endpointPort != endpointPort {
                return false
            }
            return true
        }

        return Array(filtered.suffix(bounded))
    }

    func clearEventHistory() {
        runtimeEvents = []
    }

    func closeAllConnections() {
        let endpoints = Array(sockets.keys)
        for endpoint in endpoints {
            sockets[endpoint]?.closeConnection()
            sockets[endpoint] = nil
            recordEvent(
                endpoint: endpoint,
                kind: .socketPruned,
                command: "maintenance",
                detail: "close_all_connections"
            )
        }
    }

    func endpointSummary(
        endpoint: RedisRuntimeEndpoint
    ) -> String {
        performMaintenanceIfNeeded(now: Date())
        let health = normalizedHealth(endpointHealth[endpoint] ?? .empty)
        let activeSocket = sockets[endpoint]?.isConnected == true
        let cooldownSeconds: Int
        if let cooldown = health.cooldownUntil {
            cooldownSeconds = max(0, Int(ceil(cooldown.timeIntervalSinceNow)))
        } else {
            cooldownSeconds = 0
        }
        let lastUsed = endpointLastUsedAt[endpoint] ?? .distantPast
        let secondsSinceLastUsed = max(0, Int(Date().timeIntervalSince(lastUsed)))
        return """
        endpoint=\\(endpoint.host):\\(endpoint.port) \
        socket_active=\\(activeSocket) \
        cooldown_seconds=\\(cooldownSeconds) \
        total_successes=\\(health.totalSuccesses) \
        total_failures=\\(health.totalFailures) \
        seconds_since_last_used=\\(secondsSinceLastUsed)
        """
    }

    private func cooldownRemainingSeconds(
        endpoint: RedisRuntimeEndpoint
    ) -> Int? {
        let health = normalizedHealth(endpointHealth[endpoint] ?? .empty)
        endpointHealth[endpoint] = health

        guard let cooldownUntil = health.cooldownUntil else {
            return nil
        }

        let remaining = Int(ceil(cooldownUntil.timeIntervalSinceNow))
        guard remaining > 0 else {
            return nil
        }
        return remaining
    }

    private func recordSuccess(endpoint: RedisRuntimeEndpoint) {
        var health = normalizedHealth(endpointHealth[endpoint] ?? .empty)
        health.consecutiveFailures = 0
        health.totalSuccesses += 1
        endpointHealth[endpoint] = health
    }

    private func recordFailure(endpoint: RedisRuntimeEndpoint) {
        var health = normalizedHealth(endpointHealth[endpoint] ?? .empty)
        health.consecutiveFailures += 1
        health.totalFailures += 1
        health.lastFailureAt = Date()

        guard failurePolicy.isEnabled else {
            endpointHealth[endpoint] = health
            return
        }

        if health.consecutiveFailures >= failurePolicy.consecutiveFailureThreshold {
            let cooldown = computedCooldownSeconds(endpoint: endpoint, health: health)
            health.cooldownUntil = Date().addingTimeInterval(cooldown)
            health.cooldownActivationCount += 1
            health.lastCooldownDuration = cooldown
            health.consecutiveFailures = 0
        }
        endpointHealth[endpoint] = health
    }

    private func normalizedHealth(
        _ health: EndpointHealth
    ) -> EndpointHealth {
        guard let cooldownUntil = health.cooldownUntil else {
            return health
        }

        if cooldownUntil > Date() {
            return health
        }

        var normalized = health
        normalized.cooldownUntil = nil
        normalized.consecutiveFailures = 0
        return normalized
    }

    private func touchEndpoint(_ endpoint: RedisRuntimeEndpoint) {
        endpointLastUsedAt[endpoint] = Date()
    }

    private func recordEvent(
        endpoint: RedisRuntimeEndpoint,
        kind: RuntimeEvent.Kind,
        command: String,
        detail: String
    ) {
        runtimeEvents.append(
            RuntimeEvent(
                date: Date(),
                endpointHost: endpoint.host,
                endpointPort: endpoint.port,
                kind: kind,
                command: command,
                detail: detail
            )
        )

        let cap = max(32, maintenancePolicy.eventHistoryLimit)
        if runtimeEvents.count > cap {
            runtimeEvents = Array(runtimeEvents.suffix(cap))
        }
    }

    private func computedCooldownSeconds(
        endpoint: RedisRuntimeEndpoint,
        health: EndpointHealth
    ) -> TimeInterval {
        let base = max(0, failurePolicy.cooldownSeconds)
        guard base > 0 else {
            return 0
        }

        let strikeCount = max(0, health.cooldownActivationCount)
        let exponential = pow(failurePolicy.cooldownBackoffMultiplier, Double(strikeCount))
        let raw = base * exponential
        let capped = min(raw, failurePolicy.maxCooldownSeconds)

        guard failurePolicy.cooldownJitterRatio > 0 else {
            return capped
        }

        let jitterSeed = endpoint.host.hashValue ^ endpoint.port ^ strikeCount
        let normalized = Double(abs(jitterSeed % 1_000)) / 1_000.0
        let jitterFactor = 1.0 - failurePolicy.cooldownJitterRatio + (normalized * failurePolicy.cooldownJitterRatio * 2.0)
        return max(base, min(failurePolicy.maxCooldownSeconds, capped * jitterFactor))
    }

    private func computeEndpointScore(
        health: EndpointHealth
    ) -> Double {
        let successes = Double(health.totalSuccesses)
        let failures = Double(health.totalFailures)
        let cooldowns = Double(health.cooldownActivationCount)
        let volume = max(1, successes + failures)
        let failureRate = failures / volume
        let cooldownRate = cooldowns / volume
        let cooldownPenalty = min(1, cooldownRate * 2.0)
        let score = (failureRate * 0.7) + (cooldownPenalty * 0.3)
        return max(0, min(1, score))
    }

    private func aggregateRiskScore(
        _ scores: [EndpointScore]
    ) -> Double {
        guard scores.isEmpty == false else {
            return 0
        }

        let total = scores.reduce(0) { partial, score in
            partial + score.score
        }
        return max(0, min(1, total / Double(scores.count)))
    }

    private func buildStabilitySummary(
        endpointCount: Int,
        unstableCount: Int,
        coolingDownCount: Int,
        aggregateRisk: Double,
        highestRisk: EndpointScore?
    ) -> String {
        let aggregatePercent = Int((aggregateRisk * 100).rounded())
        if let highestRisk {
            let highestPercent = Int((highestRisk.score * 100).rounded())
            return """
            endpoints=\(endpointCount) \
            unstable=\(unstableCount) \
            cooling_down=\(coolingDownCount) \
            aggregate_risk=\(aggregatePercent)% \
            highest_risk=\(highestRisk.host):\(highestRisk.port)@\(highestPercent)%
            """
        }

        return """
        endpoints=\(endpointCount) \
        unstable=\(unstableCount) \
        cooling_down=\(coolingDownCount) \
        aggregate_risk=\(aggregatePercent)% \
        highest_risk=n/a
        """
    }

    private func performMaintenanceIfNeeded(now: Date) {
        pruneIdleSockets(now: now)
        pruneStaleHealth(now: now)
        enforceEndpointTrackingCap()
    }

    private func pruneIdleSockets(now: Date) {
        guard maintenancePolicy.idleSocketTTLSeconds > 0 else {
            return
        }

        var removalCandidates: [RedisRuntimeEndpoint] = []
        for endpoint in sockets.keys {
            let lastUsed = endpointLastUsedAt[endpoint] ?? .distantPast
            let idleDuration = now.timeIntervalSince(lastUsed)
            if idleDuration > maintenancePolicy.idleSocketTTLSeconds {
                removalCandidates.append(endpoint)
            }
        }

        for endpoint in removalCandidates {
            sockets[endpoint]?.closeConnection()
            sockets[endpoint] = nil
            recordEvent(
                endpoint: endpoint,
                kind: .socketPruned,
                command: "maintenance",
                detail: "idle_socket_ttl_exceeded"
            )
        }
    }

    private func pruneStaleHealth(now: Date) {
        guard maintenancePolicy.healthRetentionTTLSeconds > 0 else {
            return
        }

        var removalCandidates: [RedisRuntimeEndpoint] = []
        for endpoint in endpointHealth.keys {
            let health = normalizedHealth(endpointHealth[endpoint] ?? .empty)
            endpointHealth[endpoint] = health

            let referenceDate = endpointLastUsedAt[endpoint]
                ?? health.lastFailureAt
                ?? .distantPast

            let age = now.timeIntervalSince(referenceDate)
            if age > maintenancePolicy.healthRetentionTTLSeconds {
                let hasCooldown = health.cooldownUntil.map { $0 > now } ?? false
                if hasCooldown == false {
                    removalCandidates.append(endpoint)
                }
            }
        }

        for endpoint in removalCandidates {
            endpointHealth[endpoint] = nil
            endpointLastUsedAt[endpoint] = nil
            sockets[endpoint]?.closeConnection()
            sockets[endpoint] = nil
            recordEvent(
                endpoint: endpoint,
                kind: .healthPruned,
                command: "maintenance",
                detail: "health_retention_ttl_exceeded"
            )
        }
    }

    private func enforceEndpointTrackingCap() {
        let cap = max(100, maintenancePolicy.maxTrackedEndpoints)
        guard endpointHealth.count > cap else {
            return
        }

        let overflow = endpointHealth.count - cap
        let victims = endpointHealth.keys
            .map { endpoint -> (RedisRuntimeEndpoint, Date) in
                let lastUsed = endpointLastUsedAt[endpoint]
                    ?? endpointHealth[endpoint]?.lastFailureAt
                    ?? .distantPast
                return (endpoint, lastUsed)
            }
            .sorted { lhs, rhs in
                if lhs.1 != rhs.1 {
                    return lhs.1 < rhs.1
                }
                if lhs.0.host != rhs.0.host {
                    return lhs.0.host < rhs.0.host
                }
                return lhs.0.port < rhs.0.port
            }
            .prefix(overflow)

        for victim in victims {
            let endpoint = victim.0
            endpointHealth[endpoint] = nil
            endpointLastUsedAt[endpoint] = nil
            sockets[endpoint]?.closeConnection()
            sockets[endpoint] = nil
            recordEvent(
                endpoint: endpoint,
                kind: .endpointEvicted,
                command: "maintenance",
                detail: "max_tracked_endpoints_overflow"
            )
        }
    }

    private func performHandshake(
        on socket: RedisSocket,
        endpoint: RedisRuntimeEndpoint
    ) throws {
        if let password = endpoint.password {
            if let username = endpoint.username {
                try socket.send(command: ["AUTH", username, password])
            } else {
                try socket.send(command: ["AUTH", password])
            }
            let authReply = try socket.readRESP()
            guard case .simpleString(let authValue) = authReply, authValue.uppercased() == "OK" else {
                throw RedisRuntimeClientError.protocolError("auth_failed")
            }
        }

        if endpoint.database > 0 {
            try socket.send(command: ["SELECT", String(endpoint.database)])
            let selectReply = try socket.readRESP()
            guard case .simpleString(let selectValue) = selectReply, selectValue.uppercased() == "OK" else {
                throw RedisRuntimeClientError.protocolError("select_failed")
            }
        }
    }
}
