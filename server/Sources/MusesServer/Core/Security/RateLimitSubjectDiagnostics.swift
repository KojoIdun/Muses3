import Foundation

/// Lightweight subject normalization observation used for telemetry metadata.
enum RateLimitSubjectDiagnostics {
    enum RiskLevel: String, Sendable {
        case low
        case medium
        case high
    }

    struct Observation: Sendable, Equatable {
        let rawLength: Int
        let normalizedLength: Int
        let wasSanitized: Bool
        let wasTruncated: Bool
        let subjectClass: RateLimitSubjectNormalizer.SubjectClass

        var riskLevel: RiskLevel {
            if wasTruncated {
                return .high
            }
            if wasSanitized {
                return .medium
            }
            return .low
        }

        func metadata(namespace: String) -> [String: String] {
            [
                "\(namespace)_rate_limit_subject_raw_length": String(rawLength),
                "\(namespace)_rate_limit_subject_normalized_length": String(normalizedLength),
                "\(namespace)_rate_limit_subject_was_sanitized": wasSanitized ? "true" : "false",
                "\(namespace)_rate_limit_subject_was_truncated": wasTruncated ? "true" : "false",
                "\(namespace)_rate_limit_subject_class": subjectClass.rawValue,
                "\(namespace)_rate_limit_subject_risk_level": riskLevel.rawValue
            ]
        }
    }

    struct AggregateSummary: Sendable, Equatable {
        let total: Int
        let sanitizedCount: Int
        let truncatedCount: Int
        let classCounts: [RateLimitSubjectNormalizer.SubjectClass: Int]
        let riskCounts: [RiskLevel: Int]

        func metadata(namespace: String) -> [String: String] {
            var output: [String: String] = [
                "\(namespace)_rate_limit_subject_summary_total": String(total),
                "\(namespace)_rate_limit_subject_summary_sanitized_count": String(sanitizedCount),
                "\(namespace)_rate_limit_subject_summary_truncated_count": String(truncatedCount)
            ]

            for (subjectClass, count) in classCounts.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
                output["\(namespace)_rate_limit_subject_summary_class_\(subjectClass.rawValue)"] = String(count)
            }

            for (riskLevel, count) in riskCounts.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
                output["\(namespace)_rate_limit_subject_summary_risk_\(riskLevel.rawValue)"] = String(count)
            }

            return output
        }
    }

    static func observeAuthSubject(_ rawSubject: String) -> (normalized: String, observation: Observation) {
        let result = RateLimitSubjectNormalizer.normalizeAuthSubject(rawSubject)
        return (
            normalized: result.normalized,
            observation: Observation(
                rawLength: rawSubject.count,
                normalizedLength: result.normalized.count,
                wasSanitized: result.wasSanitized,
                wasTruncated: result.wasTruncated,
                subjectClass: result.subjectClass
            )
        )
    }

    static func observeGlobalSubject(_ rawSubject: String) -> (normalized: String, observation: Observation) {
        let result = RateLimitSubjectNormalizer.normalizeGlobalSubject(rawSubject)
        return (
            normalized: result.normalized,
            observation: Observation(
                rawLength: rawSubject.count,
                normalizedLength: result.normalized.count,
                wasSanitized: result.wasSanitized,
                wasTruncated: result.wasTruncated,
                subjectClass: result.subjectClass
            )
        )
    }

    static func summarize(_ observations: [Observation]) -> AggregateSummary {
        var sanitizedCount = 0
        var truncatedCount = 0
        var classCounts: [RateLimitSubjectNormalizer.SubjectClass: Int] = [:]
        var riskCounts: [RiskLevel: Int] = [:]

        for observation in observations {
            if observation.wasSanitized {
                sanitizedCount += 1
            }
            if observation.wasTruncated {
                truncatedCount += 1
            }
            classCounts[observation.subjectClass, default: 0] += 1
            riskCounts[observation.riskLevel, default: 0] += 1
        }

        return AggregateSummary(
            total: observations.count,
            sanitizedCount: sanitizedCount,
            truncatedCount: truncatedCount,
            classCounts: classCounts,
            riskCounts: riskCounts
        )
    }

    static func mergeMetadata(
        base: [String: String],
        overlay: [String: String]
    ) -> [String: String] {
        base.merging(overlay) { _, newValue in newValue }
    }

    static func sampledMetadata(
        namespace: String,
        observations: [Observation],
        maxSamples: Int = 5
    ) -> [String: String] {
        guard observations.isEmpty == false else {
            return ["\(namespace)_rate_limit_subject_samples_count": "0"]
        }

        var output: [String: String] = [
            "\(namespace)_rate_limit_subject_samples_count": String(min(maxSamples, observations.count))
        ]

        for (index, observation) in observations.prefix(maxSamples).enumerated() {
            output["\(namespace)_rate_limit_subject_sample_\(index)_class"] = observation.subjectClass.rawValue
            output["\(namespace)_rate_limit_subject_sample_\(index)_risk"] = observation.riskLevel.rawValue
            output["\(namespace)_rate_limit_subject_sample_\(index)_sanitized"] = observation.wasSanitized ? "true" : "false"
            output["\(namespace)_rate_limit_subject_sample_\(index)_truncated"] = observation.wasTruncated ? "true" : "false"
        }

        return output
    }
}
