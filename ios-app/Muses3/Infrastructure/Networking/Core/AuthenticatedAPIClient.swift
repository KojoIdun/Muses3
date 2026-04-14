import Foundation

/// Shared authenticated transport wrapper that centralizes how feature slices execute
/// authorized API requests while preserving request telemetry and auth-failure handling.
final class AuthenticatedAPIClient {
    private let client: VaporAPIClient
    private let featureArea: FeatureArea

    init(client: VaporAPIClient, featureArea: FeatureArea) {
        self.client = client
        self.featureArea = featureArea
    }

    func sendJSONRequest<RequestBody: Encodable, ResponseBody: Decodable>(
        pathComponents: [String],
        method: String,
        body: RequestBody,
        responseType: ResponseBody.Type,
        decodingFailureReason: String,
        retryCount: Int = 0
    ) async throws -> ResponseBody {
        try await client.sendJSONRequest(
            pathComponents: pathComponents,
            method: method,
            body: body,
            requiresAuthorization: true,
            responseType: responseType,
            decodingFailureReason: decodingFailureReason,
            featureArea: featureArea,
            retryCount: retryCount
        )
    }

    func sendEmptySuccessRequest<RequestBody: Encodable>(
        pathComponents: [String],
        method: String,
        body: RequestBody,
        retryCount: Int = 0
    ) async throws {
        try await client.sendEmptySuccessRequest(
            pathComponents: pathComponents,
            method: method,
            body: body,
            requiresAuthorization: true,
            featureArea: featureArea,
            retryCount: retryCount
        )
    }
}
