import Vapor

enum RateLimitMiddlewareDiagnosticsBootstrap {
    static func configureCoordinatorIfNeeded(logger: Logger) {
        Task {
            await RateLimitMiddlewareDiagnosticsCoordinator.shared.configureIfNeeded(logger: logger)
            RateLimitMiddlewareDiagnosticsDeliveryTracker.startupReport(logger: logger)
            await logCrossDomainSummary(logger: logger)
        }
    }

    static func logCrossDomainSummary(
        logger: Logger,
        auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot? = nil,
        global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot? = nil
    ) async {
        let summary = await RateLimitMiddlewareDiagnosticsCoordinator.shared.crossDomainSummary()
        var metadata: Logger.Metadata = [:]
        for (key, value) in summary {
            metadata[key] = .string(value)
        }

        let deliverySnapshot = RateLimitMiddlewareDiagnosticsDeliveryTracker.snapshotFromEnvironment()
        let deliveryMetadata = RateLimitMiddlewareDiagnosticsDeliveryTracker.metadataSnapshot(snapshot: deliverySnapshot)
        for (key, value) in deliveryMetadata {
            metadata[key] = value
        }
        RateLimitMiddlewareDiagnosticsDeliveryTracker.logRolloutAssessment(
            logger: logger,
            snapshot: deliverySnapshot,
            crossDomainSummary: summary
        )

        logger.notice(
            "Rate-limit middleware diagnostics cross-domain summary",
            metadata: metadata
        )

        RateLimitMiddlewareDiagnosticsRunbook.logRecommendations(
            summary: summary,
            logger: logger
        )
        await RateLimitMiddlewareDiagnosticsContract.logReport(
            auth: auth,
            global: global,
            summary: summary,
            logger: logger
        )
    }


    static func logStartupContract(
        auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        logger: Logger
    ) async {
        let summary = await RateLimitMiddlewareDiagnosticsCoordinator.shared.crossDomainSummary()
        let deliverySnapshot = RateLimitMiddlewareDiagnosticsDeliveryTracker.snapshotFromEnvironment()
        RateLimitMiddlewareDiagnosticsDeliveryTracker.logUnresolvedSummary(
            logger: logger,
            snapshot: deliverySnapshot
        )
        RateLimitMiddlewareDiagnosticsDeliveryTracker.logRolloutAssessment(
            logger: logger,
            snapshot: deliverySnapshot,
            crossDomainSummary: summary
        )
        await RateLimitMiddlewareDiagnosticsContract.logReport(
            auth: auth,
            global: global,
            summary: summary,
            logger: logger
        )
    }

    static func metadataSnapshot() async -> Logger.Metadata {
        let summary = await RateLimitMiddlewareDiagnosticsCoordinator.shared.crossDomainSummary()
        return summary.reduce(into: Logger.Metadata()) { partial, entry in
            partial[entry.key] = .string(entry.value)
        }
    }

    static func logRecentCrossDomainHistory(
        logger: Logger,
        limit: Int = 5
    ) async {
        let snapshots = await RateLimitMiddlewareDiagnosticsCoordinator.shared
            .recentCrossDomainSnapshots(limit: limit)
        guard snapshots.isEmpty == false else {
            logger.notice(
                "Rate-limit middleware diagnostics cross-domain history is empty"
            )
            return
        }

        for (index, snapshot) in snapshots.enumerated() {
            var metadata = snapshot.metadata
            metadata["rate_limit_middleware_diag_history_index"] = .string(String(index))
            metadata["rate_limit_middleware_diag_history_auth_description"] = .string(snapshot.auth?.compactDescription ?? "n/a")
            metadata["rate_limit_middleware_diag_history_global_description"] = .string(snapshot.global?.compactDescription ?? "n/a")

            if snapshot.scoreDelta >= 40 {
                logger.warning(
                    "Rate-limit middleware diagnostics cross-domain history snapshot",
                    metadata: metadata
                )
            } else {
                logger.notice(
                    "Rate-limit middleware diagnostics cross-domain history snapshot",
                    metadata: metadata
                )
            }
        }
    }

    static func startupMetadata(
        auth: AuthRateLimitMiddleware.RuntimeDiagnosticsSnapshot?,
        global: GlobalRateLimitMiddleware.RuntimeDiagnosticsSnapshot?
    ) -> Logger.Metadata {
        var metadata: Logger.Metadata = [:]
        if let auth {
            for (key, value) in auth.metadata {
                metadata["auth_\(key)"] = .string(value)
            }
        }
        if let global {
            for (key, value) in global.metadata {
                metadata["global_\(key)"] = .string(value)
            }
        }
        metadata["rate_limit_middleware_diag_startup_has_auth"] = .string(auth == nil ? "false" : "true")
        metadata["rate_limit_middleware_diag_startup_has_global"] = .string(global == nil ? "false" : "true")
        return metadata
    }
}
