import UIKit

@MainActor
final class AppVersionGateService {
    enum VersionGateResult {
        case ok
        case forceUpdate(minimumVersion: String)
    }

    private let session: URLSession
    private let baseURL: URL
    private let decoder: JSONDecoder

    init() {
        self.session = URLSession.shared
        self.baseURL = NetworkEnvironment.currentBaseURL
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    func check() async -> VersionGateResult {
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
        let url = baseURL.appendingPathComponent("system").appendingPathComponent("version-gate")
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        // Fail-open by design: a network failure or bad response must not block app launch.
        // We deliberately separate error classes here so future telemetry can distinguish
        // "infra outage" (transient, no action needed) from "bad manifest" (needs investigation).
        let data: Data
        let http: HTTPURLResponse
        do {
            let (responseData, urlResponse) = try await session.data(for: request)
            guard let httpResponse = urlResponse as? HTTPURLResponse else { return .ok }
            data = responseData
            http = httpResponse
        } catch {
            // Network-level failure (no connectivity, timeout) — fail open silently.
            return .ok
        }

        guard http.statusCode == 200 else {
            // Non-200 from the version-gate endpoint — fail open.
            return .ok
        }

        guard let dto = try? decoder.decode(VersionGateResponseDTO.self, from: data) else {
            // Malformed manifest — fail open; this would suppress a legitimate force-update
            // but is preferable to blocking all users on a bad deploy.
            return .ok
        }

        if dto.forceUpdate, isVersion(currentVersion, olderThan: dto.minimumRequiredVersion) {
            return .forceUpdate(minimumVersion: dto.minimumRequiredVersion)
        }
        return .ok
    }

    func presentForceUpdateAlert(minimumVersion: String) {
        let alert = UIAlertController(
            title: "Update Required",
            message: "This version of Muses is no longer supported. Please update to version \(minimumVersion) or later to continue.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Update", style: .default) { _ in
            if let url = URL(string: "itms-apps://itunes.apple.com/app/id0000000000") {
                UIApplication.shared.open(url)
            }
        })
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              let rootVC = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
        else { return }
        var topVC = rootVC
        while let presented = topVC.presentedViewController { topVC = presented }
        topVC.present(alert, animated: true)
    }

    private func isVersion(_ current: String, olderThan minimum: String) -> Bool {
        let parse: (String) -> [Int] = { v in v.split(separator: ".").compactMap { Int($0) } }
        let cur = parse(current); let min = parse(minimum)
        let len = max(cur.count, min.count)
        let a = cur + Array(repeating: 0, count: len - cur.count)
        let b = min + Array(repeating: 0, count: len - min.count)
        for i in 0..<len { if a[i] < b[i] { return true }; if a[i] > b[i] { return false } }
        return false
    }
}
