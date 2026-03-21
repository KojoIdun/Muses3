import Foundation

struct AuthenticationFeatureTelemetry: Sendable {
    enum LoginIdentifierKind: String, Sendable {
        case username
        case email
        case phone
    }

    private let telemetry: InfrastructureTelemetry

    init(telemetry: InfrastructureTelemetry) {
        self.telemetry = telemetry
    }

    func loginStarted(identifierKind: LoginIdentifierKind) {
        Task {
            await telemetry.track(
                ObservabilityCatalog.Auth.loginStarted,
                featureArea: .authentication,
                metadata: ["identifier_kind": identifierKind.rawValue],
                outcome: "started"
            )
        }
    }

    func loginVerificationRequired(
        userID: UserID,
        verificationType: String? = nil,
        availableVerificationTypes: [String]? = nil
    ) {
        loginSucceeded(
            userID: userID,
            sessionIssued: false,
            verificationRequired: true,
            verificationType: verificationType,
            availableVerificationTypes: availableVerificationTypes
        )
    }

    func loginSucceeded(
        userID: UserID,
        sessionIssued: Bool,
        verificationRequired: Bool,
        verificationType: String? = nil,
        availableVerificationTypes: [String]? = nil
    ) {
        var metadata: [String: String] = [
            "user_id": userID.stringValue,
            "session_issued": String(sessionIssued),
            "verification_required": String(verificationRequired)
        ]

        if let verificationType, verificationType.isEmpty == false {
            metadata["verification_type"] = verificationType
        }

        if let availableVerificationTypes, availableVerificationTypes.isEmpty == false {
            metadata["verification_options"] = availableVerificationTypes.joined(separator: ",")
        }

        Task {
            await telemetry.track(
                ObservabilityCatalog.Auth.loginSucceeded,
                featureArea: .authentication,
                correlation: CorrelationContext(userId: userID.stringValue),
                metadata: metadata,
                outcome: verificationRequired ? "verification_required" : "success"
            )
        }
    }

    func signupCompleted(
        draftID: UUID,
        userID: UUID,
        guidelinesVersion: String
    ) {
        Task {
            await telemetry.track(
                ObservabilityCatalog.Auth.signupCompleted,
                featureArea: .authentication,
                metadata: [
                    "draft_id": draftID.uuidString,
                    "user_id": userID.uuidString,
                    "guidelines_version": guidelinesVersion
                ],
                outcome: "success"
            )
        }
    }

    func presenterScreenEntered(flow: String, screen: String, metadata extraMetadata: [String: String] = [:]) {
        emit(.presenterScreenEntered, type: .screenView, metadata: extraMetadata.merging(["flow": flow, "screen": screen], uniquingKeysWith: { _, new in new }), outcome: "entered")
    }

    func presenterCTATapped(flow: String, screen: String, cta: String, metadata extraMetadata: [String: String] = [:]) {
        emit(.presenterCTATapped, metadata: extraMetadata.merging(["flow": flow, "screen": screen, "cta": cta], uniquingKeysWith: { _, new in new }), outcome: "tapped")
    }

    func presenterValidationFailed(flow: String, screen: String, field: String, reason: String, metadata extraMetadata: [String: String] = [:]) {
        emit(.presenterValidationFailed, severity: .notice, metadata: extraMetadata.merging(["flow": flow, "screen": screen, "field": field, "reason": reason], uniquingKeysWith: { _, new in new }), outcome: "validation_failed")
    }

    func presenterStateTransitionChanged(flow: String, screen: String, from: String, to: String, metadata extraMetadata: [String: String] = [:]) {
        emit(.presenterStateTransitionChanged, severity: .notice, metadata: extraMetadata.merging(["flow": flow, "screen": screen, "from": from, "to": to], uniquingKeysWith: { _, new in new }), outcome: "transitioned")
    }

    func presenterUserVisibleErrorShown(flow: String, screen: String, reason: String, metadata extraMetadata: [String: String] = [:]) {
        emit(.presenterUserVisibleErrorShown, severity: .warning, metadata: extraMetadata.merging(["flow": flow, "screen": screen, "reason": reason], uniquingKeysWith: { _, new in new }), outcome: "shown")
    }

    func interactorOperationStarted(flow: String, operation: String, metadata: [String: String] = [:]) {
        emit(.interactorOperationStarted, metadata: metadata.merging(["flow": flow, "operation": operation], uniquingKeysWith: { _, new in new }), outcome: "started")
    }

    func interactorOperationSucceeded(flow: String, operation: String, metadata: [String: String] = [:]) {
        emit(.interactorOperationSucceeded, metadata: metadata.merging(["flow": flow, "operation": operation], uniquingKeysWith: { _, new in new }), outcome: "success")
    }

    func interactorOperationFailed(flow: String, operation: String, reason: String, metadata: [String: String] = [:]) {
        emit(.interactorOperationFailed, severity: .warning, metadata: metadata.merging(["flow": flow, "operation": operation, "reason": reason], uniquingKeysWith: { _, new in new }), outcome: "failure")
    }

    func interactorRetryScheduled(flow: String, operation: String, retryInSeconds: Int, metadata: [String: String] = [:]) {
        emit(.interactorRetryScheduled, severity: .notice, metadata: metadata.merging(["flow": flow, "operation": operation, "retry_in_seconds": String(retryInSeconds)], uniquingKeysWith: { _, new in new }), outcome: "scheduled")
    }

    func interactorOfflineFallbackEntered(flow: String, operation: String, fallback: String, metadata: [String: String] = [:]) {
        emit(.interactorOfflineFallbackEntered, severity: .notice, metadata: metadata.merging(["flow": flow, "operation": operation, "fallback": fallback], uniquingKeysWith: { _, new in new }), outcome: "entered")
    }

    func verificationRequested(
        flow: String,
        operation: String,
        channel: String,
        userID: UserID? = nil,
        draftID: UUID? = nil,
        destinationKind: String? = nil
    ) {
        var metadata = [
            "flow": flow,
            "operation": operation,
            "channel": channel
        ]
        if let userID {
            metadata["user_id"] = userID.stringValue
        }
        if let draftID {
            metadata["draft_id"] = draftID.uuidString
        }
        if let destinationKind, destinationKind.isEmpty == false {
            metadata["destination_kind"] = destinationKind
        }
        emit(.interactorOperationStarted, correlation: userID.map { CorrelationContext(userId: $0.stringValue) } ?? CorrelationContext(), metadata: metadata, outcome: "started")
    }

    func verificationRequestSucceeded(
        flow: String,
        operation: String,
        channel: String,
        userID: UserID? = nil,
        draftID: UUID? = nil,
        metadata extraMetadata: [String: String] = [:]
    ) {
        var baseMetadata = [
            "flow": flow,
            "operation": operation,
            "channel": channel
        ]
        if let userID {
            baseMetadata["user_id"] = userID.stringValue
        }
        if let draftID {
            baseMetadata["draft_id"] = draftID.uuidString
        }
        emit(
            .interactorOperationSucceeded,
            correlation: userID.map { CorrelationContext(userId: $0.stringValue) } ?? CorrelationContext(),
            metadata: extraMetadata.merging(baseMetadata, uniquingKeysWith: { _, new in new }),
            outcome: "success"
        )
    }

    func verificationRequestFailed(
        flow: String,
        operation: String,
        channel: String,
        reason: String,
        userID: UserID? = nil,
        draftID: UUID? = nil
    ) {
        var metadata = [
            "flow": flow,
            "operation": operation,
            "channel": channel,
            "reason": reason
        ]
        if let userID {
            metadata["user_id"] = userID.stringValue
        }
        if let draftID {
            metadata["draft_id"] = draftID.uuidString
        }
        emit(.interactorOperationFailed, severity: .warning, correlation: userID.map { CorrelationContext(userId: $0.stringValue) } ?? CorrelationContext(), metadata: metadata, outcome: "failure")
    }

    func signupDraftOperationStarted(
        operation: String,
        draftID: UUID? = nil,
        metadata extraMetadata: [String: String] = [:]
    ) {
        var metadata = extraMetadata
        metadata["flow"] = "signup"
        metadata["operation"] = operation
        if let draftID {
            metadata["draft_id"] = draftID.uuidString
        }
        emit(.interactorOperationStarted, metadata: metadata, outcome: "started")
    }

    func signupDraftOperationSucceeded(
        operation: String,
        draftID: UUID,
        metadata extraMetadata: [String: String] = [:]
    ) {
        var metadata = extraMetadata
        metadata["flow"] = "signup"
        metadata["operation"] = operation
        metadata["draft_id"] = draftID.uuidString
        emit(.interactorOperationSucceeded, metadata: metadata, outcome: "success")
    }

    func signupDraftOperationFailed(
        operation: String,
        draftID: UUID? = nil,
        reason: String,
        metadata extraMetadata: [String: String] = [:]
    ) {
        var metadata = extraMetadata
        metadata["flow"] = "signup"
        metadata["operation"] = operation
        metadata["reason"] = reason
        if let draftID {
            metadata["draft_id"] = draftID.uuidString
        }
        emit(.interactorOperationFailed, severity: .warning, metadata: metadata, outcome: "failure")
    }

    private func emit(
        _ name: AuthenticationTelemetryName,
        type: AnalyticsEventType = .userAction,
        severity: TelemetrySeverity = .info,
        correlation: CorrelationContext = CorrelationContext(),
        metadata: [String: String],
        outcome: String
    ) {
        Task {
            await telemetry.trackAuthentication(name, type: type, severity: severity, correlation: correlation, metadata: metadata, outcome: outcome)
        }
    }
}

extension AuthenticationFeatureTelemetry {
    static func login(_ telemetry: InfrastructureTelemetry) -> AuthenticationFeatureTelemetry { AuthenticationFeatureTelemetry(telemetry: telemetry) }
    static func signup(_ telemetry: InfrastructureTelemetry) -> AuthenticationFeatureTelemetry { AuthenticationFeatureTelemetry(telemetry: telemetry) }
    static func emailVerification(_ telemetry: InfrastructureTelemetry) -> AuthenticationFeatureTelemetry { AuthenticationFeatureTelemetry(telemetry: telemetry) }
    static func phoneVerification(_ telemetry: InfrastructureTelemetry) -> AuthenticationFeatureTelemetry { AuthenticationFeatureTelemetry(telemetry: telemetry) }
    static func verificationMethodSelection(_ telemetry: InfrastructureTelemetry) -> AuthenticationFeatureTelemetry { AuthenticationFeatureTelemetry(telemetry: telemetry) }
}
