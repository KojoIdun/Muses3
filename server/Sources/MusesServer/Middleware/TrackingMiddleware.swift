import Foundation
import Vapor

struct TrackingMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let start = DispatchTime.now().uptimeNanoseconds
        do {
            let response = try await next.respond(to: request)
            let durationMs = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
            request.application.appLogger.log(.info, category: .request, message: "http.request.completed", context: request.loggingContext, metadata: ["path": request.url.path, "method": request.method.rawValue, "status": "\(response.status.code)", "duration_ms": String(format: "%.2f", durationMs)])
            return response
        } catch {
            let durationMs = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
            request.application.appLogger.log(.error, category: .request, message: "http.request.failed", context: request.loggingContext, metadata: ["path": request.url.path, "method": request.method.rawValue, "duration_ms": String(format: "%.2f", durationMs)])
            throw error
        }
    }
}
