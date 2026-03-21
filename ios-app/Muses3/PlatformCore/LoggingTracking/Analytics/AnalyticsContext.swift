import Foundation

public nonisolated struct AnalyticsContext: Codable, Sendable, Hashable {
    public let featureArea: FeatureArea
    public let correlation: CorrelationContext
    public let privacyClassification: PrivacyClassification
    public let metadata: [String: String]

    public init(
        featureArea: FeatureArea,
        correlation: CorrelationContext = CorrelationContext(),
        privacyClassification: PrivacyClassification = .internalOnly,
        metadata: [String: String] = [:]
    ) {
        self.featureArea = featureArea
        self.correlation = correlation
        self.privacyClassification = privacyClassification
        self.metadata = metadata
    }
}
