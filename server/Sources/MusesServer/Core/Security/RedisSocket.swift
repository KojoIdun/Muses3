import Foundation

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
