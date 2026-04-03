import Foundation

public enum TelemetryCatalogVerificationResult: Sendable, Equatable {
    case matching
    case mismatch(remoteVersion: String)
    case failed(reason: String)
}

public protocol TelemetryCatalogVerifying: Sendable {
    func verifyCatalogVersion(localVersion: String) async -> TelemetryCatalogVerificationResult
}

public final class HTTPTelemetryCatalogVerifier: TelemetryCatalogVerifying {
    private let session: URLSession
    private let baseURL: URL
    private let decoder: JSONDecoder

    public nonisolated init(
        session: URLSession = .shared,
        baseURL: URL = NetworkEnvironment.currentBaseURL,
        decoder: JSONDecoder = JSONDecoder()
    ) {
        self.session = session
        self.baseURL = baseURL
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    public func verifyCatalogVersion(localVersion: String) async -> TelemetryCatalogVerificationResult {
        var request = URLRequest(url: baseURL.appendingPathComponent("telemetry/catalog"))
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                return .failed(reason: "invalid_response")
            }

            guard (200..<300).contains(httpResponse.statusCode) else {
                return .failed(reason: "http_\(httpResponse.statusCode)")
            }

            let catalog = try decoder.decode(TelemetryCatalogDescriptor.self, from: data)
            guard catalog.catalogVersion == localVersion else {
                return .mismatch(remoteVersion: catalog.catalogVersion)
            }

            return .matching
        } catch {
            return .failed(reason: String(describing: error))
        }
    }
}

private nonisolated struct TelemetryCatalogDescriptor: Decodable {
    let catalogVersion: String
}
