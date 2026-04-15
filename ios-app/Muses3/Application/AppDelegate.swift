//
//  AppDelegate.swift
//  Muses3
//
//  Thin UIApplicationDelegate used exclusively for iOS callbacks that
//  SwiftUI's @main app struct cannot receive natively:
//  - Remote notification device token registration
//  - Registration failure reporting
//
//  All received events are forwarded via NotificationCenter so the
//  rest of the app does not need an AppDelegate reference.
//

import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        NotificationCenter.default.post(
            name: .apnsDeviceTokenReceived,
            object: nil,
            userInfo: ["token": deviceToken]
        )
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        NotificationCenter.default.post(
            name: .apnsDeviceTokenFailed,
            object: nil,
            userInfo: ["error": error]
        )
    }
}

extension Notification.Name {
    static let apnsDeviceTokenReceived = Notification.Name("com.muses.apns.deviceTokenReceived")
    static let apnsDeviceTokenFailed   = Notification.Name("com.muses.apns.deviceTokenFailed")
}
