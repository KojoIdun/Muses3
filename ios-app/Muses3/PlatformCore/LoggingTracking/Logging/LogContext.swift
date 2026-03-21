import Foundation

public nonisolated struct LogContext: Codable, Sendable, Hashable {
    public let featureArea: FeatureArea
    public let category: LogCategory
    public let privacyClassification: PrivacyClassification
    public let correlation: CorrelationContext
    public let metadata: [String: String]
    public let fileIdentity: FileIdentity

    public init(
        featureArea: FeatureArea = .platformCore,
        category: LogCategory = .application,
        privacyClassification: PrivacyClassification = .internalOnly,
        correlation: CorrelationContext = CorrelationContext(),
        metadata: [String: String] = [:],
        fileIdentity: FileIdentity = FileIdentity()
    ) {
        self.featureArea = featureArea
        self.category = category
        self.privacyClassification = privacyClassification
        self.correlation = correlation
        self.metadata = metadata
        self.fileIdentity = fileIdentity
    }

    public func merging(metadata additionalMetadata: [String: String]) -> LogContext {
        LogContext(
            featureArea: featureArea,
            category: category,
            privacyClassification: privacyClassification,
            correlation: correlation,
            metadata: metadata.merging(additionalMetadata, uniquingKeysWith: { _, new in new }),
            fileIdentity: fileIdentity
        )
    }
}
