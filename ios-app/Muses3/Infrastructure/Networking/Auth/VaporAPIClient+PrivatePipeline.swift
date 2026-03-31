import Foundation

extension VaporAPIClient {
    private struct ServerErrorDTO: Decodable {
        let error: Bool?
        let reason: String?
        let message: String?
        let detail: String?
        let details: String?
    }

    func sendJSONRequest<RequestBody: Encodable, ResponseBody: Decodable>(
        pathComponents: [String],
        method: String,
        body: RequestBody,
        requiresAuthorization: Bool,
        responseType: ResponseBody.Type,
        decodingFailureReason: String,
        featureArea: FeatureArea = .authentication,
        retryCount: Int = 0
    ) async throws -> ResponseBody {
        let requestContext = RequestTelemetryContext(featureArea: featureArea, endpointName: endpointName(from: pathComponents), retryCount: retryCount)
        let request = try makeRequest(pathComponents: pathComponents, method: method, body: body, requiresAuthorization: requiresAuthorization, telemetryContext: requestContext)
        let data = try await perform(request, telemetryContext: requestContext)
        do {
            return try decoder.decode(ResponseBody.self, from: data)
        } catch {
            let appError = APIClientError.decoding(reason: decodingFailureReason).asAppError(correlation: requestContext.correlation)
            await telemetry.track(ObservabilityCatalog.Network.requestCompleted, type: .performance, featureArea: featureArea, severity: appError.severity, correlation: requestContext.correlation, metadata: requestContext.metadata(resultStatus: "decoding_failed", durationMs: requestContext.elapsedMilliseconds), outcome: "failure")
            throw appError
        }
    }

    func sendEmptySuccessRequest<RequestBody: Encodable>(
        pathComponents: [String],
        method: String,
        body: RequestBody,
        requiresAuthorization: Bool,
        featureArea: FeatureArea = .authentication,
        retryCount: Int = 0
    ) async throws {
        let requestContext = RequestTelemetryContext(featureArea: featureArea, endpointName: endpointName(from: pathComponents), retryCount: retryCount)
        let request = try makeRequest(pathComponents: pathComponents, method: method, body: body, requiresAuthorization: requiresAuthorization, telemetryContext: requestContext)
        _ = try await perform(request, telemetryContext: requestContext)
    }

    private func makeRequest<RequestBody: Encodable>(
        pathComponents: [String],
        method: String,
        body: RequestBody,
        requiresAuthorization: Bool,
        telemetryContext: RequestTelemetryContext
    ) throws -> URLRequest {
        let url = try buildURL(pathComponents: pathComponents)
        var request = URLRequest(url: url, timeoutInterval: requestTimeout)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(telemetryContext.correlation.requestId, forHTTPHeaderField: "X-Request-ID")
        request.setValue(telemetryContext.correlation.traceId, forHTTPHeaderField: "X-Trace-ID")

        if requiresAuthorization {
            if let token = tokenStore.read(), token.isEmpty == false {
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            } else {
                throw APIClientError.unauthorized(reason: "Missing authentication token.").asAppError(correlation: telemetryContext.correlation)
            }
        }

        do {
            request.httpBody = try encoder.encode(body)
        } catch {
            throw APIClientError.invalidInput(reason: "Unable to encode request body.").asAppError(correlation: telemetryContext.correlation)
        }

        return request
    }

    private func buildURL(pathComponents: [String]) throws -> URL {
        let sanitizedComponents = pathComponents.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard sanitizedComponents.allSatisfy({ $0.isEmpty == false }) else {
            throw APIClientError.invalidInput(reason: "Invalid request path.")
        }
        return sanitizedComponents.reduce(baseURL) { partialURL, component in
            partialURL.appendingPathComponent(component)
        }
    }

    private func perform(_ request: URLRequest, telemetryContext: RequestTelemetryContext) async throws -> Data {
        await telemetry.track(ObservabilityCatalog.Network.requestStarted, type: .performance, featureArea: telemetryContext.featureArea, correlation: telemetryContext.correlation, metadata: telemetryContext.metadata(resultStatus: "started", durationMs: 0), outcome: "started")
        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIClientError.transport(reason: "Invalid server response.").asAppError(correlation: telemetryContext.correlation)
            }
            let resultStatus: String
            switch httpResponse.statusCode {
            case 200...299:
                resultStatus = "success"
            case 400:
                throw APIClientError.invalidInput(reason: decodeServerReason(from: data) ?? "Invalid request.").asAppError(correlation: telemetryContext.correlation)
            case 404, 409, 422:
                throw APIClientError.invalidInput(reason: decodeServerReason(from: data) ?? "Request could not be completed.").asAppError(correlation: telemetryContext.correlation)
            case 401:
                throw APIClientError.unauthorized(reason: decodeServerReason(from: data) ?? "Unauthorized.").asAppError(correlation: telemetryContext.correlation)
            case 403:
                throw APIClientError.unauthorized(reason: decodeServerReason(from: data) ?? "Access denied.").asAppError(correlation: telemetryContext.correlation)
            case 429:
                throw APIClientError.invalidInput(reason: decodeServerReason(from: data) ?? "Too many attempts. Please wait and try again.").asAppError(correlation: telemetryContext.correlation)
            default:
                throw APIClientError.server(statusCode: httpResponse.statusCode, reason: decodeServerReason(from: data) ?? "Server error.").asAppError(correlation: telemetryContext.correlation)
            }
            await telemetry.captureRequestAudit(RequestAudit(endpoint: telemetryContext.endpointName, method: request.httpMethod ?? "UNKNOWN", statusCode: httpResponse.statusCode, metadata: telemetryContext.metadata(resultStatus: resultStatus, durationMs: telemetryContext.elapsedMilliseconds)))
            await telemetry.track(ObservabilityCatalog.Network.requestCompleted, type: .performance, featureArea: telemetryContext.featureArea, correlation: telemetryContext.correlation, metadata: telemetryContext.metadata(resultStatus: resultStatus, durationMs: telemetryContext.elapsedMilliseconds, statusCode: httpResponse.statusCode), outcome: resultStatus)
            return data
        } catch let appError as AppError {
            await telemetry.track(ObservabilityCatalog.Network.requestCompleted, type: .performance, featureArea: telemetryContext.featureArea, severity: appError.severity, correlation: telemetryContext.correlation, metadata: telemetryContext.metadata(resultStatus: "failure", durationMs: telemetryContext.elapsedMilliseconds).merging(appError.metadata, uniquingKeysWith: { _, new in new }), outcome: "failure")
            throw appError
        } catch {
            let appError = APIClientError.transport(reason: "Network request failed.").asAppError(correlation: telemetryContext.correlation)
            await telemetry.track(ObservabilityCatalog.Network.requestCompleted, type: .performance, featureArea: telemetryContext.featureArea, severity: appError.severity, correlation: telemetryContext.correlation, metadata: telemetryContext.metadata(resultStatus: "transport_failed", durationMs: telemetryContext.elapsedMilliseconds), outcome: "failure")
            throw appError
        }
    }

    private func decodeServerReason(from data: Data) -> String? {
        guard data.isEmpty == false else { return nil }
        if let parsed = try? decoder.decode(ServerErrorDTO.self, from: data) {
            if let reason = normalizedErrorMessage(parsed.reason) { return reason }
            if let message = normalizedErrorMessage(parsed.message) { return message }
            if let detail = normalizedErrorMessage(parsed.detail) { return detail }
            if let details = normalizedErrorMessage(parsed.details) { return details }
        }

        guard let rawReason = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              rawReason.isEmpty == false else {
            return nil
        }

        return normalizeAbortReason(rawReason)
    }

    private func normalizedErrorMessage(_ rawValue: String?) -> String? {
        guard let rawValue else { return nil }
        let normalized = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized.isEmpty ? nil : normalized
    }

    private func normalizeAbortReason(_ reason: String) -> String {
        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.lowercased().hasPrefix("abort.") else { return trimmed }

        let parts = trimmed.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return trimmed }

        let normalized = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized.isEmpty ? trimmed : normalized
    }

    private func endpointName(from pathComponents: [String]) -> String {
        pathComponents.joined(separator: "/")
    }

    private struct RequestTelemetryContext {
        let correlation: CorrelationContext
        let featureArea: FeatureArea
        let endpointName: String
        let retryCount: Int
        let startedAt: Date

        init(featureArea: FeatureArea, endpointName: String, retryCount: Int) {
            self.correlation = .requestScoped()
            self.featureArea = featureArea
            self.endpointName = endpointName
            self.retryCount = retryCount
            self.startedAt = Date()
        }

        var elapsedMilliseconds: Double {
            Date().timeIntervalSince(startedAt) * 1000
        }

        func metadata(resultStatus: String, durationMs: Double, statusCode: Int? = nil) -> [String: String] {
            var metadata: [String: String] = [
                "request_id": correlation.requestId ?? "",
                "trace_id": correlation.traceId ?? "",
                "feature_area": featureArea.rawValue,
                "endpoint_name": endpointName,
                "duration_ms": String(format: "%.2f", durationMs),
                "result_status": resultStatus,
                "retry_count": String(retryCount)
            ]
            if let statusCode {
                metadata["status_code"] = String(statusCode)
            }
            return metadata
        }
    }

    func sanitizeUsername(_ rawValue: String) -> String { rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    func sanitizePassword(_ rawValue: String) -> String { rawValue.trimmingCharacters(in: .whitespacesAndNewlines) }
    func sanitizeVerificationType(_ rawValue: String) -> String { rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    func sanitizeEmail(_ rawValue: String) -> String { rawValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    func sanitizePhone(_ rawValue: String) -> String { rawValue.filter(\.isNumber) }
}
