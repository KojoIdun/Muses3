import Foundation

public enum BuildEnvironment: String, Sendable {
    case debug
    case release

    public static var current: BuildEnvironment {
        #if DEBUG
        return .debug
        #else
        return .release
        #endif
    }

    public var isDebug: Bool { self == .debug }
}
