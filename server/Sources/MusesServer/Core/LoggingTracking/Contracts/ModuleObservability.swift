import Foundation
import Vapor

enum ModuleName: String, CaseIterable {
    case auth = "auth"
    case analytics = "analytics"
    case messaging = "messaging"
    case commerce = "commerce"
    case moderation = "moderation"
    case search = "search"
    case notifications = "notifications"
    case realtime = "realtime"
    case feed = "feed"
    case profiles = "profiles"
    case explore = "explore"
    case moodboard = "moodboard"
    case leaderboard = "leaderboard"
    case settings = "settings"
    case accountCenter = "account_center"
    case helpLearn = "help_learn"
    case nearYou = "near_you"
    case bookmarks = "bookmarks"
    case groups = "groups"
    case telemetry = "telemetry"
    case sharedDomain = "shared_domain"
}

struct ModuleObservabilityRegistry {
    let module: ModuleName
    let featureArea: FeatureArea
    let businessEvents: [String]
    let errorCodes: [String]
    let auditActions: [String]
}

enum ModuleObservability {
    static let auth = ModuleObservabilityRegistry(
        module: .auth,
        featureArea: .authentication,
        businessEvents: ["auth.login.started", "auth.login.completed", "auth.login.failed", "auth.signup.started", "auth.signup.completed", "auth.signup.failed", "auth.verification.completed", "auth.policy.blocked"],
        errorCodes: ["AUTH_VALIDATION_FAILED", "AUTH_DENIED", "AUTH_POLICY_BLOCKED", "AUTH_LOGIN_FAILED", "AUTH_SIGNUP_FAILED", "AUTH_VERIFICATION_FAILED"],
        auditActions: ["auth.login", "auth.signup.start", "auth.signup.complete", "auth.verification.resend"]
    )
    static let analytics = ModuleObservabilityRegistry(module: .analytics, featureArea: .platformCore, businessEvents: ["analytics.pipeline.started", "analytics.pipeline.completed", "analytics.pipeline.failed"], errorCodes: ["ANALYTICS_PIPELINE_FAILED"], auditActions: ["analytics.pipeline.execute"])
    static let messaging = ModuleObservabilityRegistry(module: .messaging, featureArea: .messaging, businessEvents: ["messaging.thread.created", "messaging.message.sent", "messaging.message.failed", "messaging.policy.blocked"], errorCodes: ["MSG_VALIDATION_FAILED", "MSG_DENIED", "MSG_SEND_FAILED", "MSG_POLICY_BLOCKED"], auditActions: ["messaging.thread.create", "messaging.message.send"])
    static let commerce = ModuleObservabilityRegistry(module: .commerce, featureArea: .commerce, businessEvents: ["commerce.purchase.started", "commerce.purchase.completed", "commerce.purchase.failed", "commerce.policy.blocked"], errorCodes: ["COMMERCE_VALIDATION_FAILED", "COMMERCE_DENIED", "COMMERCE_PURCHASE_FAILED", "COMMERCE_POLICY_BLOCKED"], auditActions: ["commerce.purchase.create", "commerce.purchase.refund"])
    static let moderation = ModuleObservabilityRegistry(module: .moderation, featureArea: .moderationSafety, businessEvents: ["moderation.review.started", "moderation.review.completed", "moderation.review.failed", "moderation.blocked"], errorCodes: ["MOD_VALIDATION_FAILED", "MOD_DENIED", "MOD_REVIEW_FAILED", "MOD_POLICY_BLOCKED"], auditActions: ["moderation.report.create", "moderation.decision.record"])
    static let search = ModuleObservabilityRegistry(module: .search, featureArea: .recommendationSearchIndexing, businessEvents: ["search.query.started", "search.query.completed", "search.query.failed", "search.policy.blocked"], errorCodes: ["SEARCH_VALIDATION_FAILED", "SEARCH_DENIED", "SEARCH_QUERY_FAILED", "SEARCH_POLICY_BLOCKED"], auditActions: ["search.query.execute"])
    static let notifications = ModuleObservabilityRegistry(module: .notifications, featureArea: .notifications, businessEvents: ["notifications.dispatch.started", "notifications.dispatch.completed", "notifications.dispatch.failed", "notifications.policy.blocked"], errorCodes: ["NOTIF_VALIDATION_FAILED", "NOTIF_DENIED", "NOTIF_DELIVERY_FAILED", "NOTIF_POLICY_BLOCKED"], auditActions: ["notifications.read", "notifications.dispatch"])
    static let realtime = ModuleObservabilityRegistry(module: .realtime, featureArea: .platformCore, businessEvents: ["realtime.connection.started", "realtime.connection.completed", "realtime.connection.failed", "realtime.policy.blocked"], errorCodes: ["REALTIME_VALIDATION_FAILED", "REALTIME_DENIED", "REALTIME_BROADCAST_FAILED", "REALTIME_POLICY_BLOCKED"], auditActions: ["realtime.connection.open", "realtime.connection.close"])
    static let feed = ModuleObservabilityRegistry(module: .feed, featureArea: .feed, businessEvents: ["feed.load.started", "feed.load.completed", "feed.load.failed"], errorCodes: ["FEED_LOAD_FAILED"], auditActions: [])
    static let profiles = ModuleObservabilityRegistry(module: .profiles, featureArea: .profilesSocialGraph, businessEvents: ["profiles.load.started", "profiles.load.completed", "profiles.load.failed"], errorCodes: ["PROFILE_LOAD_FAILED"], auditActions: ["profiles.edit"])
    static let explore = ModuleObservabilityRegistry(module: .explore, featureArea: .exploreSearch, businessEvents: ["explore.load.started", "explore.load.completed", "explore.load.failed"], errorCodes: ["EXPLORE_LOAD_FAILED"], auditActions: [])
    static let moodboard = ModuleObservabilityRegistry(module: .moodboard, featureArea: .moodboardMedia, businessEvents: ["moodboard.save.started", "moodboard.save.completed", "moodboard.save.failed"], errorCodes: ["MOODBOARD_SAVE_FAILED"], auditActions: ["moodboard.save"])
    static let leaderboard = ModuleObservabilityRegistry(module: .leaderboard, featureArea: .backgroundJobs, businessEvents: ["leaderboard.refresh.started", "leaderboard.refresh.completed", "leaderboard.refresh.failed"], errorCodes: ["LEADERBOARD_REFRESH_FAILED"], auditActions: [])
    static let settings = ModuleObservabilityRegistry(module: .settings, featureArea: .platformCore, businessEvents: ["settings.update.started", "settings.update.completed", "settings.update.failed"], errorCodes: ["SETTINGS_UPDATE_FAILED"], auditActions: ["settings.update"])
    static let accountCenter = ModuleObservabilityRegistry(module: .accountCenter, featureArea: .platformCore, businessEvents: ["account_center.view.started", "account_center.view.completed", "account_center.view.failed", "account_center.update.started", "account_center.update.completed", "account_center.update.failed"], errorCodes: ["ACCOUNT_CENTER_VIEW_FAILED", "ACCOUNT_CENTER_UPDATE_FAILED"], auditActions: ["account_center.view", "account_center.update"])
    static let helpLearn = ModuleObservabilityRegistry(module: .helpLearn, featureArea: .platformCore, businessEvents: ["help_learn.fetch.started", "help_learn.fetch.completed", "help_learn.fetch.failed"], errorCodes: ["HELP_LEARN_FETCH_FAILED"], auditActions: ["help_learn.fetch"])
    static let nearYou = ModuleObservabilityRegistry(module: .nearYou, featureArea: .exploreSearch, businessEvents: ["near_you.discover.started", "near_you.discover.completed", "near_you.discover.failed"], errorCodes: ["NEAR_YOU_DISCOVERY_FAILED"], auditActions: ["near_you.discover"])
    static let bookmarks = ModuleObservabilityRegistry(module: .bookmarks, featureArea: .platformCore, businessEvents: ["bookmarks.save.started", "bookmarks.save.completed", "bookmarks.save.failed", "bookmarks.open.started", "bookmarks.open.completed", "bookmarks.open.failed"], errorCodes: ["BOOKMARK_SAVE_FAILED", "BOOKMARK_OPEN_FAILED"], auditActions: ["bookmarks.save", "bookmarks.open"])
    static let groups = ModuleObservabilityRegistry(module: .groups, featureArea: .groups, businessEvents: ["groups.operation.started", "groups.operation.completed", "groups.operation.failed"], errorCodes: ["GROUPS_OPERATION_FAILED"], auditActions: ["groups.membership.update"])
    static let telemetry = ModuleObservabilityRegistry(module: .telemetry, featureArea: .platformCore, businessEvents: ["telemetry.ingest.started", "telemetry.ingest.completed", "telemetry.ingest.failed"], errorCodes: ["TELEMETRY_INGEST_FAILED"], auditActions: [])
    static let sharedDomain = ModuleObservabilityRegistry(module: .sharedDomain, featureArea: .platformCore, businessEvents: ["shared.operation.started", "shared.operation.completed", "shared.operation.failed"], errorCodes: ["SHARED_OPERATION_FAILED"], auditActions: [])
}

struct Observability {
    static func baseMetadata(correlation: CorrelationContext, extra: [String: String] = [:]) -> [String: String] {
        var metadata = extra
        metadata["request_id"] = correlation.requestID
        metadata["trace_id"] = correlation.traceID
        if let actorID = correlation.actorID?.uuidString { metadata["actor_id"] = actorID }
        if let actorType = correlation.actorType { metadata["actor_type"] = actorType }
        return metadata
    }

    static func recordTelemetry(
        on app: Application,
        registry: ModuleObservabilityRegistry,
        eventName: String,
        severity: TelemetrySeverity = .info,
        correlation: CorrelationContext,
        metadata: [String: String] = [:]
    ) async {
        do {
            try await app.telemetryService.ingest(
                AnalyticsEvent(
                    id: UUID(),
                    name: eventName,
                    occurredAt: Date(),
                    context: LogContext(
                        requestID: correlation.requestID,
                        traceID: correlation.traceID,
                        actorID: correlation.actorID,
                        actorType: correlation.actorType,
                        source: correlation.source,
                        metadata: ["module": registry.module.rawValue].merging(metadata) { _, new in new }
                    ),
                    payload: baseMetadata(correlation: correlation, extra: metadata)
                )
            )
        } catch {
            app.logger.warning("telemetry emit failed for \(eventName): \(error)")
        }
        app.appLogger.log(mapSeverity(severity), category: .telemetry, message: eventName, context: LogContext(requestID: correlation.requestID, traceID: correlation.traceID, actorID: correlation.actorID, actorType: correlation.actorType, metadata: metadata), metadata: baseMetadata(correlation: correlation, extra: ["module": registry.module.rawValue] .merging(metadata) { _, new in new }))
    }

    static func recordAudit(on app: Application, action: String, correlation: CorrelationContext, metadata: [String: String] = [:]) async {
        do {
            try await app.auditService.record(action: action, correlation: correlation, metadata: baseMetadata(correlation: correlation, extra: metadata))
        } catch {
            app.logger.warning("audit emit failed for \(action): \(error)")
        }
    }

    static func mapSeverity(_ severity: TelemetrySeverity) -> LogSeverity {
        switch severity {
        case .debug: return .debug
        case .info: return .info
        case .warning: return .warning
        case .error: return .error
        case .critical: return .critical
        }
    }
}
