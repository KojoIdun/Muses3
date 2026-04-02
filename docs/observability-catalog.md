# Observability and error catalog

> **Important:** this document is now a human-readable reference, not the canonical source.
>
> Canonical source of truth:
> - `observability/catalog/telemetry-catalog.schema.json`
>
> Generated artifacts:
> - `ios-app/Muses3/PlatformCore/LoggingTracking/Contracts/GeneratedObservabilityCatalog.swift`
> - `server/Sources/MusesServer/Core/LoggingTracking/Contracts/GeneratedTelemetryCatalog.swift`
>
> Regenerate and verify parity with:
> - `python3 tools/observability/generate_telemetry_catalogs.py`
> - `python3 tools/observability/check_catalog_parity.py`

This file mirrors the intended canonical event/error namespaces for readability and planning context. It follows the `LoggingTracking` and `Errors` taxonomy in `docs/observability-error-framework.md`.

## Allowed event names

### Analytics events
- `auth.login.started`
- `auth.login.succeeded`
- `auth.signup.completed`
- `feed.load.completed`
- `feed.presenter.screen_entered`
- `feed.presenter.cta_tapped`
- `feed.presenter.validation_failed`
- `feed.presenter.state_transition_changed`
- `feed.presenter.user_visible_error_shown`
- `feed.interactor.operation_started`
- `feed.interactor.operation_succeeded`
- `feed.interactor.operation_failed`
- `feed.interactor.retry_scheduled`
- `feed.interactor.offline_fallback_entered`
- `search.query.submitted`
- `explore.presenter.screen_entered`
- `explore.presenter.cta_tapped`
- `explore.presenter.validation_failed`
- `explore.presenter.state_transition_changed`
- `explore.presenter.user_visible_error_shown`
- `explore.interactor.operation_started`
- `explore.interactor.operation_succeeded`
- `explore.interactor.operation_failed`
- `explore.interactor.retry_scheduled`
- `explore.interactor.offline_fallback_entered`
- `message.send.attempted`
- `messaging.presenter.screen_entered`
- `messaging.presenter.cta_tapped`
- `messaging.presenter.validation_failed`
- `messaging.presenter.state_transition_changed`
- `messaging.presenter.user_visible_error_shown`
- `messaging.interactor.operation_started`
- `messaging.interactor.operation_succeeded`
- `messaging.interactor.operation_failed`
- `messaging.interactor.retry_scheduled`
- `messaging.interactor.offline_fallback_entered`
- `media.upload.completed`
- `purchase.checkout.started`
- `commerce.presenter.screen_entered`
- `commerce.presenter.cta_tapped`
- `commerce.presenter.validation_failed`
- `commerce.presenter.state_transition_changed`
- `commerce.presenter.user_visible_error_shown`
- `commerce.interactor.operation_started`
- `commerce.interactor.operation_succeeded`
- `commerce.interactor.operation_failed`
- `commerce.interactor.retry_scheduled`
- `commerce.interactor.offline_fallback_entered`
- `notification.opened`
- `profile.follow.changed`
- `navigation.screen_shown`
- `navigation.route_transition`
- `navigation.deep_link.resolution`
- `session.restored`
- `session.refresh.started`
- `session.refresh.succeeded`
- `session.refresh.failed`
- `session.logout`
- `session.forced_signout`
- `authentication.presenter.screen_entered`
- `authentication.presenter.cta_tapped`
- `authentication.presenter.validation_failed`
- `authentication.presenter.state_transition_changed`
- `authentication.presenter.user_visible_error_shown`
- `authentication.interactor.operation_started`
- `authentication.interactor.operation_succeeded`
- `authentication.interactor.operation_failed`
- `authentication.interactor.retry_scheduled`
- `authentication.interactor.offline_fallback_entered`

### Diagnostic events
- `app.lifecycle.foregrounded`
- `app.lifecycle.backgrounded`
- `observability.catalog.verified`
- `observability.catalog.mismatch_detected`
- `observability.catalog.verification_failed`
- `network.reachability.changed`
- `socket.connection.changed`
- `cache.persistence.failed`
- `sanitization.rule.applied`
- `validation.rule.rejected`
- `policy.block.recorded`
- `retry.queue.replayed`
- `error.report.captured`
- `realtime.connect.start`
- `realtime.connected`
- `realtime.disconnected`
- `realtime.reconnect.scheduled`
- `realtime.reconnect.exhausted`
- `offline_queue.operation.queued`
- `offline_queue.replay.started`
- `offline_queue.replay.succeeded`
- `offline_queue.replay.failed`
- `offline_queue.dead_lettered`

### Performance events
- `feed.render.latency`
- `search.response.latency`
- `message.delivery.latency`
- `media.upload.duration`
- `notification.fanout.duration`
- `background.job.duration`
- `network.request.started`
- `network.request.completed`

## Stable error codes
- `AUTH_SESSION_EXPIRED`
- `AUTH_VERIFICATION_FAILED`
- `FEED_LOAD_FAILED`
- `SEARCH_QUERY_INVALID`
- `MESSAGE_SEND_FAILED`
- `MEDIA_UPLOAD_FAILED`
- `PAYMENT_DECLINED`
- `NOTIFICATION_DELIVERY_FAILED`
- `MODERATION_BLOCKED`
- `BACKGROUND_JOB_TIMED_OUT`
- `NETWORK_UNAVAILABLE`
- `PERSISTENCE_WRITE_FAILED`
- `VALIDATION_FAILED`
- `UNKNOWN`
- `REALTIME_CONNECTION_FAILED`
- `OFFLINE_QUEUE_REPLAY_FAILED`
- `ROUTE_RESOLUTION_FAILED`
