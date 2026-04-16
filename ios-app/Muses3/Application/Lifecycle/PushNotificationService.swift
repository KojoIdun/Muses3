import UIKit
import UserNotifications

@MainActor
final class PushNotificationService {
    private let apiClient: any APIClient
    private var tokenObserver: NSObjectProtocol?

    init(apiClient: any APIClient) {
        self.apiClient = apiClient
        observeDeviceTokenNotification()
    }

    deinit {
        if let observer = tokenObserver { NotificationCenter.default.removeObserver(observer) }
    }

    func requestAuthorizationAndRegister() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .badge, .sound])) ?? false
            if granted { UIApplication.shared.registerForRemoteNotifications() }
        case .authorized, .provisional:
            UIApplication.shared.registerForRemoteNotifications()
        case .denied, .ephemeral:
            break
        @unknown default:
            break
        }
    }

    func registerDeviceToken(_ tokenData: Data) async {
        let hexToken = tokenData.map { String(format: "%02.2hhx", $0) }.joined()
        do {
            try await apiClient.registerDevicePushToken(token: hexToken, platform: "apns")
        } catch {}
    }

    private func observeDeviceTokenNotification() {
        tokenObserver = NotificationCenter.default.addObserver(
            forName: .apnsDeviceTokenReceived, object: nil, queue: .main
        ) { [weak self] notification in
            guard let tokenData = notification.userInfo?["token"] as? Data else { return }
            Task { @MainActor [weak self] in await self?.registerDeviceToken(tokenData) }
        }
    }
}
