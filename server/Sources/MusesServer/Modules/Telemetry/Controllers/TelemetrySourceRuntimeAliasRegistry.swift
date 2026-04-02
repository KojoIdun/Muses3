import Foundation

enum TelemetrySourceRuntimeAliasRegistry {
    struct Classification: Sendable {
        let runtime: TelemetrySourceRuntime?
        let normalizedValue: String?
        let matchedBy: String
    }

    private static let separatorPattern = CharacterSet(charactersIn: "-_./:")
    private static let whitespacePattern = CharacterSet.whitespacesAndNewlines

    private static let apiAliases: Set<String> = [
        "api",
        "server",
        "backend",
        "backend_api",
        "backend_service",
        "http_api",
        "rest_api",
        "graphql_api",
        "edge_api",
    ]

    private static let iosAliases: Set<String> = [
        "ios",
        "mobile",
        "mobile_app",
        "mobile_client",
        "ios_app",
        "iphone",
        "ipad",
        "swiftui",
        "uikit",
        "ios_client",
        "apple_mobile",
    ]

    private static let workerAliases: Set<String> = [
        "worker",
        "background_worker",
        "job_worker",
        "queue_worker",
        "scheduled_worker",
        "cron_worker",
    ]

    private static let dependencyAliases: Set<String> = [
        "dependency",
        "integration",
        "external_dependency",
        "third_party_dependency",
        "service_dependency",
    ]

    private static let performanceAliases: Set<String> = [
        "performance",
        "perf",
        "perf_metric",
        "latency_probe",
    ]

    private static let apiTokens: Set<String> = [
        "api",
        "server",
        "backend",
        "rest",
        "graphql",
        "edge",
    ]

    private static let iosTokens: Set<String> = [
        "ios",
        "mobile",
        "iphone",
        "ipad",
        "swiftui",
        "uikit",
        "client",
    ]

    private static let workerTokens: Set<String> = [
        "worker",
        "queue",
        "job",
        "cron",
        "scheduler",
        "background",
    ]

    private static let dependencyTokens: Set<String> = [
        "dependency",
        "third",
        "party",
        "external",
        "integration",
        "vendor",
    ]

    private static let performanceTokens: Set<String> = [
        "performance",
        "perf",
        "latency",
        "throughput",
        "metric",
    ]

    static func normalize(_ value: String?) -> String? {
        guard let rawValue = value?.trimmingCharacters(in: whitespacePattern), rawValue.isEmpty == false else {
            return nil
        }

        let lowercased = rawValue.lowercased()
        let collapsed = lowercased
            .unicodeScalars
            .map { separatorPattern.contains($0) ? "_" : Character($0) }
            .reduce(into: "") { partialResult, character in
                if character == "_" {
                    if partialResult.last != "_" {
                        partialResult.append(character)
                    }
                } else {
                    partialResult.append(character)
                }
            }
            .trimmingCharacters(in: CharacterSet(charactersIn: "_"))

        return collapsed.isEmpty ? nil : collapsed
    }

    static func classify(_ value: String?) -> Classification {
        guard let normalized = normalize(value) else {
            return Classification(runtime: nil, normalizedValue: nil, matchedBy: "empty")
        }

        if let directRuntime = TelemetrySourceRuntime(rawValue: normalized) {
            return Classification(runtime: directRuntime, normalizedValue: normalized, matchedBy: "raw_value")
        }

        if let aliasRuntime = classifyByAlias(normalized) {
            return Classification(runtime: aliasRuntime, normalizedValue: normalized, matchedBy: "alias")
        }

        let tokens = tokenize(normalized)
        if let tokenRuntime = classifyByTokens(tokens) {
            return Classification(runtime: tokenRuntime, normalizedValue: normalized, matchedBy: "tokens")
        }

        if let containsRuntime = classifyByContains(normalized) {
            return Classification(runtime: containsRuntime, normalizedValue: normalized, matchedBy: "contains")
        }

        return Classification(runtime: nil, normalizedValue: normalized, matchedBy: "none")
    }

    static func debugMetadata(_ value: String?) -> [String: String] {
        let classification = classify(value)
        return [
            "input": value ?? "nil",
            "normalized": classification.normalizedValue ?? "nil",
            "runtime": classification.runtime?.rawValue ?? "nil",
            "matched_by": classification.matchedBy,
        ]
    }

    private static func classifyByAlias(_ normalized: String) -> TelemetrySourceRuntime? {
        if apiAliases.contains(normalized) { return .api }
        if iosAliases.contains(normalized) { return .ios }
        if workerAliases.contains(normalized) { return .worker }
        if dependencyAliases.contains(normalized) { return .dependency }
        if performanceAliases.contains(normalized) { return .performance }
        return nil
    }

    private static func tokenize(_ normalized: String) -> [String] {
        normalized
            .split(separator: "_")
            .map(String.init)
            .filter { $0.isEmpty == false }
    }

    private static func classifyByTokens(_ tokens: [String]) -> TelemetrySourceRuntime? {
        guard tokens.isEmpty == false else {
            return nil
        }

        let tokenSet = Set(tokens)
        if tokenSet.intersection(workerTokens).isEmpty == false {
            return .worker
        }
        if tokenSet.intersection(dependencyTokens).isEmpty == false {
            return .dependency
        }
        if tokenSet.intersection(performanceTokens).isEmpty == false {
            return .performance
        }
        if tokenSet.intersection(iosTokens).isEmpty == false {
            return .ios
        }
        if tokenSet.intersection(apiTokens).isEmpty == false {
            return .api
        }
        return nil
    }

    private static func classifyByContains(_ normalized: String) -> TelemetrySourceRuntime? {
        if normalized.contains("worker") {
            return .worker
        }
        if normalized.contains("dependency") || normalized.contains("integration") {
            return .dependency
        }
        if normalized.contains("perf") || normalized.contains("latency") {
            return .performance
        }
        if normalized.contains("ios") || normalized.contains("mobile") || normalized.contains("iphone") || normalized.contains("ipad") {
            return .ios
        }
        if normalized.contains("api") || normalized.contains("server") || normalized.contains("backend") {
            return .api
        }
        return nil
    }
}

extension TelemetrySourceRuntimeAliasRegistry {
    static func classifyRuntime(_ value: String?) -> TelemetrySourceRuntime? {
        classify(value).runtime
    }

    static func normalizeAndClassify(_ value: String?) -> (String?, TelemetrySourceRuntime?) {
        let classification = classify(value)
        return (classification.normalizedValue, classification.runtime)
    }

    static func supports(_ runtime: TelemetrySourceRuntime, for value: String?) -> Bool {
        classify(value).runtime == runtime
    }

    static func isLikelyClientRuntime(_ value: String?) -> Bool {
        classify(value).runtime == .ios
    }

    static func isLikelyWorkerRuntime(_ value: String?) -> Bool {
        classify(value).runtime == .worker
    }

    static func isLikelyDependencyRuntime(_ value: String?) -> Bool {
        classify(value).runtime == .dependency
    }
}

extension TelemetrySourceRuntimeAliasRegistry {
    static func bestEffortRuntimeValue(
        runtimeHint: String?,
        sourceHint: String?,
        eventName: String?
    ) -> TelemetrySourceRuntime? {
        if let runtime = classifyRuntime(runtimeHint) {
            return runtime
        }
        if let runtime = classifyRuntime(sourceHint) {
            return runtime
        }
        if let eventName = eventName?.lowercased(),
           eventName.contains("crash") {
            return .ios
        }
        return nil
    }

    static func parseForStorage(
        runtimeHint: String?,
        sourceHint: String?,
        fallback: TelemetrySourceRuntime
    ) -> TelemetrySourceRuntime {
        bestEffortRuntimeValue(
            runtimeHint: runtimeHint,
            sourceHint: sourceHint,
            eventName: nil
        ) ?? fallback
    }
}
