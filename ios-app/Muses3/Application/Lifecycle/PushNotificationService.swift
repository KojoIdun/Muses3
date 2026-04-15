//
//  PushNotificationService.swift
//  Muses3
//
//  Manages the two-step iOS push notification lifecycle:
//    1. Request user authorization and register the device with APNs.
//    2. Forward the resulting device token to the server via an authenticated
//       API call so the backend can deliver push notifications later.
//
//  Observes AppDelegate-posted notifications to receive device tokens without
//  requiring a direct reference to AppDelegate.
//

import UIKit
import UserNotifications

@MainActor
final class PushNotificationService {

    // MARK: - Dependencies

    private let apiClient: any APIClient
    private var tokenObserver: NSObjectProtocol?

    // MARK: - Init

    init(apiClient: any APIClient) {
        self.apiClient = apiClient
        observeDeviceTokenNotification()
    }

    deinit {
        if let observer = tokenObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Registration

    /// Requests notification authorization from the user (if not yet determined) and
    /// registers the device with APNs.  Safe to call repeatedly — iOS is idempotent.
    func requestAuthorizationAndRegister() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        switch settings.authorizationStatus {
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .badge, .sound])) ?? false
            if granted {
                UIApplication.shared.registerForRemoteNotifications()
            }
        case .authorized, .provisional:
            UIApplication.shared.registerForRemoteNotifications()
        case .denied, .ephemeral:
            break
        @unknown default:
            break
        }
    }

    // MARK: - Device Token Upload

    /// Uploads the given APNs device token to the server and associates it
    /// with the currently authenticated user.  Failure is silent and
    /// non-fatal — registration will be retried on the next session start.
    func registerDeviceToken(_ tokenData: Data) async {
        let hexToken = tokenData.map { String(format: "%02.2hhx", $0) }.joined()
        do {
            try await apiClient.registerDevicePushToken(token: hexToken, platform: "apns")
        } catch {
            // Non-fatal: the user will still receive push notifications from
            // any previously registered token, and registration is retried
            // on the next app launch when a session is active.
        }
    }

    // MARK: - Notification Observation

    private func observeDeviceTokenNotification() {
        tokenObserver = NotificationCenter.default.addObserver(
            forName: .apnsDeviceTokenReceived,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let tokenData = notification.userInfo?["token"] as? Data else { return }
            Task { @MainActor [weak self] in
                await self?.registerDeviceToken(tokenData)
            }
        }
    }
}
