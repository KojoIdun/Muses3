//
//  AppConfig.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//

import Foundation // Needed for centralized static app-configuration values.

enum AppConfig { // Namespace for lightweight runtime configuration toggles used across features.
    static let enableCredentialAutofillForAuthFields = false // Disabled by default to reduce first-focus stalls in auth text fields.
}
