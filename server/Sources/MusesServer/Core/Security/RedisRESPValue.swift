import Foundation

enum RedisRESPValue: Sendable, Equatable {
    case simpleString(String)
    case error(String)
    case integer(Int)
    case bulkString(String?)
    case array([RedisRESPValue]?)
}
