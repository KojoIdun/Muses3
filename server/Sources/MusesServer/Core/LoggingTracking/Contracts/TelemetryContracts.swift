import Foundation

public enum PrivacyClassification: String, Codable, CaseIterable, Sendable {
    case publicTelemetry = "public"
    case internalOnly = "internal_only"
    case sensitive = "sensitive"
    case highlySensitive = "highly_sensitive"
}

public enum TelemetryEnvelopeSeverity: String, Codable, CaseIterable, Sendable {
    case trace
    case debug
    case info
    case notice
    case warning
    case error
    case critical
}

public enum FeatureArea: String, Codable, CaseIterable, Sendable {
    case authentication
    case feed
    case exploreSearch = "explore_search"
    case messaging
    case groups
    case commerce
    case moodboardMedia = "moodboard_media"
    case notifications
    case profilesSocialGraph = "profiles_social_graph"
    case recommendationSearchIndexing = "recommendation_search_indexing"
    case moderationSafety = "moderation_safety"
    case backgroundJobs = "background_jobs"
    case platformCore = "platform_core"
}

public struct TelemetryCorrelationContext: Codable, Sendable, Hashable {
    public let requestId: String?
    public let traceId: String?
    public let sessionId: String?
    public let deviceId: String?
    public let userId: String?

    public init(
        requestId: String? = nil,
        traceId: String? = nil,
        sessionId: String? = nil,
        deviceId: String? = nil,
        userId: String? = nil
    ) {
        self.requestId = requestId
        self.traceId = traceId
        self.sessionId = sessionId
        self.deviceId = deviceId
        self.userId = userId
    }
}

public struct TelemetryEventEnvelope: Codable, Sendable {
    public let schemaVersion: Int
    public let eventName: String
    public let eventId: UUID
    public let occurredAt: Date
    public let receivedAt: Date
    public let featureArea: FeatureArea
    public let privacyClassification: PrivacyClassification
    public let severity: TelemetryEnvelopeSeverity
    public let correlation: TelemetryCorrelationContext
    public let metadata: [String: String]

    public init(
        schemaVersion: Int = 1,
        eventName: String,
        eventId: UUID = UUID(),
        occurredAt: Date = Date(),
        receivedAt: Date = Date(),
        featureArea: FeatureArea,
        privacyClassification: PrivacyClassification,
        severity: TelemetryEnvelopeSeverity,
        correlation: TelemetryCorrelationContext,
        metadata: [String: String] = [:]
    ) {
        self.schemaVersion = schemaVersion
        self.eventName = eventName
        self.eventId = eventId
        self.occurredAt = occurredAt
        self.receivedAt = receivedAt
        self.featureArea = featureArea
        self.privacyClassification = privacyClassification
        self.severity = severity
        self.correlation = correlation
        self.metadata = metadata
    }
}

public struct AnalyticsEventEnvelope: Codable, Sendable {
    public let telemetry: TelemetryEventEnvelope
    public let source: String
    public let funnel: String?
    public let step: String?
    public let outcome: String?

    public init(
        telemetry: TelemetryEventEnvelope,
        source: String,
        funnel: String? = nil,
        step: String? = nil,
        outcome: String? = nil
    ) {
        self.telemetry = telemetry
        self.source = source
        self.funnel = funnel
        self.step = step
        self.outcome = outcome
    }
}

public struct DiagnosticEventEnvelope: Codable, Sendable {
    public let telemetry: TelemetryEventEnvelope
    public let component: String
    public let stateTransition: String?
    public let details: [String: String]

    public init(
        telemetry: TelemetryEventEnvelope,
        component: String,
        stateTransition: String? = nil,
        details: [String: String] = [:]
    ) {
        self.telemetry = telemetry
        self.component = component
        self.stateTransition = stateTransition
        self.details = details
    }
}

public struct PerformanceEventEnvelope: Codable, Sendable {
    public let telemetry: TelemetryEventEnvelope
    public let metricName: String
    public let durationMilliseconds: Double?
    public let sampleCount: Int?
    public let unit: String?
    public let measurements: [String: Double]

    public init(
        telemetry: TelemetryEventEnvelope,
        metricName: String,
        durationMilliseconds: Double? = nil,
        sampleCount: Int? = nil,
        unit: String? = nil,
        measurements: [String: Double] = [:]
    ) {
        self.telemetry = telemetry
        self.metricName = metricName
        self.durationMilliseconds = durationMilliseconds
        self.sampleCount = sampleCount
        self.unit = unit
        self.measurements = measurements
    }
}
