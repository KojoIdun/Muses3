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

        static let `default` = FailurePolicy(
            consecutiveFailureThreshold: 3,
            cooldownSeconds: 5
        )

        var isEnabled: Bool {
            consecutiveFailureThreshold > 0 && cooldownSeconds > 0
        }
    }

    struct EndpointHealthSnapshot: Equatable, Sendable {
        let consecutiveFailures: Int
        let totalFailures: Int
        let totalSuccesses: Int
        let cooldownUntil: Date?
    }

    private struct EndpointHealth: Sendable {
        var consecutiveFailures: Int
        var totalFailures: Int
        var totalSuccesses: Int
        var lastFailureAt: Date?
        var cooldownUntil: Date?

        static let empty = EndpointHealth(
            consecutiveFailures: 0,
            totalFailures: 0,
            totalSuccesses: 0,
            lastFailureAt: nil,
            cooldownUntil: nil
        )
    }

    private let failurePolicy: FailurePolicy
    private var sockets: [RedisRuntimeEndpoint: RedisSocket] = [:]
    private var endpointHealth: [RedisRuntimeEndpoint: EndpointHealth] = [:]

    init(
        failurePolicy: FailurePolicy = .default
    ) {
        self.failurePolicy = failurePolicy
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

    private func command(_ command: [String], endpoint: RedisRuntimeEndpoint) async throws -> RedisRESPValue {
        if let cooldownRemaining = cooldownRemainingSeconds(endpoint: endpoint) {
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
            return response
        } catch {
            socket.closeConnection()
            sockets[endpoint] = nil
            recordFailure(endpoint: endpoint)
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
        return socket
    }

    func endpointHealthSnapshot(
        endpoint: RedisRuntimeEndpoint
    ) -> EndpointHealthSnapshot {
        let health = normalizedHealth(endpointHealth[endpoint] ?? .empty)
        return EndpointHealthSnapshot(
            consecutiveFailures: health.consecutiveFailures,
            totalFailures: health.totalFailures,
            totalSuccesses: health.totalSuccesses,
            cooldownUntil: health.cooldownUntil
        )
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
            health.cooldownUntil = Date().addingTimeInterval(failurePolicy.cooldownSeconds)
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
