# Observability and error catalog

This file is the source of truth for canonical event names and stable error codes shared by the iOS and server contracts. It follows the `LoggingTracking` and `Errors` taxonomy in `docs/observability-error-framework.md`.

## Allowed event names

### Analytics events
- `auth.login.started`
- `auth.login.succeeded`
- `auth.signup.completed`
- `feed.load.completed`
- `search.query.submitted`
- `message.send.attempted`
- `media.upload.completed`
- `purchase.checkout.started`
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
