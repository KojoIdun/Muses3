//
//  AppVersionGateService.swift
//  Muses3
//
//  Checks the server's version gate on every cold start and after long
//  background suspensions.  If the server signals a forced update, the
//  app shows a non-dismissible alert pointing the user to the App Store.
//
//  Uses its own URLSession transport so it works before an authenticated
//  session exists and does not touch the main API client.
//

import UIKit

@MainActor
final class AppVersionGateService {

    // MARK: - Result

    enum VersionGateResult {
        case ok
        case forceUpdate(minimumVersion: String)
    }

    // MARK: - Transport

    private let session: URLSession
    private let baseURL: URL
    private let decoder: JSONDecoder

    // MARK: - Init

    init() {
        self.session = URLSession.shared
        self.baseURL = NetworkEnvironment.currentBaseURL
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    // MARK: - Check

    /// Fetches the version gate and returns whether the app needs to update.
    /// On network failure the gate is treated as open to avoid blocking users.
    func check() async -> VersionGateResult {
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"

        let url = baseURL
            .appendingPathComponent("system")
            .appendingPathComponent("version-gate")

        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        guard
            let (data, response) = try? await session.data(for: request),
            let http = response as? HTTPURLResponse,
            http.statusCode == 200,
            let dto = try? decoder.decode(VersionGateResponseDTO.self, from: data)
        else {
            return .ok // Fail open so unreachable servers don't lock users out.
        }

        if dto.forceUpdate, isVersion(currentVersion, olderThan: dto.minimumRequiredVersion) {
            return .forceUpdate(minimumVersion: dto.minimumRequiredVersion)
        }

        return .ok
    }

    /// Presents a non-dismissible App Store update alert from the top-most view controller.
    func presentForceUpdateAlert(minimumVersion: String) {
        let alert = UIAlertController(
            title: "Update Required",
            message: "This version of Muses is no longer supported. Please update to version \(minimumVersion) or later to continue.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Update", style: .default) { _ in
            // Replace with your App Store URL once the app is live.
            if let url = URL(string: "itms-apps://itunes.apple.com/app/id0000000000") {
                UIApplication.shared.open(url)
            }
        })

        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene }).first,
              let rootVC = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
        else { return }

        var topVC = rootVC
        while let presented = topVC.presentedViewController {
            topVC = presented
        }
        topVC.present(alert, animated: true)
    }

    // MARK: - Semver Comparison

    private func isVersion(_ current: String, olderThan minimum: String) -> Bool {
        let parse: (String) -> [Int] = { v in
            v.split(separator: ".").compactMap { Int($0) }
        }
        let cur = parse(current)
        let min = parse(minimum)
        let len = max(cur.count, min.count)
        let a = cur + Array(repeating: 0, count: len - cur.count)
        let b = min + Array(repeating: 0, count: len - min.count)
        for i in 0..<len {
            if a[i] < b[i] { return true }
            if a[i] > b[i] { return false }
        }
        return false
    }
}
