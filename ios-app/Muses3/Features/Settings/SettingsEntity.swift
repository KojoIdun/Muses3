//
//  SettingsEntity.swift
//  Muses3
//
//  VIPER Entity for the Settings feature.
//

import Foundation

enum SettingsEntity {

    struct SettingsState: Sendable {
        let notificationsEnabled: Bool
        let analyticsOptOut: Bool
        let privacyMode: PrivacyMode
        let appVersion: String

        static let defaultState = SettingsState(
            notificationsEnabled: true,
            analyticsOptOut: false,
            privacyMode: .standard,
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
        )
    }

    enum PrivacyMode: String, Sendable, CaseIterable {
        case standard
        case enhanced
        case maximum

        var displayName: String {
            switch self {
            case .standard: return "Standard"
            case .enhanced: return "Enhanced"
            case .maximum: return "Maximum"
            }
        }
    }

    enum SettingsSection: String, Sendable, CaseIterable {
        case notifications
        case privacy
        case analytics
        case account
        case about
    }
}
