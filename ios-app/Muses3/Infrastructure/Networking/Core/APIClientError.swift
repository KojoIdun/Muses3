import Foundation

enum APIClientError: Error {
    case invalidInput(reason: String)
    case transport(reason: String)
    case server(statusCode: Int, reason: String)
    case unauthorized(reason: String)
    case decoding(reason: String)
}

extension APIClientError: AppErrorConvertible {
    func asAppError(correlation: CorrelationContext) -> AppError {
        switch self {
        case .invalidInput(let reason):
            return AppError(code: .validationFailed, category: .validation, severity: .warning, retryPolicy: .requiresUserAction, userVisibility: .inline, retryable: false, correlation: correlation, message: reason)
        case .transport(let reason):
            return AppError(code: .networkUnavailable, category: .network, severity: .error, retryPolicy: .afterBackoff, userVisibility: .banner, retryable: true, correlation: correlation, message: reason)
        case .server(let statusCode, let reason):
            return AppError(code: .unknown, category: .dependency, severity: .error, retryPolicy: .afterBackoff, userVisibility: .banner, retryable: statusCode >= 500, correlation: correlation, message: reason, metadata: ["status_code": String(statusCode)])
        case .unauthorized(let reason):
            return AppError(code: .authSessionExpired, category: .authentication, severity: .warning, retryPolicy: .requiresUserAction, userVisibility: .blocking, retryable: false, correlation: correlation, message: reason)
        case .decoding(let reason):
            return AppError(code: .unknown, category: .dependency, severity: .error, retryPolicy: .never, userVisibility: .banner, retryable: false, correlation: correlation, message: reason)
        }
    }
}
