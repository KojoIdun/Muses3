import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        NotificationCenter.default.post(name: .apnsDeviceTokenReceived, object: nil, userInfo: ["token": deviceToken])
    }
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        NotificationCenter.default.post(name: .apnsDeviceTokenFailed, object: nil, userInfo: ["error": error])
    }
}

extension Notification.Name {
    static let apnsDeviceTokenReceived = Notification.Name("com.muses.apns.deviceTokenReceived")
    static let apnsDeviceTokenFailed   = Notification.Name("com.muses.apns.deviceTokenFailed")
}
