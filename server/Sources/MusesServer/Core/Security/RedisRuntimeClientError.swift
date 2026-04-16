import Foundation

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
