//
//  BackendSchemaSpec.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//

import Foundation

/// Canonical client-side snapshot of the backend contract version and required auth endpoints.
///
/// Phase A intent:
/// - provide a single place to declare expected backend schema/API identity,
/// - make contract drift detectable by automated checks,
/// - keep feature work from silently diverging from server route reality.
public enum BackendSchemaSpec {

    /// Increment when there is a client-impacting request/response contract change.
    public static let schemaVersion = "2026.03.phase-a.v1"

    /// Minimum set of endpoints that must exist for the current authenticated onboarding flow.
    public static let requiredAuthEndpoints: Set<String> = [
        "POST /auth/login",
        "POST /auth/verify",
        "POST /auth/resend",
        "POST /auth/signup/start",
        "POST /auth/signup/verify",
        "POST /auth/signup/resend",
        "POST /auth/signup/username/check",
        "POST /auth/signup/password",
        "POST /auth/signup/display-name",
        "POST /auth/signup/location",
        "POST /auth/signup/role",
        "POST /auth/signup/interests",
        "POST /auth/signup/profile-photo",
        "POST /auth/signup/guidelines/accept",
        "POST /auth/signup/back",
    ]

    /// Runtime route groups expected to be mounted server-side for the current release train.
    public static let expectedRouteGroups: Set<String> = [
        "auth",
        "telemetry",
    ]
}
